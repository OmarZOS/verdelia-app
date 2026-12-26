// lib/provider_store/components/delivery/DeliveryDetailsSheet.dart

import 'package:decimal/decimal.dart';
import 'package:event/delivery_change_notifier.dart';
import 'package:event/product_change_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:provider_store/components/delivery/DeliveryCard.dart';
import 'package:provider_store/components/delivery/DeliveryDetailsBlocks.dart';
import 'package:provider_store/components/delivery/DeliveryDetailsPackageInput.dart';
import 'package:verdelia_core/business/Delivery.dart';
import 'package:verdelia_core/business/DeliveryBroker.dart';
import 'package:verdelia_core/business/Product.dart';
import 'package:verdelia_core/business/delivery_provider.dart';
import 'package:verdelia_core/business/finance/FinancialDocument.dart';
import 'package:verdelia_core/business/finance/OrderedItem.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';

import 'DeliveryTransitionSheet.dart';

/// Edit sheet for a delivery's metadata.
///
/// Edits packages, shipping method, broker, fee, goods description and
/// attached products. Does not advance status — that's
/// [DeliveryTransitionSheet].
///
/// Read-only context (invoice, items, provider, broker) is shown above
/// the editable fields.
class DeliveryDetailsSheet extends StatefulWidget {
  final DeliveryChangeNotifier notifier;
  final Delivery delivery;
  final int providerId;
  final List<int> initialProductIds;
  final DeliveryDetailsFocus? focusOn;
  final Future<bool> Function(Map<String, dynamic> fields) onCommit;

  const DeliveryDetailsSheet({
    super.key,
    required this.notifier,
    required this.delivery,
    required this.onCommit,
    this.providerId = 0,
    this.initialProductIds = const [],
    this.focusOn,
  });

  static Future<Map<String, dynamic>?> open(
    BuildContext context, {
    required DeliveryChangeNotifier notifier,
    required Delivery delivery,
    int providerId = 0,
    List<int> initialProductIds = const [],
    DeliveryDetailsFocus? focusOn,
    Future<bool> Function(Map<String, dynamic> fields)? onCommit,
  }) {
    return showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DeliveryDetailsSheet(
        notifier: notifier,
        delivery: delivery,
        providerId: providerId,
        initialProductIds: initialProductIds,
        focusOn: focusOn,
        onCommit: onCommit ??
            (fields) => notifier.updateDetails(
                  delivery.idDelivery,
                  body: fields,
                ),
      ),
    );
  }

  @override
  State<DeliveryDetailsSheet> createState() => _DeliveryDetailsSheetState();
}

class _DeliveryDetailsSheetState extends State<DeliveryDetailsSheet> {
  final _formKey = GlobalKey<FormState>();
  final _packages = <PackageInput>[];
  final _goodsController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _hsCodeController = TextEditingController();
  final _searchController = TextEditingController();
  final _feeController = TextEditingController();

  final Set<int> _selected = {};

  String _shippingMethod = 'standard';
  String _searchQuery = '';
  bool _isLoading = false;
  bool _selectionExpanded = false;
  bool _pruned = false;

  int? _selectedBrokerId;
  double? _totalWeight;

  static const _shippingMethods = [
    'standard',
    'express',
    'overnight',
    'pickup',
    'courier',
    'same_day',
    'international',
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);

    for (final id in widget.initialProductIds) {
      if (id > 0) _selected.add(id);
    }

    final d = widget.delivery;
    _totalWeight = d.deliveryTotalWeight?.toDouble();

    final rawDimensions = d.deliveryCargoDimensions ?? '';
    if (rawDimensions.trim().isNotEmpty) {
      for (final segment in rawDimensions
          .split(RegExp(r'\s*,\s*'))
          .where((s) => s.trim().isNotEmpty)) {
        _packages.add(PackageInput.fromWire(segment));
      }
    }
    if (_packages.isEmpty) _packages.add(PackageInput());

    _goodsController.text = d.deliveryGoodsDescription ?? '';
    _instructionsController.text = d.specialInstructions ?? '';
    _hsCodeController.text = d.hsCode ?? '';
    _shippingMethod = d.deliveryShippingMethod ?? '';
    _feeController.text = d.deliveryFee?.toString() ?? '';

    final rawBrokerId = d.deliveryBrokerId;
    _selectedBrokerId =
        (rawBrokerId == null || rawBrokerId == 0) ? null : rawBrokerId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.notifier.fetchBrokers();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pruned) return;
    _pruned = true;

    final scope = _effectiveProviderId;
    if (scope <= 0) return;

    final valid = context
        .read<ProductNotifier>()
        .products
        .where((p) => p.product_provider_id == scope)
        .map((p) => p.id_product ?? 0)
        .toSet();
    _selected.removeWhere((id) => !valid.contains(id));
  }

  int get _effectiveProviderId => widget.providerId > 0
      ? widget.providerId
      : (widget.delivery.deliveryProviderId ?? 0);

  @override
  void dispose() {
    for (final p in _packages) {
      p.dispose();
    }
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    _goodsController.dispose();
    _instructionsController.dispose();
    _hsCodeController.dispose();
    _feeController.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim();
    if (next == _searchQuery) return;
    setState(() => _searchQuery = next);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final items = widget.delivery.orderedItems;

    return Container(
      height: MediaQuery.of(context).size.height * 0.92,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          _buildHeader(l10n),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.delivery.invoice != null) ...[
                      _sectionTitle(l10n.deliveryDetails),
                      _buildInvoice(widget.delivery.invoice!, l10n),
                    ],
                    if (items.isNotEmpty) ...[
                      _sectionTitle(l10n.deliveryDetailSectionItems),
                      _buildItems(items, l10n),
                    ],
                    if (widget.delivery.deliveryProvider != null ||
                        widget.delivery.deliveryBroker != null) ...[
                      _buildContext(l10n),
                    ],
                    _sectionTitle(l10n.deliveryDetailsSectionProducts),
                    _buildProductSelection(l10n),
                    _sectionTitle(l10n.deliveryDetailsSectionPackages),
                    _buildPackages(l10n),
                    _sectionTitle(l10n.deliveryDetailsSectionShipping),
                    _buildShipping(l10n),
                    _sectionTitle(l10n.deliveryDetailsSectionAdditional),
                    _buildAdditional(l10n),
                    const SizedBox(height: 8),
                    _buildSubmit(l10n),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================================
  // Header / section chrome
  // ============================================================================

  Widget _buildHeader(AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 8, 8, 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: cs.outlineVariant.withOpacity(0.5)),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
            splashRadius: 22,
          ),
          Expanded(
            child: Text(
              l10n.deliveryDetailsTitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          TextButton(
            onPressed: _isLoading ? null : () => _submit(l10n),
            child: _isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    l10n.commonSave,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: theme.colorScheme.onSurfaceVariant,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _card(Widget child, {EdgeInsetsGeometry? padding}) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: padding ?? const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: child,
    );
  }

  Widget _pill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  // ============================================================================
  // Invoice
  // ============================================================================

  String _invoiceStatusLabel(FinancialDocument inv, AppLocalizations l10n) {
    switch (inv.paymentStatus) {
      case 'paid':
        return l10n.invoiceStatusPaid;
      case 'partially_paid':
        return l10n.invoiceStatusPartiallyPaid;
      case 'refunded':
        return l10n.invoiceStatusRefunded;
      case 'cancelled':
      case 'canceled':
        return l10n.invoiceStatusCancelled;
      default:
        return l10n.invoiceStatusUnpaid;
    }
  }

  Color _invoiceStatusColor(FinancialDocument inv, ColorScheme cs) {
    if (inv.isPaid) return Colors.green.shade600;
    if (inv.isOverdue) return cs.error;
    if (inv.isPartiallyPaid) return Colors.orange.shade700;
    if (inv.isCanceled) return cs.onSurfaceVariant;
    return Colors.blue.shade600;
  }

  Widget _buildInvoice(FinancialDocument inv, AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    final color = _invoiceStatusColor(inv, cs);

    final rows = <(String, String)>[
      (l10n.deliveryDetailFieldInvoiceNumber, inv.documentNumber),
      (l10n.deliveryDetailFieldInvoiceStatus, _invoiceStatusLabel(inv, l10n)),
      (l10n.deliveryDetailFieldInvoiceIssued, _fmtDate(inv.issueDate)),
      if (inv.dueDate != null)
        (l10n.deliveryDetailFieldInvoiceDue, _fmtDate(inv.dueDate!)),
      (
        l10n.deliveryDetailFieldInvoiceTotal,
        l10n.price(inv.documentAmount.toStringAsFixed(2)),
      ),
      if (inv.totalReceived > Decimal.zero)
        (l10n.paid, l10n.price(inv.totalReceived.toStringAsFixed(2))),
      if (inv.outstandingBalance > Decimal.zero)
        (
          l10n.outstanding,
          l10n.price(inv.outstandingBalance.toStringAsFixed(2)),
        ),
      if (inv.additionalFees > Decimal.zero)
        (
          l10n.deliveryDetailFieldInvoiceAdditional,
          l10n.price(inv.additionalFees.toStringAsFixed(2)),
        ),
    ];

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _pill(_invoiceStatusLabel(inv, l10n).toUpperCase(), color),
              const Spacer(),
              if (inv.isOverdue)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 14, color: color),
                    const SizedBox(width: 4),
                    Text(
                      l10n.deliveryDetailFieldInvoiceOverdue(inv.daysOverdue),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          InfoList(rows: rows),
          if (inv.paymentPercentage > Decimal.zero &&
              inv.paymentPercentage < Decimal.fromInt(100)) ...[
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: inv.paymentPercentage.toDouble() / 100.0,
                minHeight: 6,
                backgroundColor: cs.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _fmtDate(DateTime dt) => '${dt.day.toString().padLeft(2, '0')}/'
      '${dt.month.toString().padLeft(2, '0')}/'
      '${dt.year}';

  // ============================================================================
  // Items
  // ============================================================================

  String? _itemStatusLabel(OrderedItem item, AppLocalizations l10n) {
    final nested = item.delivery?.deliveryStatus;
    if (nested != null) {
      switch (nested) {
        case DeliveryStatus.pending:
          return l10n.pending;
        case DeliveryStatus.processing:
          return l10n.processing;
        case DeliveryStatus.confirmed:
          return l10n.deliveryConfirmed;
        case DeliveryStatus.shipped:
          return l10n.shippedTxt;
        case DeliveryStatus.inTransit:
          return l10n.inTransitTxt;
        case DeliveryStatus.outForDelivery:
          return l10n.deliveryOutForDelivery;
        case DeliveryStatus.delivered:
          return l10n.deliveredTxt;
        case DeliveryStatus.failed:
          return l10n.failed;
        case DeliveryStatus.cancelled:
          return l10n.canceled;
        case DeliveryStatus.returned:
          return l10n.deliveryReturned;
        case DeliveryStatus.refunded:
          return l10n.refunded;
      }
    }

    final raw = item.orderedItemDeliveryStatus?.toLowerCase();
    if (raw == null || raw.isEmpty) return null;
    switch (raw) {
      case 'pending':
        return l10n.pending;
      case 'processing':
        return l10n.processing;
      case 'confirmed':
        return l10n.deliveryConfirmed;
      case 'shipped':
        return l10n.shippedTxt;
      case 'in_transit':
        return l10n.inTransitTxt;
      case 'out_for_delivery':
        return l10n.deliveryOutForDelivery;
      case 'delivered':
        return l10n.deliveredTxt;
      case 'failed':
        return l10n.failed;
      case 'cancelled':
      case 'canceled':
        return l10n.canceled;
      case 'returned':
        return l10n.deliveryReturned;
      default:
        return raw;
    }
  }

  Widget _buildItems(List<OrderedItem> items, AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    final subtotal = items.fold(Decimal.zero, (s, i) => s + i.priceBeforeVat);
    final vat = items.fold(Decimal.zero, (s, i) => s + i.vatAmount);
    final shipping = items.fold(
        Decimal.zero, (s, i) => s + (i.orderedItemDeliveryFee ?? Decimal.zero));
    final total = items.fold(Decimal.zero, (s, i) => s + i.totalPrice);

    Widget totalLine(String label, Decimal v, {bool emphasize = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: emphasize ? cs.onSurface : cs.onSurfaceVariant,
                fontWeight: emphasize ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
            const Spacer(),
            Text(
              l10n.price(v.toStringAsFixed(2)),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: emphasize ? FontWeight.w800 : FontWeight.w600,
                color: emphasize ? cs.primary : cs.onSurface,
              ),
            ),
          ],
        ),
      );
    }

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            _buildItemRow(items[i], i, l10n),
            if (i != items.length - 1)
              Divider(
                height: 18,
                color: cs.outlineVariant.withOpacity(0.35),
              ),
          ],
          const SizedBox(height: 8),
          totalLine(l10n.subtotal, subtotal),
          if (vat > Decimal.zero) totalLine(l10n.vatLabel, vat),
          if (shipping > Decimal.zero)
            totalLine(l10n.deliveryDetailSectionItems, shipping),
          const Divider(height: 16),
          totalLine(l10n.deliveryDetailTotalsTotal, total, emphasize: true),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    );
  }

  Widget _buildItemRow(OrderedItem item, int index, AppLocalizations l10n) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final product = item.orderedProduct;
    final name = (product?.productName.trim().isNotEmpty ?? false)
        ? product!.productName
        : l10n.deliveryDetailsProductFallback(item.orderedProductId ?? 0);
    final brand = product?.productBrand.trim() ?? '';
    final status = _itemStatusLabel(item, l10n);
    final delivered = item.isDelivered;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: cs.primary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '${index + 1}',
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: cs.primary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (brand.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  brand,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: cs.onSurfaceVariant),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 4),
              Text(
                '× ${item.orderedQuantity}  ·  '
                '${l10n.price(item.unitPrice.toStringAsFixed(2))}',
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: cs.onSurfaceVariant),
              ),
              if (status != null) ...[
                const SizedBox(height: 3),
                Text(
                  status,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color:
                        delivered ? Colors.green.shade700 : cs.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          l10n.price(item.totalPrice.toStringAsFixed(2)),
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: cs.onSurface,
          ),
        ),
      ],
    );
  }

  // ============================================================================
  // Context (provider + broker)
  // ============================================================================

  Widget _buildContext(AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final provider = widget.delivery.deliveryProvider;
    final broker = widget.delivery.deliveryBroker;

    final rows = <Widget>[];

    Widget contextHeader({
      required String title,
      required String subtitle,
      String? logoUrl,
      Widget? trailing,
    }) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            if (logoUrl != null && logoUrl.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    logoUrl,
                    width: 24,
                    height: 24,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subtitle.toUpperCase(),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                  Text(
                    title,
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            if (trailing != null) trailing,
          ],
        ),
      );
    }

    if (provider != null) {
      final name = provider.displayName.trim();
      rows.add(contextHeader(
        title: name.isEmpty ? l10n.deliveryDetailSectionProvider : name,
        subtitle: l10n.deliveryDetailSectionProvider,
        trailing: provider.verified == true
            ? Icon(Icons.verified_rounded, size: 16, color: cs.primary)
            : null,
      ));
      rows.add(InfoList(rows: [
        (
          l10n.verifiedLabel,
          provider.verified == null
              ? l10n.unknownLabel
              : provider.verified!
                  ? l10n.verifiedLabel
                  : l10n.unverifiedLabel,
        ),
      ]));
    }

    if (broker != null) {
      if (rows.isNotEmpty) rows.add(const Divider(height: 20));
      rows.add(contextHeader(
        title: broker.displayName,
        subtitle: l10n.deliveryDetailSectionBroker,
        logoUrl: broker.logoUrl,
        trailing: broker.verified
            ? Icon(Icons.verified_rounded, size: 16, color: cs.primary)
            : null,
      ));
      rows.add(InfoList(rows: [
        if (broker.name != null && broker.name!.trim().isNotEmpty)
          (l10n.deliveryDetailFieldBrokerName, broker.name!),
        if (broker.label != null && broker.label!.trim().isNotEmpty)
          (l10n.deliveryDetailFieldBrokerLabel, broker.label!),
      ]));
    }

    return _card(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows,
    ));
  }

  // ============================================================================
  // Products
  // ============================================================================

  Widget _buildProductSelection(AppLocalizations l10n) {
    final scope = _effectiveProviderId;
    final allowed = widget.initialProductIds.toSet();

    final visible = context.watch<ProductNotifier>().products.where((p) {
      final id = p.id_product ?? 0;
      return id > 0 &&
          allowed.contains(id) &&
          (scope <= 0 || p.product_provider_id == scope);
    }).toList();

    final filtered = _searchQuery.isEmpty
        ? visible
        : visible.where((p) {
            final q = _searchQuery.toLowerCase();
            return (p.product_name ?? '').toLowerCase().contains(q) ||
                (p.product_brand ?? '').toLowerCase().contains(q) ||
                (p.product_barcode ?? '').toLowerCase().contains(q);
          }).toList();

    final selected =
        visible.where((p) => _selected.contains(p.id_product)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (visible.length > 5) ...[
          _buildSearchBox(l10n),
          const SizedBox(height: 10),
        ],
        if (selected.isNotEmpty) ...[
          _buildSelectionSummary(selected, l10n),
          const SizedBox(height: 10),
        ],
        if (visible.isEmpty)
          _buildEmptyBox(
            message: l10n.deliveryDetailsNoProducts,
            icon: Icons.inventory_2_outlined,
          )
        else if (filtered.isEmpty)
          _buildEmptyBox(
            message: l10n.deliveryDetailsNoMatches(_searchQuery),
            icon: Icons.search_off,
            action: TextButton(
              onPressed: () => _searchController.clear(),
              child: Text(l10n.commonClear),
            ),
          )
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320),
            child: _card(
              ListView.separated(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                itemCount: filtered.length,
                separatorBuilder: (_, __) => Divider(
                  height: 1,
                  color: Theme.of(context)
                      .colorScheme
                      .outlineVariant
                      .withOpacity(0.3),
                ),
                itemBuilder: (_, i) => _buildProductRow(filtered[i], l10n),
              ),
              padding: EdgeInsets.zero,
            ),
          ),
      ],
    );
  }

  Widget _buildSearchBox(AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: l10n.deliveryDetailsProductSearchHint,
          prefixIcon: Icon(Icons.search, color: cs.onSurfaceVariant),
          suffixIcon: _searchQuery.isEmpty
              ? null
              : IconButton(
                  icon: Icon(Icons.close_rounded,
                      size: 18, color: cs.onSurfaceVariant),
                  onPressed: _searchController.clear,
                ),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        ),
      ),
    );
  }

  Widget _buildProductRow(Product product, AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    final id = product.id_product ?? 0;
    final selected = _selected.contains(id);
    final stock = product.product_quantity ?? 0;
    final outOfStock = stock <= 0;
    final name = (product.product_name?.trim().isNotEmpty ?? false)
        ? product.product_name!
        : l10n.deliveryDetailsProductFallback(id);
    final brand = product.product_brand?.trim() ?? '';
    final color = outOfStock ? cs.error : Colors.green.shade600;

    return Material(
      color: selected ? cs.primary.withOpacity(0.06) : Colors.transparent,
      child: InkWell(
        onTap: outOfStock ? null : () => _toggleProduct(id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? cs.primary : Colors.transparent,
                  border: Border.all(
                    color: selected ? cs.primary : cs.outline.withOpacity(0.5),
                    width: 2,
                  ),
                ),
                alignment: Alignment.center,
                child: selected
                    ? Icon(Icons.check_rounded, size: 14, color: cs.onPrimary)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w600,
                        color: outOfStock
                            ? cs.onSurface.withOpacity(0.4)
                            : cs.onSurface,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        if (brand.isNotEmpty) ...[
                          Flexible(
                            child: Text(
                              brand,
                              style: TextStyle(
                                fontSize: 12,
                                color: cs.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        _pill(
                          outOfStock
                              ? l10n.deliveryDetailsStockOut
                              : l10n.deliveryDetailsStockIn(stock),
                          color,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSelectionSummary(
    List<Product> selected,
    AppLocalizations l10n,
  ) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.primaryContainer.withOpacity(0.35),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.primary.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () =>
                setState(() => _selectionExpanded = !_selectionExpanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, size: 18, color: cs.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.deliveryDetailsProductsSelected(selected.length),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: cs.onPrimaryContainer,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _selectionExpanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(Icons.expand_more_rounded,
                        size: 20, color: cs.onPrimaryContainer),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _selectionExpanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: selected
                          .map((p) => _buildSelectedChip(p, l10n))
                          .toList(),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedChip(Product p, AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    final name = (p.product_name?.trim().isNotEmpty ?? false)
        ? p.product_name!
        : l10n.deliveryDetailsProductFallback(p.id_product ?? 0);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.primary.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 160),
            child: Text(
              name,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 4),
          InkWell(
            onTap: () => _toggleProduct(p.id_product ?? 0),
            borderRadius: BorderRadius.circular(50),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(Icons.close_rounded,
                  size: 14, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyBox({
    required String message,
    required IconData icon,
    Widget? action,
  }) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(icon, color: cs.onSurfaceVariant, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
          ),
          if (action != null) action,
        ],
      ),
    );
  }

  void _toggleProduct(int id) {
    setState(() {
      if (!_selected.add(id)) _selected.remove(id);
    });
  }

  // ============================================================================
  // Packages
  // ============================================================================

  Widget _buildPackages(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < _packages.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _buildPackageRow(i, l10n),
          ),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: () => setState(() => _packages.add(PackageInput())),
              icon: const Icon(Icons.add, size: 18),
              label: Text(l10n.deliveryDetailsAddPackage),
            ),
            const Spacer(),
            Text(
              l10n.deliveryDetailsPackageSummary(
                _packages.length,
                _totalWeight?.toStringAsFixed(2) ?? '—',
              ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPackageRow(int index, AppLocalizations l10n) {
    final input = _packages[index];
    final canRemove = _packages.length > 1;

    Widget dimField(
      TextEditingController controller,
      String label, {
      bool compact = false,
    }) {
      return TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: !compact,
          contentPadding: compact
              ? const EdgeInsets.fromLTRB(10, 14, 10, 8)
              : const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          labelStyle: TextStyle(fontSize: compact ? 12 : 14),
          floatingLabelStyle: TextStyle(fontSize: compact ? 11 : 12),
        ),
        validator: (value) {
          final d = double.tryParse(value ?? '');
          return (d == null || d <= 0)
              ? l10n.deliveryDetailsValidationRequired
              : null;
        },
      );
    }

    Widget unitDropdown({required bool compact}) {
      return DropdownButtonFormField<String>(
        value: input.unit,
        isExpanded: true,
        decoration: const InputDecoration(
          labelText: 'Unit',
          border: OutlineInputBorder(),
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        ),
        items: const [
          DropdownMenuItem(value: 'm', child: Text('m')),
          DropdownMenuItem(value: 'cm', child: Text('cm')),
        ],
        onChanged: (v) {
          if (v != null) input.unit = v;
        },
      );
    }

    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header row: index + remove button
          Row(
            children: [
              Text(
                '#${index + 1}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: canRemove
                    ? () => setState(() {
                          _packages.removeAt(index).dispose();
                          _totalWeight = _sumPackageWeights();
                        })
                    : null,
                icon: const Icon(Icons.remove_circle_outline, size: 20),
                tooltip: l10n.deliveryDetailsRemovePackage,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          // Dimensions
          LayoutBuilder(
            builder: (context, c) {
              final compact = c.maxWidth < 360;
              if (compact) {
                // Narrow: three dims on one row, unit below.
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: dimField(
                            input.length,
                            l10n.deliveryDetailsDimensionLength,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: dimField(
                            input.width,
                            l10n.deliveryDetailsDimensionWidth,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: dimField(
                            input.height,
                            l10n.deliveryDetailsDimensionHeight,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(
                        width: 96,
                        child: unitDropdown(compact: true),
                      ),
                    ),
                  ],
                );
              }
              // Wide: single row with the unit inline.
              return Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: dimField(
                      input.length,
                      l10n.deliveryDetailsDimensionLength,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: dimField(
                      input.width,
                      l10n.deliveryDetailsDimensionWidth,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 2,
                    child: dimField(
                      input.height,
                      l10n.deliveryDetailsDimensionHeight,
                    ),
                  ),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 72,
                    child: unitDropdown(compact: false),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          // Weight row (unchanged shape, but same technique applies)
          LayoutBuilder(
            builder: (context, c) {
              final compact = c.maxWidth < 360;
              final weightField = TextFormField(
                controller: input.weight,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: l10n.deliveryDetailsPackageWeightLabel(index + 1),
                  border: const OutlineInputBorder(),
                  isDense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                ),
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return null;
                  final w = double.tryParse(text);
                  return (w == null || w < 0)
                      ? l10n.deliveryDetailsValidationEnterWeight
                      : null;
                },
                onChanged: (_) =>
                    setState(() => _totalWeight = _sumPackageWeights()),
              );
              final weightUnitField = DropdownButtonFormField<String>(
                value: input.weightUnit,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Unit',
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                ),
                items: const [
                  DropdownMenuItem(value: 'kg', child: Text('kg')),
                  DropdownMenuItem(value: 'g', child: Text('g')),
                ],
                onChanged: (v) {
                  if (v == null) return;
                  setState(() {
                    input.weightUnit = v;
                    _totalWeight = _sumPackageWeights();
                  });
                },
              );
              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    weightField,
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: SizedBox(width: 96, child: weightUnitField),
                    ),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(flex: 4, child: weightField),
                  const SizedBox(width: 6),
                  SizedBox(width: 78, child: weightUnitField),
                ],
              );
            },
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
    );
  }

  double? _sumPackageWeights() {
    double totalKg = 0;
    bool any = false;
    for (final pkg in _packages) {
      final raw = double.tryParse(pkg.weight.text.trim());
      if (raw == null) continue;
      any = true;
      totalKg += pkg.weightUnit == 'g' ? raw / 1000 : raw;
    }
    return any ? totalKg : null;
  }

  // ============================================================================
  // Shipping
  // ============================================================================

  Widget _buildShipping(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _feeController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: l10n.deliveryDetailsFeeLabel,
            helperText: l10n.deliveryDetailsFeeHelper,
            prefixIcon: const Icon(Icons.payments_outlined),
            border: const OutlineInputBorder(),
          ),
          validator: (value) {
            final text = value?.trim() ?? '';
            if (text.isEmpty) return null;
            final f = double.tryParse(text);
            if (f == null) return l10n.deliveryDetailsValidationEnterAmount;
            if (f < 0) return l10n.deliveryDetailsValidationFeeNegative;
            return null;
          },
        ),
        const SizedBox(height: 12),
        _buildBrokerPicker(l10n),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: _shippingMethod,
          decoration: InputDecoration(
            labelText: l10n.deliveryDetailsShippingMethodLabel,
            border: const OutlineInputBorder(),
          ),
          items: _shippingMethods
              .map((m) => DropdownMenuItem(
                    value: m,
                    child: Text(DeliveryShippingConfig.labelFor(m, l10n)),
                  ))
              .toList(),
          onChanged: (v) => setState(() => _shippingMethod = v!),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _hsCodeController,
          decoration: InputDecoration(
            labelText: l10n.deliveryDetailsHsCodeLabel,
            border: const OutlineInputBorder(),
          ),
        ),
      ],
    );
  }

  Widget _buildBrokerPicker(AppLocalizations l10n) {
    final cs = Theme.of(context).colorScheme;
    final notifier = context.watch<DeliveryChangeNotifier>();
    final brokers = notifier.brokers;
    final loading = notifier.isBrokersLoading;
    final error = notifier.brokerError;

    final ids = brokers.map((b) => b.id).toSet();
    final pending = _selectedBrokerId;
    final missing = pending != null && pending > 0 && !ids.contains(pending);

    final helper = loading
        ? l10n.deliveryDetailsBrokerLoading
        : error != null
            ? l10n.deliveryDetailsBrokerLoadFailed
            : brokers.isEmpty
                ? l10n.deliveryDetailsBrokerNoneAvailable
                : l10n.deliveryDetailsBrokerHelper(brokers.length);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<int?>(
          value: pending,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: l10n.deliveryDetailsBrokerLabel,
            prefixIcon: const Icon(Icons.store_mall_directory_outlined),
            border: const OutlineInputBorder(),
            helperText: helper,
            helperMaxLines: 2,
          ),
          items: [
            DropdownMenuItem<int?>(
              value: null,
              child: Text(
                l10n.deliveryDetailsBrokerNone,
                style: TextStyle(
                  color: cs.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            if (missing)
              DropdownMenuItem<int?>(
                value: pending,
                child: Text(
                  l10n.unknown,
                  style: TextStyle(
                    color: cs.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ...brokers.map((b) => DropdownMenuItem<int?>(
                  value: b.id,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          b.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!b.verified) ...[
                        const SizedBox(width: 8),
                        _pill(
                          l10n.deliveryDetailsBrokerUnverified,
                          cs.error,
                        ),
                      ],
                    ],
                  ),
                )),
          ],
          onChanged:
              loading ? null : (v) => setState(() => _selectedBrokerId = v),
        ),
        if (error != null && brokers.isEmpty && !loading)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => widget.notifier.refreshBrokers(),
              icon: const Icon(Icons.refresh, size: 16),
              label: Text(l10n.commonRetry),
            ),
          ),
      ],
    );
  }

  // ============================================================================
  // Additional
  // ============================================================================

  Widget _buildAdditional(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: _goodsController,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: l10n.deliveryDetailsGoodsLabel,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _instructionsController,
          maxLines: 2,
          decoration: InputDecoration(
            labelText: l10n.deliveryDetailsInstructionsLabel,
            border: const OutlineInputBorder(),
          ),
        ),
      ],
    );
  }

  Widget _buildSubmit(AppLocalizations l10n) {
    if (_isLoading) return const Center(child: CircularProgressIndicator());
    return SizedBox(
      height: 54,
      child: FilledButton(
        onPressed: () => _submit(l10n),
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        child: Text(
          l10n.deliveryDetailsSaveButton,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }

  // ============================================================================
  // Commit
  // ============================================================================

  Map<String, dynamic> _buildFields() {
    final scope = _effectiveProviderId;
    final selectedIds = context
        .read<ProductNotifier>()
        .products
        .where((p) =>
            _selected.contains(p.id_product) &&
            (scope <= 0 || p.product_provider_id == scope))
        .map((p) => p.id_product ?? 0)
        .where((id) => id > 0)
        .toList();

    final dimensionsWire =
        _packages.map((p) => p.toWire()).where((s) => s.isNotEmpty).join(', ');

    final feeText = _feeController.text.trim();

    return {
      'delivery_package_count': _packages.length,
      'delivery_total_weight': _totalWeight ?? _sumPackageWeights(),
      'delivery_cargo_dimensions': dimensionsWire,
      'delivery_shipping_method': _shippingMethod,
      'delivery_broker_id': _selectedBrokerId,
      if (feeText.isNotEmpty && double.tryParse(feeText) != null)
        'delivery_fee': double.parse(feeText),
      if (_goodsController.text.trim().isNotEmpty)
        'delivery_goods_description': _goodsController.text.trim(),
      if (_instructionsController.text.trim().isNotEmpty)
        'delivery_special_instructions': _instructionsController.text.trim(),
      if (_hsCodeController.text.trim().isNotEmpty)
        'hs_code': _hsCodeController.text.trim(),
      if (selectedIds.isNotEmpty) 'selected_product_ids': selectedIds,
    };
  }

  Future<void> _submit(AppLocalizations l10n) async {
    if (!_formKey.currentState!.validate()) return;

    final fields = _buildFields();
    setState(() => _isLoading = true);

    try {
      final success = await widget.onCommit(fields);
      if (!mounted) return;
      if (success) {
        Navigator.pop(context, fields);
      } else {
        _snack(l10n.deliveryDetailsSaveFailed);
      }
    } catch (_) {
      if (mounted) _snack(l10n.deliveryDetailsSaveFailed);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: Theme.of(context).colorScheme.error,
        behavior: SnackBarBehavior.floating,
      ));
  }
}

// ============================================================================
// Value type: package input
// ============================================================================
