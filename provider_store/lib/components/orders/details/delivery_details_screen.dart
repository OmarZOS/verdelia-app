// lib/provider_store/screens/DeliveryDetailScreen.dart
import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider_store/components/delivery/DeliveryDetailsSheet.dart';
import 'package:provider_store/components/delivery/DeliveryTransitionSheet.dart';
import 'package:verdelia_core/app/AppUser.dart';
import 'package:verdelia_core/business/Delivery.dart';
import 'package:verdelia_core/business/DeliveryBroker.dart';
import 'package:verdelia_core/business/delivery_provider.dart';
import 'package:verdelia_core/business/finance/FinancialDocument.dart';
import 'package:event/delivery_change_notifier.dart';
import 'package:event/product_change_notifier.dart';
import 'package:verdelia_core/business/finance/OrderedItem.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';
import 'package:provider/provider.dart';

// ============================================================================
// DELIVERY DETAIL SCREEN
// ============================================================================

class DeliveryDetailScreen extends StatelessWidget {
  final Delivery delivery;
  final DeliveryChangeNotifier notifier;

  const DeliveryDetailScreen({
    super.key,
    required this.delivery,
    required this.notifier,
  });

  Delivery _live(DeliveryChangeNotifier n) =>
      n.getDeliveryByIdSync(delivery.idDelivery) ?? delivery;

  @override
  Widget build(BuildContext context) {
    return Consumer<DeliveryChangeNotifier>(
      builder: (context, n, _) {
        final live = _live(n);
        final cs = Theme.of(context).colorScheme;
        final l10n = AppLocalizations.of(context)!;
        final status = DeliveryStatusConfig.fromStatus(
          live.deliveryStatus.wireValue,
          l10n,
        );
        final items = live.orderedItems;

        return Scaffold(
          backgroundColor: cs.surface,
          appBar: _buildAppBar(context, l10n, live),
          body: SafeArea(
            top: false,
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                16,
                8,
                16,
                live.canBeUpdated ? 120 : 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StatusHero(delivery: live, status: status),
                  const SizedBox(height: 16),

                  // ── Invoice (read-only) ──
                  if (live.invoice != null)
                    _Section(
                      icon: Icons.receipt_long_outlined,
                      title: l10n.deliveryDetails,
                      child: _InvoiceBlock(invoice: live.invoice!),
                    ),
                  if (live.invoice != null) const SizedBox(height: 12),

                  // ── Items (read-only) ──
                  if (items.isNotEmpty)
                    _Section(
                      icon: Icons.shopping_bag_outlined,
                      title: l10n.deliveryDetailSectionItems,
                      badge: l10n.deliveryDetailSectionItemsCount(items.length),
                      child: _ItemsBlock(items: items),
                    ),
                  if (items.isNotEmpty) const SizedBox(height: 12),

                  // ── Provider ──

                  // ── Broker ──
                  if (live.deliveryBroker != null)
                    _Section(
                      icon: Icons.handshake_outlined,
                      title: l10n.deliveryDetailSectionBroker,
                      child: _BrokerBlock(broker: live.deliveryBroker!),
                    ),
                  if (live.deliveryBroker != null) const SizedBox(height: 12),

                  // ── Recipient + address ──
                  if ((live.recipientPersonId ?? 0) > 0 ||
                      (live.recipientProviderId ?? 0) > 0 ||
                      live.deliveryAddress != null ||
                      (live.addressId ?? 0) > 0)
                    _Section(
                      icon: Icons.location_on_outlined,
                      title: l10n.deliveryDetailSectionDestination,
                      child: _DestinationBlock(delivery: live),
                    ),
                  if ((live.recipientPersonId ?? 0) > 0 ||
                      (live.recipientProviderId ?? 0) > 0 ||
                      live.deliveryAddress != null ||
                      (live.addressId ?? 0) > 0)
                    const SizedBox(height: 12),

                  // ── Shipping ──
                  _Section(
                    icon: Icons.local_shipping_outlined,
                    title: l10n.deliveryDetailSectionShipping,
                    child: _ShippingBlock(delivery: live),
                  ),
                  const SizedBox(height: 12),

                  // ── Metadata ──
                  _Section(
                    icon: Icons.info_outline_rounded,
                    title: l10n.deliveryDetailSectionMetadata,
                    initiallyExpanded: false,
                    child: _MetadataBlock(delivery: live),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: live.canBeUpdated
              ? _BottomActions(
                  delivery: live,
                  onTransition: (action) =>
                      _openTransitionSheet(context, live, action),
                )
              : null,
        );
      },
    );
  }

  AppBar _buildAppBar(
    BuildContext context,
    AppLocalizations l10n,
    Delivery live,
  ) {
    final cs = Theme.of(context).colorScheme;
    return AppBar(
      elevation: 0,
      scrolledUnderElevation: 2,
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      title: Text(
        l10n.deliveryDetailTitleWithId(live.idDelivery),
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh_rounded),
          tooltip: l10n.deliveryDetailRefreshTooltip,
          onPressed: () async {
            await notifier.reconcileDelivery(live.idDelivery);
            if (!context.mounted) return;
            _snack(context, l10n.deliveryDetailRefreshing);
          },
        ),
        if (live.canBeUpdated)
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: l10n.deliveryDetailEditTooltip,
            onPressed: () => _openDetailsSheet(context, live),
          ),
      ],
    );
  }

  Future<void> _openDetailsSheet(
    BuildContext context,
    Delivery live,
  ) async {
    final productNotifier = context.read<ProductNotifier>();
    final providerId = live.deliveryProviderId ?? notifier.currentProviderId;

    final initialProductIds =
        await _resolveProviderProductIds(live, productNotifier, providerId);
    if (!context.mounted) return;

    await DeliveryDetailsSheet.open(
      context,
      notifier: notifier,
      delivery: live,
      providerId: providerId,
      initialProductIds: initialProductIds,
    );
  }

  Future<void> _openTransitionSheet(
    BuildContext context,
    Delivery live,
    DeliveryAction action,
  ) async {
    final performed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DeliveryTransitionSheet(
        notifier: notifier,
        delivery: live,
        action: action,
      ),
    );

    if (performed != true || !context.mounted) return;
    await notifier.reconcileDelivery(live.idDelivery);
  }

  Future<List<int>> _resolveProviderProductIds(
    Delivery live,
    ProductNotifier productNotifier,
    int providerId,
  ) async {
    // The details sheet resolves its own product list from
    // `ProductNotifier` and the delivery's `orderedItems`. Nothing
    // to resolve here.
    return const <int>[];
  }

  static void _snack(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    final cs = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? cs.errorContainer : cs.tertiaryContainer,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.all(12),
          duration: const Duration(seconds: 2),
        ),
      );
  }
}

// ============================================================================
// BOTTOM ACTIONS
// ============================================================================

class _BottomActions extends StatelessWidget {
  final Delivery delivery;
  final Future<void> Function(DeliveryAction action) onTransition;

  const _BottomActions({
    required this.delivery,
    required this.onTransition,
  });

  DeliveryAction? get _next {
    for (final a in DeliveryAction.values) {
      if (a.isApplicableTo(delivery) && !a.isDestructive) return a;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final next = _next;

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      decoration: BoxDecoration(
        color: cs.surface,
        border: Border(
          top: BorderSide(color: cs.outlineVariant.withOpacity(0.5)),
        ),
      ),
      child: Row(
        children: [
          if (delivery.canBeCancelled) ...[
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => onTransition(DeliveryAction.cancel),
                icon: const Icon(Icons.close_rounded, size: 18),
                label: Text(l10n.deliveryDetailActionCancel),
                style: OutlinedButton.styleFrom(
                  foregroundColor: cs.error,
                  side: BorderSide(color: cs.error.withOpacity(0.4)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              onPressed: next == null ? null : () => onTransition(next),
              icon: Icon(next?.icon ?? Icons.check_circle_rounded, size: 18),
              label: Text(
                next?.verb(l10n) ?? '—',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: cs.primary,
                foregroundColor: cs.onPrimary,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// STATUS HERO
// ============================================================================

class _StatusHero extends StatelessWidget {
  final Delivery delivery;
  final DeliveryStatusConfig status;

  const _StatusHero({required this.delivery, required this.status});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    final Decimal? fee = delivery.deliveryFee;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            status.color.withOpacity(0.15),
            status.color.withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: status.color.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: status.color.withOpacity(0.20),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(status.icon, color: status.color, size: 28),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status.label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: status.color,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.deliveryDetailTitleWithId(delivery.idDelivery),
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                    letterSpacing: -0.3,
                  ),
                ),
                if (delivery.updatedAt != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    _relativeTime(delivery.updatedAt!, l10n),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (fee != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  l10n.deliveryDetailFieldFee,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  l10n.price(fee.toStringAsFixed(2)),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: cs.onSurface,
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  static String _relativeTime(DateTime ts, AppLocalizations l10n) {
    final diff = DateTime.now().difference(ts);
    if (diff.inSeconds < 60) return l10n.deliveryDetailUpdatedJustNow;
    if (diff.inMinutes < 60) {
      return l10n.deliveryDetailUpdatedMinutesAgo(diff.inMinutes);
    }
    if (diff.inHours < 24) {
      return l10n.deliveryDetailUpdatedHoursAgo(diff.inHours);
    }
    if (diff.inDays < 7) {
      return l10n.deliveryDetailUpdatedDaysAgo(diff.inDays);
    }
    return l10n.deliveryDetailUpdatedOnDate(ts.day, ts.month, ts.year);
  }
}

// ============================================================================
// SECTION
// ============================================================================

class _Section extends StatefulWidget {
  final IconData icon;
  final String title;
  final String? badge;
  final Widget child;
  final bool initiallyExpanded;

  const _Section({
    required this.icon,
    required this.title,
    required this.child,
    this.badge,
    this.initiallyExpanded = true,
  });

  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
              child: Row(
                children: [
                  Icon(widget.icon, size: 20, color: cs.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  if (widget.badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        widget.badge!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      Icons.expand_more_rounded,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: widget.child,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// INFO ROW
// ============================================================================

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool copyable;
  final bool emphasized;

  const _InfoRow({
    required this.label,
    required this.value,
    this.copyable = false,
    this.emphasized = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    final valueWidget = Text(
      value,
      style: theme.textTheme.bodyMedium?.copyWith(
        fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
        color: cs.onSurface,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: copyable
                ? GestureDetector(
                    onLongPress: () {
                      Clipboard.setData(ClipboardData(text: value));
                      DeliveryDetailScreen._snack(
                        context,
                        l10n.deliveryDetailCopiedToClipboard,
                      );
                    },
                    child: Row(
                      children: [
                        Flexible(child: valueWidget),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.copy_rounded,
                          size: 13,
                          color: cs.onSurfaceVariant.withOpacity(0.5),
                        ),
                      ],
                    ),
                  )
                : valueWidget,
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// INVOICE BLOCK
// ============================================================================

class _InvoiceBlock extends StatelessWidget {
  final FinancialDocument invoice;

  const _InvoiceBlock({required this.invoice});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final inv = invoice;

    final rows = <Widget>[];

    void add(String label, String? value, {bool copyable = false}) {
      if (value == null) return;
      final text = value.trim();
      if (text.isEmpty || text == 'null') return;
      rows.add(_InfoRow(label: label, value: text, copyable: copyable));
    }

    add(
      l10n.deliveryDetailFieldInvoiceNumber,
      inv.documentNumber,
      copyable: true,
    );
    add(
      l10n.deliveryDetailFieldInvoiceStatus,
      _statusLabel(inv, l10n),
    );
    add(
      l10n.deliveryDetailFieldInvoiceIssued,
      _fmtDate(inv.issueDate),
    );
    if (inv.dueDate != null) {
      add(
        l10n.deliveryDetailFieldInvoiceDue,
        _fmtDate(inv.dueDate!),
      );
    }
    add(
      l10n.deliveryDetailFieldInvoiceTotal,
      l10n.price(inv.documentAmount.toStringAsFixed(2)),
    );
    if (inv.totalReceived > Decimal.zero) {
      add(
        l10n.paid,
        l10n.price(inv.totalReceived.toStringAsFixed(2)),
      );
    }
    if (inv.outstandingBalance > Decimal.zero) {
      add(
        l10n.outstanding,
        l10n.price(inv.outstandingBalance.toStringAsFixed(2)),
      );
    }
    if (inv.additionalFees > Decimal.zero) {
      add(
        l10n.deliveryDetailFieldInvoiceAdditional,
        l10n.price(inv.additionalFees.toStringAsFixed(2)),
      );
    }

    if (rows.isEmpty) {
      return _EmptyHint(text: l10n.deliveryDetailEmptyMetadata);
    }

    final statusColor = _statusColor(inv, cs);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: statusColor.withOpacity(0.14),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            inv.displayPaymentStatus.toUpperCase(),
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: statusColor,
              letterSpacing: 0.4,
            ),
          ),
        ),
        const SizedBox(height: 10),
        ...rows,
        if (inv.paymentPercentage > Decimal.zero &&
            inv.paymentPercentage < Decimal.fromInt(100)) ...[
          const SizedBox(height: 12),
          _paymentProgress(inv, cs),
        ],
      ],
    );
  }

  Widget _paymentProgress(FinancialDocument inv, ColorScheme cs) {
    final pct = inv.paymentPercentage.toDouble() / 100.0;
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct.clamp(0.0, 1.0),
              minHeight: 6,
              backgroundColor: cs.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(cs.primary),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          '${(pct * 100).toStringAsFixed(0)}%',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: cs.primary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  String _statusLabel(FinancialDocument inv, AppLocalizations l10n) {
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
      case 'unpaid':
      default:
        return l10n.invoiceStatusUnpaid;
    }
  }

  Color _statusColor(FinancialDocument inv, ColorScheme cs) {
    if (inv.isPaid) return Colors.green;
    if (inv.isOverdue) return cs.error;
    if (inv.isPartiallyPaid) return Colors.orange;
    if (inv.isCanceled) return cs.onSurfaceVariant;
    return Colors.blue;
  }

  static String _fmtDate(DateTime dt) => '${dt.day.toString().padLeft(2, '0')}/'
      '${dt.month.toString().padLeft(2, '0')}/'
      '${dt.year}';
}

// ============================================================================
// ITEMS BLOCK
// ============================================================================

class _ItemsBlock extends StatelessWidget {
  final List<OrderedItem> items;

  const _ItemsBlock({required this.items});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          _itemRow(items[i], i, cs, theme, l10n),
          if (i != items.length - 1)
            Divider(
              height: 20,
              color: cs.outlineVariant.withOpacity(0.3),
            ),
        ],
        const SizedBox(height: 12),
        _totalsBlock(items, cs, theme, l10n),
      ],
    );
  }

  Widget _itemRow(
    OrderedItem item,
    int index,
    ColorScheme cs,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    final product = item.orderedProduct;
    final name = (product?.productName.trim().isNotEmpty ?? false)
        ? product!.productName
        : l10n.deliveryDetailsProductFallback(item.orderedProductId ?? 0);
    final brand = product?.productBrand.trim() ?? '';
    final isDelivered = item.isDelivered;
    final statusLabel = _statusLabel(item, l10n);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32,
          height: 32,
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
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: cs.onSurface,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (brand.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  brand,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 4),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: cs.outlineVariant.withOpacity(0.5),
                      ),
                    ),
                    child: Text(
                      '× ${item.orderedQuantity}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '${l10n.price(item.unitPrice.toStringAsFixed(2))} / unit',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (statusLabel != null) ...[
                const SizedBox(height: 4),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isDelivered
                          ? Icons.check_circle_rounded
                          : Icons.local_shipping_outlined,
                      size: 12,
                      color: isDelivered
                          ? Colors.green.shade600
                          : cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      statusLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: isDelivered
                            ? Colors.green.shade700
                            : cs.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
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

  Widget _totalsBlock(
    List<OrderedItem> items,
    ColorScheme cs,
    ThemeData theme,
    AppLocalizations l10n,
  ) {
    final subtotal = items.fold(
      Decimal.zero,
      (sum, item) => sum + item.priceBeforeVat,
    );
    final vatTotal = items.fold(
      Decimal.zero,
      (sum, item) => sum + item.vatAmount,
    );
    final total = items.fold(
      Decimal.zero,
      (sum, item) => sum + item.totalPrice,
    );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.35),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.4)),
      ),
      child: Column(
        children: [
          _totalsLine(
            theme,
            cs,
            l10n.subtotal,
            l10n.price(subtotal.toStringAsFixed(2)),
          ),
          if (vatTotal > Decimal.zero) ...[
            const SizedBox(height: 4),
            _totalsLine(
              theme,
              cs,
              l10n.vatLabel,
              l10n.price(vatTotal.toStringAsFixed(2)),
              valueColor: Colors.blue.shade700,
            ),
          ],
          const Divider(height: 16),
          _totalsLine(
            theme,
            cs,
            l10n.deliveryDetailTotalsTotal,
            l10n.price(total.toStringAsFixed(2)),
            emphasized: true,
          ),
        ],
      ),
    );
  }

  Widget _totalsLine(
    ThemeData theme,
    ColorScheme cs,
    String label,
    String value, {
    Color? valueColor,
    bool emphasized = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: cs.onSurfaceVariant,
            fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: emphasized ? FontWeight.w800 : FontWeight.w600,
            color: valueColor ?? cs.onSurface,
          ),
        ),
      ],
    );
  }

  String? _statusLabel(OrderedItem item, AppLocalizations l10n) {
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
}

// ============================================================================
// PROVIDER BLOCK
// ============================================================================

class _ProviderBlock extends StatelessWidget {
  final DeliveryProvider provider;

  const _ProviderBlock({required this.provider});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rows = <Widget>[];

    void add(String label, dynamic value, {bool copyable = false}) {
      if (value == null) return;
      final text = value.toString().trim();
      if (text.isEmpty || text == 'null' || text == '0') return;
      rows.add(_InfoRow(label: label, value: text, copyable: copyable));
    }

    add(l10n.deliveryDetailFieldProviderId, provider.idProductProvider,
        copyable: true);
    add(l10n.deliveryDetailFieldProviderUserId, provider.userId,
        copyable: true);
    add(l10n.deliveryDetailFieldProviderWalletId, provider.walletId,
        copyable: true);
    add(l10n.deliveryDetailFieldProviderTypeId, provider.typeId,
        copyable: true);

    if (rows.isEmpty) {
      return _EmptyHint(text: l10n.deliveryDetailEmptyMetadata);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }
}

// ============================================================================
// BROKER BLOCK
// ============================================================================

class _BrokerBlock extends StatelessWidget {
  final DeliveryBroker broker;

  const _BrokerBlock({required this.broker});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final rows = <Widget>[];

    void add(String label, String? value) {
      if (value == null || value.trim().isEmpty) return;
      rows.add(_InfoRow(label: label, value: value));
    }

    add(l10n.deliveryDetailFieldBrokerName, broker.name);
    add(l10n.deliveryDetailFieldBrokerLabel, broker.label);
    add(
      l10n.deliveryDetailFieldBrokerVerified,
      broker.verified ? l10n.verifiedLabel : l10n.unverifiedLabel,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (broker.logoUrl != null && broker.logoUrl!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.network(
                    broker.logoUrl!,
                    width: 36,
                    height: 36,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    broker.displayName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (broker.verified)
                  Icon(Icons.verified_rounded, size: 16, color: cs.primary),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    broker.displayName,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (broker.verified)
                  Icon(Icons.verified_rounded, size: 16, color: cs.primary),
              ],
            ),
          ),
        ...rows,
      ],
    );
  }
}

// ============================================================================
// DESTINATION BLOCK
// ============================================================================

class _DestinationBlock extends StatelessWidget {
  final Delivery delivery;

  const _DestinationBlock({required this.delivery});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final rows = <Widget>[];

    void add(String label, dynamic value, {bool copyable = false}) {
      if (value == null) return;
      final text = value.toString().trim();
      if (text.isEmpty || text == 'null' || text == '0') return;
      rows.add(_InfoRow(label: label, value: text, copyable: copyable));
    }

    // ── Recipient ──
    final user = delivery.recipientAppUser;
    final person = delivery.recipientPerson;

// Prefer the AppUser header when it has a usable name; otherwise
// build an equivalent header from `recipientPerson`.
    final headerUser =
        (user != null && user.displayName.isNotEmpty) ? user : null;
    final recipientHeader = _recipientHeader(
      headerUser,
      theme,
      cs,
      context,
      fallbackName: person?.fullName,
      fallbackEmail: person?.email,
      fallbackPhone: person?.phone,
    );
    if (recipientHeader != null) {
      rows.add(recipientHeader);
    } else if ((delivery.recipientPersonId ?? 0) > 0) {
      add(
        l10n.deliveryDetailFieldRecipientPerson,
        delivery.recipientName ?? 'Person #${delivery.recipientPersonId}',
      );
    } else if ((delivery.recipientProviderId ?? 0) > 0) {
      add(
        l10n.deliveryDetailFieldRecipientProvider,
        'Provider #${delivery.recipientProviderId}',
      );
    }

    // ── Address ──
    final address = delivery.deliveryAddress;
    if (address != null) {
      if (address.fullAddress.isNotEmpty) {
        add(l10n.deliveryDetailFieldAddress, address.fullAddress);
      }
      if (address.addressStreet != null && address.addressStreet!.isNotEmpty) {
        add(l10n.deliveryDetailFieldStreet, address.addressStreet!);
      }
      if (address.addressCity != null && address.addressCity!.isNotEmpty) {
        add(l10n.deliveryDetailFieldCity, address.addressCity!);
      }
      if (address.addressPostalCode != null &&
          address.addressPostalCode!.isNotEmpty) {
        add(l10n.deliveryDetailFieldPostalCode, address.addressPostalCode!);
      }
      if (address.addressCountry != null &&
          address.addressCountry!.isNotEmpty) {
        add(l10n.deliveryDetailFieldCountry, address.addressCountry!);
      }
    }

    if (rows.isEmpty) {
      return _EmptyHint(text: l10n.deliveryDetailEmptyDestination);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }

  Widget? _recipientHeader(
    AppUser? user,
    ThemeData theme,
    ColorScheme cs,
    BuildContext context, {
    String? fallbackName,
    String? fallbackEmail,
    String? fallbackPhone,
  }) {
    final name = (user?.displayName.isNotEmpty ?? false)
        ? user!.displayName
        : (fallbackName ?? '');
    final username = user?.appUserName ?? '';
    final email = (user?.appUserEmail?.isNotEmpty ?? false)
        ? user!.appUserEmail!
        : (user?.personEmail ?? fallbackEmail ?? '');
    final phone = (user?.personPhone?.isNotEmpty ?? false)
        ? user!.personPhone!
        : (fallbackPhone ?? '');

    if (name.isEmpty && email.isEmpty && phone.isEmpty) return null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Avatar(
                imageUrl: user?.appUserImageUrl,
                initials: user?.shortName ?? _initialsOf(name),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (name.isNotEmpty)
                      Text(
                        name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    if (username.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        '@$username',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (email.isNotEmpty || phone.isNotEmpty) ...[
            const SizedBox(height: 10),
            if (email.isNotEmpty)
              _InfoRow(
                label: AppLocalizations.of(context)!.emailText,
                value: email,
                copyable: true,
              ),
            if (phone.isNotEmpty)
              _InfoRow(
                label: AppLocalizations.of(context)!.phoneText,
                value: phone,
                copyable: true,
              ),
          ],
          const Divider(height: 20),
        ],
      ),
    );
  }

  static String _initialsOf(String name) {
    if (name.isEmpty) return '?';
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return parts.first[0].toUpperCase();
  }
}

class _Avatar extends StatelessWidget {
  final String? imageUrl;
  final String initials;

  const _Avatar({required this.imageUrl, required this.initials});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;

    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: cs.primaryContainer,
      ),
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? Image.network(
              imageUrl!,
              width: 40,
              height: 40,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _fallback(cs),
            )
          : _fallback(cs),
    );
  }

  Widget _fallback(ColorScheme cs) {
    return Text(
      initials,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w800,
        color: cs.onPrimaryContainer,
      ),
    );
  }
}

// ============================================================================
// SHIPPING BLOCK
// ============================================================================

class _ShippingBlock extends StatelessWidget {
  final Delivery delivery;

  const _ShippingBlock({required this.delivery});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rows = <Widget>[];

    void add(String label, dynamic value, {bool copyable = false}) {
      if (value == null) return;
      final text = value.toString().trim();
      if (text.isEmpty || text == 'null') return;
      rows.add(_InfoRow(label: label, value: text, copyable: copyable));
    }

    add(
      l10n.deliveryDetailFieldMethod,
      DeliveryShippingConfig.labelFor(delivery.deliveryShippingMethod, l10n),
    );
    if (delivery.deliveryPackageCount != null) {
      add(
        l10n.deliveryDetailFieldPackages,
        l10n.deliveryDetailPackageCount(delivery.deliveryPackageCount!),
      );
    }
    if (delivery.deliveryTotalWeight != null) {
      add(
        l10n.deliveryDetailFieldTotalWeight,
        l10n.deliveryDetailWeightKg(
          delivery.deliveryTotalWeight!.toStringAsFixed(2),
        ),
      );
    }
    if (delivery.deliveryCargoDimensions != null) {
      add(
        l10n.deliveryDetailFieldDimensions,
        delivery.deliveryCargoDimensions!,
      );
    }
    if (delivery.deliveryGoodsDescription != null) {
      add(
        l10n.deliveryDetailFieldGoods,
        delivery.deliveryGoodsDescription!,
      );
    }
    if (delivery.hsCode != null) {
      add(l10n.deliveryDetailFieldHsCode, delivery.hsCode!);
    }
    if (delivery.specialInstructions != null) {
      add(
        l10n.deliveryDetailFieldInstructions,
        delivery.specialInstructions!,
      );
    }
    add(
      l10n.deliveryDetailFieldFee,
      l10n.price((delivery.deliveryFee ?? Decimal.zero).toStringAsFixed(2)),
    );

    if (rows.isEmpty) {
      return _EmptyHint(text: l10n.deliveryDetailEmptyShipping);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }
}

// ============================================================================
// METADATA BLOCK
// ============================================================================

class _MetadataBlock extends StatelessWidget {
  final Delivery delivery;

  const _MetadataBlock({required this.delivery});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final rows = <Widget>[];

    void add(String label, dynamic value) {
      if (value == null) return;
      final text = value.toString().trim();
      if (text.isEmpty || text == 'null') return;
      rows.add(_InfoRow(label: label, value: text));
    }

    if (delivery.createdAt != null) {
      add(l10n.deliveryDetailFieldCreated, _fmt(delivery.createdAt!));
    }
    if (delivery.updatedAt != null) {
      add(l10n.deliveryDetailFieldUpdated, _fmt(delivery.updatedAt!));
    }

    if (rows.isEmpty) {
      return _EmptyHint(text: l10n.deliveryDetailEmptyMetadata);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows);
  }

  static String _fmt(DateTime dt) => '${dt.day}/${dt.month}/${dt.year} '
      '${dt.hour.toString().padLeft(2, '0')}:'
      '${dt.minute.toString().padLeft(2, '0')}';
}

class _EmptyHint extends StatelessWidget {
  final String text;

  const _EmptyHint({required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        text,
        style: TextStyle(
          fontStyle: FontStyle.italic,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 13,
        ),
      ),
    );
  }
}

// ============================================================================
// STATUS CONFIG — localized
// ============================================================================

class DeliveryStatusConfig {
  final IconData icon;
  final Color color;
  final String label;

  const DeliveryStatusConfig({
    required this.icon,
    required this.color,
    required this.label,
  });

  factory DeliveryStatusConfig.fromStatus(
    String status,
    AppLocalizations l10n,
  ) {
    switch (status.toUpperCase()) {
      case 'PENDING':
        return DeliveryStatusConfig(
          icon: Icons.schedule_rounded,
          color: const Color(0xFFF59E0B),
          label: l10n.deliveryStatusPending,
        );
      case 'PROCESSING':
        return DeliveryStatusConfig(
          icon: Icons.hourglass_top_rounded,
          color: const Color(0xFF3B82F6),
          label: l10n.deliveryStatusProcessing,
        );
      case 'CONFIRMED':
        return DeliveryStatusConfig(
          icon: Icons.verified_outlined,
          color: const Color(0xFF0EA5E9),
          label: l10n.deliveryStatusConfirmed,
        );
      case 'SHIPPED':
        return DeliveryStatusConfig(
          icon: Icons.local_shipping_rounded,
          color: const Color(0xFF8B5CF6),
          label: l10n.deliveryStatusShipped,
        );
      case 'IN_TRANSIT':
        return DeliveryStatusConfig(
          icon: Icons.local_shipping_outlined,
          color: const Color(0xFF8B5CF6),
          label: l10n.deliveryStatusInTransit,
        );
      case 'OUT_FOR_DELIVERY':
        return DeliveryStatusConfig(
          icon: Icons.delivery_dining_outlined,
          color: const Color(0xFFF97316),
          label: l10n.deliveryStatusOutForDelivery,
        );
      case 'DELIVERED':
        return DeliveryStatusConfig(
          icon: Icons.check_circle_outline_rounded,
          color: const Color(0xFF10B981),
          label: l10n.deliveryStatusDelivered,
        );
      case 'FAILED':
        return DeliveryStatusConfig(
          icon: Icons.error_outline_rounded,
          color: const Color(0xFFEF4444),
          label: l10n.deliveryStatusFailed,
        );
      case 'CANCELLED':
        return DeliveryStatusConfig(
          icon: Icons.cancel_outlined,
          color: const Color(0xFF6B7280),
          label: l10n.deliveryStatusCancelled,
        );
      case 'RETURNED':
        return DeliveryStatusConfig(
          icon: Icons.assignment_return_outlined,
          color: const Color(0xFFF59E0B),
          label: l10n.deliveryStatusReturned,
        );
      case 'REFUNDED':
        return DeliveryStatusConfig(
          icon: Icons.replay_rounded,
          color: const Color(0xFF06B6D4),
          label: l10n.deliveryStatusRefunded,
        );
      default:
        return DeliveryStatusConfig(
          icon: Icons.help_outline_rounded,
          color: const Color(0xFF9CA3AF),
          label: l10n.deliveryStatusUnknown,
        );
    }
  }
}

// ============================================================================
// SHIPPING METHOD LABELS — localized
// ============================================================================

class DeliveryShippingConfig {
  static String labelFor(String? method, AppLocalizations l10n) {
    switch ((method ?? 'standard').toLowerCase()) {
      case 'standard':
        return l10n.shippingMethodStandard;
      case 'express':
        return l10n.shippingMethodExpress;
      case 'overnight':
        return l10n.shippingMethodOvernight;
      case 'freight':
        return l10n.shippingMethodFreight;
      case 'pickup':
        return l10n.shippingMethodPickup;
      case 'courier':
        return l10n.shippingMethodCourier;
      case 'same_day':
        return l10n.shippingMethodSameDay;
      case 'international':
        return l10n.shippingMethodInternational;
      default:
        return l10n.shippingMethodStandard;
    }
  }
}
