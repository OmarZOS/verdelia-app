import 'package:app_constants/app_routes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:provider_store/components/delivery/DeliveryListView.dart';
import 'package:provider_store/components/delivery/DeliveryTransitionSheet.dart';
import 'package:event/delivery_change_notifier.dart';
import 'package:scanner/screens/qr_scanner.dart';
import 'package:ui/components/qr/qr_display.dart';
import 'package:ui/components/store/StoreDashboardHeader.dart';
import 'package:verdelia_core/business/Delivery.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';

// ============================================================================
// CARRIER DELIVERIES SCREEN
// ============================================================================
//
// Read-only carrier view. The carrier sees their assigned packages,
// can show the acceptance QR for one (recipient scans it), and can
// scan a package to carry it (the merchant's QR, this time).
//
// No phase tabs — one flat list scoped to the carrier. Delivery status
// still shows on each row via the leading icon's accent color and a
// small status chip. It's informational, not a filter.

class CarrierDeliveriesScreen extends StatefulWidget {
  final DeliveryChangeNotifier? notifier;
  final int carrierId;

  const CarrierDeliveriesScreen({
    super.key,
    this.notifier,
    this.carrierId = 0,
  });

  @override
  State<CarrierDeliveriesScreen> createState() =>
      _CarrierDeliveriesScreenState();
}

class _CarrierDeliveriesScreenState extends State<CarrierDeliveriesScreen> {
  bool _isRefreshing = false;
  bool _initialized = false;

  late DeliveryChangeNotifier _notifier;

  @override
  void initState() {
    super.initState();
    _notifier = widget.notifier ?? context.read<DeliveryChangeNotifier>();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (widget.notifier == null) {
      _notifier = context.read<DeliveryChangeNotifier>();
    }
    if (!_initialized) {
      _initialized = true;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _loadCarrierDeliveries());
    }
  }

  @override
  void didUpdateWidget(covariant CarrierDeliveriesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.carrierId != widget.carrierId) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _loadCarrierDeliveries());
    }
  }

  void _loadCarrierDeliveries() {
    final carrierId = _effectiveCarrierId;
    if (carrierId <= 0) return; // nothing to scope to — don't fetch
    _notifier.fetchDeliveries(carrierId: carrierId, reset: true);
  }

  int get _effectiveCarrierId =>
      widget.carrierId > 0 ? widget.carrierId : _notifier.currentCarrierId;

  // ==================== BUILD ====================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: cs.surface,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'carrier_scan_delivery_fab',
        onPressed: _openScanner,
        icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
        label: Text(
          l10n.carrierScanPickup,
          style: const TextStyle(fontWeight: FontWeight.w700),
          maxLines: 1,
          softWrap: false,
        ),
        tooltip: l10n.carrierScanPickup,
      ),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(theme, cs, l10n),
            const SizedBox(height: 4),
            Expanded(child: _buildContent(l10n)),
          ],
        ),
      ),
    );
  }

  void _handleBack() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      // Deep-link / cold-start on this route: nothing to pop. Fall back
      // to home so the button doesn't dead-end.
      Navigator.of(context).pushNamedAndRemoveUntil(
        AppRoutes.home,
        (route) => false,
      );
    }
  }

  // ==================== HEADER ====================

  Widget _buildHeader(
    ThemeData theme,
    ColorScheme cs,
    AppLocalizations l10n,
  ) {
    final busy = _isRefreshing || _notifier.isLoading;
    final total = _countCarrierDeliveries();

    return Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4),
          child: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _handleBack,
            tooltip: l10n.back,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
            splashRadius: 22,
          ),
        ),
        Expanded(
          child: DashboardHeader(
            leadingIcon: Icons.local_shipping_rounded,
            title: l10n.carrierDeliveriesTitle,
            subtitle: l10n.carrierDeliveriesSubtitle('$total'),
            actions: [
              IconButton(
                icon: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
                onPressed: busy ? null : _refreshData,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                tooltip: l10n.deliveriesRefresh,
                splashRadius: 22,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==================== CONTENT ====================

  Widget _buildContent(AppLocalizations l10n) {
    return DeliveryListView(
      notifier: _notifier,
      statuses: const [], // no status filter — show the whole carrier list
      emptyTitle: l10n.carrierEmptyTitle,
      emptyMessage: l10n.carrierEmptyMessage,
      rowBuilder: (context, delivery) => _CarrierDeliveryRow(
        delivery: delivery,
        l10n: l10n,
      ),
      filter: (d) {
        final carrierId = _effectiveCarrierId;
        if (carrierId <= 0) return true;
        return d.carryingUserId == carrierId;
      },
    );
  }

  int _countCarrierDeliveries() {
    final carrierId = _effectiveCarrierId;
    if (carrierId <= 0) return _notifier.deliveries.length;
    return _notifier.deliveries
        .where((d) => d.carryingUserId == carrierId)
        .length;
  }

  // ==================== ACTIONS ====================

  Future<void> _refreshData() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);

    try {
      final carrierId = _effectiveCarrierId;
      if (carrierId > 0) {
        await _notifier.fetchDeliveries(carrierId: carrierId, reset: true);
      } else {
        await _notifier.refreshDeliveries();
      }
    } catch (e) {
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.deliveriesRefreshFailed(e.toString())),
            backgroundColor: Theme.of(context).colorScheme.errorContainer,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isRefreshing = false);
    }
  }

  // ==================== SCAN ====================

  Future<void> _openScanner() async {
    HapticFeedback.selectionClick();
    await Navigator.of(context).pushNamed(AppRoutes.QRScanPage);
    if (!mounted) return;

    // The QRScanPage route wires `onQRcodeScanned` to a no-op, so the
    // scanned payload is delivered back through the notifier instead
    // (or through whatever channel your app uses). See the note below —
    // this hook is where you'd call `_handleScannedPayload(payload)`
    // once a payload comes in.
  }

  /// Called when the scanner returns a payload. Parses the `verdelia://`
  /// URI, finds the matching delivery in the loaded list, and shows the
  /// carry-confirmation dialog.
  Future<void> _handleScannedPayload(String rawPayload) async {
    final l10n = AppLocalizations.of(context)!;
    final deliveryId = _notifier.parseCarrierAcceptancePayload(rawPayload);

    if (deliveryId == null) {
      _toast(l10n.carrierScanInvalidPayload);
      return;
    }

    final delivery = _notifier.deliveries
        .where(
          (d) => d.idDelivery == deliveryId,
        )
        .firstOrNull;
    if (delivery == null) {
      _toast(l10n.carrierScanUnknownDelivery(deliveryId.toString()));
      return;
    }

    await _confirmCarry(delivery);
  }

  Future<void> _confirmCarry(Delivery delivery) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _CarryConfirmDialog(
        delivery: delivery,
        l10n: l10n,
      ),
    );
    if (confirmed != true || !mounted) return;

    final ok = await _notifier.acceptDelivery(delivery.idDelivery);
    if (!mounted) return;
    _toast(ok ? l10n.carrierCarrySuccess : l10n.carrierCarryFailed);
  }

  void _toast(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }
}

// ============================================================================
// CARRIER DELIVERY ROW
// ============================================================================

class _CarrierDeliveryRow extends StatelessWidget {
  final Delivery delivery;
  final AppLocalizations l10n;

  const _CarrierDeliveryRow({
    required this.delivery,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final accent = _statusColor(delivery.deliveryStatus, cs);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: cs.surfaceContainerHighest.withOpacity(0.35),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _showPickupQr(context),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.inventory_2_outlined,
                  size: 20,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _destinationLine(delivery, l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          l10n.carrierPackageRef(
                              delivery.idDelivery.toString()),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _StatusChip(
                          label: _statusLabel(delivery.deliveryStatus, l10n),
                          color: accent,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () => _showPickupQr(context),
                icon: const Icon(Icons.qr_code_2_rounded),
                tooltip: l10n.carrierShowPickupQr,
                style: IconButton.styleFrom(
                  backgroundColor: cs.primary.withOpacity(0.12),
                  foregroundColor: cs.primary,
                  padding: const EdgeInsets.all(10),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showPickupQr(BuildContext context) {
    final payload =
        context.read<DeliveryChangeNotifier>().buildCarrierAcceptancePayload(
              delivery,
            );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CarrierPickupQrModal(
        delivery: delivery,
        payload: payload,
        l10n: l10n,
      ),
    );
  }

  String _destinationLine(Delivery d, AppLocalizations l10n) {
    final addr = d.deliveryAddress;
    if (addr != null) {
      final parts = [
        addr.addressStreet,
        addr.addressCity,
      ].where((p) => (p ?? '').isNotEmpty).toList();
      if (parts.isNotEmpty) return parts.join(' · ');
      if (addr.fullAddress.isNotEmpty) return addr.fullAddress;
    }
    return l10n.deliveryCardNoDestination;
  }

  String _statusLabel(DeliveryStatus s, AppLocalizations l10n) {
    switch (s) {
      case DeliveryStatus.pending:
        return l10n.deliveriesStatusPending;
      case DeliveryStatus.processing:
        return l10n.deliveriesStatusProcessing;
      case DeliveryStatus.confirmed:
        return l10n.deliveriesStatusConfirmed;
      case DeliveryStatus.shipped:
        return l10n.deliveriesStatusShipped;
      case DeliveryStatus.inTransit:
        return l10n.deliveriesStatusInTransit;
      case DeliveryStatus.outForDelivery:
        return l10n.deliveriesStatusOutForDelivery;
      case DeliveryStatus.delivered:
        return l10n.deliveriesStatusDelivered;
      case DeliveryStatus.failed:
        return l10n.deliveriesStatusFailed;
      case DeliveryStatus.cancelled:
        return l10n.deliveriesStatusCancelled;
      case DeliveryStatus.returned:
        return l10n.deliveriesStatusReturned;
      case DeliveryStatus.refunded:
        return l10n.deliveriesStatusRefunded;
    }
  }

  Color _statusColor(DeliveryStatus status, ColorScheme cs) {
    switch (status) {
      case DeliveryStatus.confirmed:
        return const Color(0xFF0EA5E9);
      case DeliveryStatus.shipped:
      case DeliveryStatus.inTransit:
        return const Color(0xFF8B5CF6);
      case DeliveryStatus.outForDelivery:
        return const Color(0xFFF97316);
      case DeliveryStatus.delivered:
        return const Color(0xFF10B981);
      case DeliveryStatus.failed:
        return const Color(0xFFEF4444);
      case DeliveryStatus.returned:
        return const Color(0xFFF59E0B);
      default:
        return cs.primary;
    }
  }
}

class _StatusChip extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusChip({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

// ============================================================================
// CARRY CONFIRMATION DIALOG
// ============================================================================

class _CarryConfirmDialog extends StatelessWidget {
  final Delivery delivery;
  final AppLocalizations l10n;

  const _CarryConfirmDialog({
    required this.delivery,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      title: Row(
        children: [
          Icon(Icons.local_shipping_rounded, color: cs.primary, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              l10n.carrierCarryConfirmTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.carrierCarryConfirmBody,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          _PackageSummary(delivery: delivery, l10n: l10n),
          const SizedBox(height: 12),
          _DetailRow(
            icon: Icons.place_outlined,
            label: l10n.deliveryDetailSectionDestination,
            value: _destinationLine(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.cancel),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(true),
          icon: const Icon(Icons.check_rounded, size: 18),
          label: Text(l10n.carrierCarryConfirmAction),
        ),
      ],
    );
  }

  String _destinationLine() {
    final addr = delivery.deliveryAddress;
    if (addr != null) {
      final parts = [
        addr.addressStreet,
        addr.addressCity,
      ].where((p) => (p ?? '').isNotEmpty).toList();
      if (parts.isNotEmpty) return parts.join(' · ');
      if (addr.fullAddress.isNotEmpty) return addr.fullAddress;
    }
    return l10n.deliveryCardNoDestination;
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: cs.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: cs.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============================================================================
// CARRIER PICKUP QR MODAL
// ============================================================================

class _CarrierPickupQrModal extends StatelessWidget {
  final Delivery delivery;
  final String payload;
  final AppLocalizations l10n;

  const _CarrierPickupQrModal({
    required this.delivery,
    required this.payload,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final payload =
        context.read<DeliveryChangeNotifier>().buildCarrierAcceptancePayload(
              delivery,
            );

    return SafeArea(
      top: false,
      child: Container(
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: cs.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.deliveryTransitionCarrierHeading,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.deliveryTransitionCarrierBody,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: QrDisplay(
                data: payload,
                size: 220,
                paddingRatio: 0,
                moduleColor: Colors.black,
                backgroundColor: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            _PackageSummary(delivery: delivery, l10n: l10n),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _copyPayload(context, payload),
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    label: Text(l10n.deliveryTransitionCarrierCopy),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(l10n.done),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _copyPayload(BuildContext context, String payload) async {
    await Clipboard.setData(ClipboardData(text: payload));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(l10n.deliveryTransitionCarrierCopied),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }
}

class _PackageSummary extends StatelessWidget {
  final Delivery delivery;
  final AppLocalizations l10n;

  const _PackageSummary({required this.delivery, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final chips = <Widget>[
      _chip(
        cs,
        theme,
        Icons.tag_rounded,
        l10n.deliveryTransitionCarrierPackageId(delivery.idDelivery),
      ),
      if ((delivery.deliveryPackageCount ?? 0) > 0)
        _chip(
          cs,
          theme,
          Icons.inventory_2_outlined,
          l10n.deliveryDetailPackageCount(delivery.deliveryPackageCount!),
        ),
      if (delivery.deliveryTotalWeight != null)
        _chip(
          cs,
          theme,
          Icons.scale_outlined,
          l10n.deliveryDetailWeightKg(
            delivery.deliveryTotalWeight!.toStringAsFixed(2),
          ),
        ),
    ];

    return Wrap(spacing: 8, runSpacing: 8, children: chips);
  }

  Widget _chip(ColorScheme cs, ThemeData theme, IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.35),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: cs.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
