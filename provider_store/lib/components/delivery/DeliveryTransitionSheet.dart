// lib/provider_store/components/delivery/DeliveryTransitionSheet.dart
import 'package:decimal/decimal.dart';
import 'package:event/delivery_change_notifier.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider_store/components/delivery/DeliveryDetailsSheet.dart';
import 'package:share_plus/share_plus.dart';
import 'package:ui/components/qr/qr_display.dart';
import 'package:verdelia_core/business/Delivery.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';
import 'package:provider/provider.dart';

enum DeliveryDetailsFocus {
  recipient,
  destination,
  packages,
  products,
  shipping,
  additional,
}
// ============================================================================
// CARRIER ACCEPTANCE PAYLOAD
// ============================================================================

/// Build the payload embedded in the carrier-acceptance QR.
///
/// Encoded as a `verdelia://` URI so the scanner can pull fields by
/// name without brittle substring math. The `v` param versions the
/// shape — the accept flow on the receiving side can branch on it
/// if the format ever changes.

// ============================================================================
// DELIVERY ACTION
// ============================================================================

/// Describes one named delivery action the UI can request.
///
/// The `verb` label is localized through [AppLocalizations], so the
/// enum is deliberately locale-agnostic — it only carries structure
/// (which statuses it applies to, what target state it produces, what
/// icon to draw). The label lookup takes a localizations instance.
enum DeliveryAction {
  accept,
  confirm,
  ship,
  inTransit,
  outForDelivery,
  deliver,
  fail,
  cancel,
  returnDelivery,
  refund;

  bool isApplicableTo(Delivery delivery) {
    final status = delivery.deliveryStatus;
    switch (this) {
      case DeliveryAction.accept:
        return status == DeliveryStatus.pending;
      case DeliveryAction.confirm:
        return status == DeliveryStatus.processing;
      case DeliveryAction.ship:
        return status == DeliveryStatus.confirmed;
      case DeliveryAction.inTransit:
        return status == DeliveryStatus.shipped;
      case DeliveryAction.outForDelivery:
        return status == DeliveryStatus.inTransit;
      case DeliveryAction.deliver:
        return status == DeliveryStatus.outForDelivery;
      case DeliveryAction.fail:
        return status == DeliveryStatus.processing ||
            status == DeliveryStatus.inTransit ||
            status == DeliveryStatus.outForDelivery;
      case DeliveryAction.cancel:
        return status == DeliveryStatus.pending ||
            status == DeliveryStatus.processing ||
            status == DeliveryStatus.confirmed;
      case DeliveryAction.returnDelivery:
        return status == DeliveryStatus.delivered ||
            status == DeliveryStatus.failed;
      case DeliveryAction.refund:
        return status == DeliveryStatus.delivered;
    }
  }

  String? get targetStatus {
    switch (this) {
      case DeliveryAction.accept:
        return 'processing';
      case DeliveryAction.confirm:
        return 'confirmed';
      case DeliveryAction.ship:
        return 'shipped';
      case DeliveryAction.inTransit:
        return 'in_transit';
      case DeliveryAction.outForDelivery:
        return 'out_for_delivery';
      case DeliveryAction.deliver:
        return 'delivered';
      case DeliveryAction.fail:
        return 'failed';
      case DeliveryAction.cancel:
        return 'cancelled';
      case DeliveryAction.returnDelivery:
        return 'returned';
      case DeliveryAction.refund:
        return 'refunded';
    }
  }

  /// Localized verb for the action.
  String verb(AppLocalizations l10n) {
    switch (this) {
      case DeliveryAction.accept:
        return l10n.deliveryActionAccept;
      case DeliveryAction.confirm:
        return l10n.deliveryActionConfirm;
      case DeliveryAction.ship:
        return l10n.deliveryActionShip;
      case DeliveryAction.inTransit:
        return l10n.deliveryActionInTransit;
      case DeliveryAction.outForDelivery:
        return l10n.deliveryActionOutForDelivery;
      case DeliveryAction.deliver:
        return l10n.deliveryActionDeliver;
      case DeliveryAction.fail:
        return l10n.deliveryActionFail;
      case DeliveryAction.cancel:
        return l10n.deliveryActionCancel;
      case DeliveryAction.returnDelivery:
        return l10n.deliveryActionReturn;
      case DeliveryAction.refund:
        return l10n.deliveryActionRefund;
    }
  }

  IconData get icon {
    switch (this) {
      case DeliveryAction.accept:
        return Icons.check_circle_outline_rounded;
      case DeliveryAction.confirm:
        return Icons.verified_outlined;
      case DeliveryAction.ship:
        return Icons.local_shipping_outlined;
      case DeliveryAction.inTransit:
        return Icons.route_rounded;
      case DeliveryAction.outForDelivery:
        return Icons.delivery_dining_outlined;
      case DeliveryAction.deliver:
        return Icons.task_alt_rounded;
      case DeliveryAction.fail:
        return Icons.report_gmailerrorred_rounded;
      case DeliveryAction.cancel:
        return Icons.cancel_outlined;
      case DeliveryAction.returnDelivery:
        return Icons.assignment_return_outlined;
      case DeliveryAction.refund:
        return Icons.replay_rounded;
    }
  }

  bool get isDestructive {
    switch (this) {
      case DeliveryAction.fail:
      case DeliveryAction.cancel:
        return true;
      default:
        return false;
    }
  }
}

// ============================================================================
// TRANSITION REQUIREMENT
// ============================================================================

/// One required precondition for a transition. When unsatisfied, the
/// transition sheet renders a "Fix" button that opens the edit sheet
/// with the relevant section focused.
class DeliveryTransitionRequirement {
  final String label;
  final String? description;
  final bool Function(Delivery) satisfied;
  final DeliveryDetailsFocus? fixTarget;

  const DeliveryTransitionRequirement({
    required this.label,
    required this.satisfied,
    this.description,
    this.fixTarget,
  });

  bool get fixable => fixTarget != null;
}

// ============================================================================
// TRANSITION SHEET
// ============================================================================

/// The transition sheet. Reads the delivery live from the notifier so
/// the requirements checklist updates the moment a fix is applied.
///
/// For `ship`, when no carrier is assigned yet, the sheet renders a
/// QR + share card that lets someone else scan and accept the role.
class DeliveryTransitionSheet extends StatefulWidget {
  final DeliveryChangeNotifier notifier;
  final Delivery delivery;
  final DeliveryAction? action;

  const DeliveryTransitionSheet({
    super.key,
    required this.notifier,
    required this.delivery,
    this.action,
  });

  @override
  State<DeliveryTransitionSheet> createState() =>
      _DeliveryTransitionSheetState();
}

class _DeliveryTransitionSheetState extends State<DeliveryTransitionSheet> {
  late DeliveryAction _action;
  bool _isCommitting = false;

  @override
  void initState() {
    super.initState();
    _action = widget.action ?? _nextLegalAction(widget.delivery);
  }

  static DeliveryAction _nextLegalAction(Delivery delivery) {
    for (final action in DeliveryAction.values) {
      if (action.isApplicableTo(delivery) && !action.isDestructive) {
        return action;
      }
    }
    return DeliveryAction.accept;
  }

  Delivery get _live =>
      widget.notifier.getDeliveryByIdSync(widget.delivery.idDelivery) ??
      widget.delivery;

  /// True when the current action needs a carrier to be assigned via
  /// the QR flow before it can proceed.
  bool get _requiresCarrierQr =>
      _action == DeliveryAction.ship && (_live.carryingUserId ?? 0) == 0;

  /// Requirements for the current action, with localized labels and
  /// descriptions.
  List<DeliveryTransitionRequirement> _requirements(AppLocalizations l10n) {
    switch (_action) {
      case DeliveryAction.accept:
        return [
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqRecipient,
            description: l10n.deliveryTransitionReqRecipientDesc,
            satisfied: (d) =>
                ((d.recipientPersonId ?? 0) > 0) ||
                ((d.recipientProviderId ?? 0) > 0) ||
                ((d.addressId ?? 0) > 0) ||
                ((d.currentAddressId ?? 0) > 0),
            fixTarget: DeliveryDetailsFocus.recipient,
          ),
        ];

      case DeliveryAction.confirm:
        return [
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqRecipient,
            satisfied: (d) =>
                ((d.recipientPersonId ?? 0) > 0) ||
                ((d.recipientProviderId ?? 0) > 0) ||
                ((d.deliveryAddress?.idAddress ?? 0) > 0),
            fixTarget: DeliveryDetailsFocus.recipient,
          ),
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqPackages,
            description: l10n.deliveryTransitionReqPackagesDesc,
            satisfied: (d) => (d.deliveryPackageCount ?? 0) > 0,
            fixTarget: DeliveryDetailsFocus.packages,
          ),
          // The policy's `processing → confirmed` predicate also requires
          // a positive weight and a shipping method. Without these, the
          // sheet would let the button through and the server would 409.
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqPackages, // reuse the
            // packages label — the "At least one package" wording covers
            // the package/weight bundle the policy checks. If you'd rather
            // a dedicated label, add `deliveryTransitionReqWeight` +
            // `deliveryTransitionReqShippingMethod` to the ARB.
            description: l10n.deliveryTransitionReqPackagesDesc,
            satisfied: (d) =>
                (d.deliveryPackageCount ?? 0) > 0 &&
                (d.deliveryTotalWeight != null &&
                    d.deliveryTotalWeight! > Decimal.zero) &&
                (d.deliveryShippingMethod ?? '').trim().isNotEmpty,
            fixTarget: DeliveryDetailsFocus.packages,
          ),
        ];

      case DeliveryAction.ship:
        return [
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqProvider,
            satisfied: (d) => (d.deliveryProviderId ?? 0) > 0,
          ),
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqCarrier,
            description: l10n.deliveryTransitionReqCarrierDesc,
            satisfied: (d) => (d.carryingUserId ?? 0) > 0,
            // No fixTarget: the fix is the QR card rendered above,
            // not the edit sheet.
          ),
        ];

      case DeliveryAction.inTransit:
        return [
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqTracking,
            description: l10n.deliveryTransitionReqTrackingDesc,
            // Policy: `in_transit_event_recorded` — fallback is
            // `current_address_id != address_id`. The tracking repo isn't
            // wired server-side yet, so the client mirrors the fallback.
            satisfied: (d) =>
                (d.currentAddressId ?? 0) > 0 &&
                (d.currentAddressId ?? 0) != (d.addressId ?? 0),
            // No fixTarget — the way to satisfy this is a tracking ping
            // on the delivery detail sheet, not the edit form. If you
            // want a Fix action here, add `DeliveryDetailsFocus.tracking`
            // and a way for `_openFix` to route to the ping UI.
          ),
        ];

      case DeliveryAction.outForDelivery:
        return [
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqDestination,
            satisfied: (d) => (d.deliveryAddress?.idAddress ?? 0) > 0,
            fixTarget: DeliveryDetailsFocus.destination,
          ),
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqTracking,
            description: l10n.deliveryTransitionReqTrackingDesc,
            // Policy: `out_for_delivery_event_recorded` — same fallback
            // as `inTransit`. Both gates run on the same row state.
            satisfied: (d) =>
                (d.currentAddressId ?? 0) > 0 &&
                (d.currentAddressId ?? 0) != (d.addressId ?? 0),
          ),
        ];

      case DeliveryAction.deliver:
        return [
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqProof,
            description: l10n.deliveryTransitionReqProofDesc,
            // Policy: `proof_of_delivery_exists` — fallback is
            // `has_carrier && has_destination && current_address_id ==
            // address_id`. The flip from `!=` (in-transit) to `==`
            // (delivered) is the "back at destination" signal.
            satisfied: (d) =>
                (d.carryingUserId ?? 0) > 0 &&
                (d.addressId ?? 0) > 0 &&
                (d.currentAddressId ?? 0) == (d.addressId ?? 0),
          ),
        ];

      case DeliveryAction.returnDelivery:
        return [
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqTracking,
            description: l10n.deliveryTransitionReqTrackingDesc,
            // Policy: `return_received` — fallback is
            // `has_carrier && has_tracking_started && current != dest`.
            // Same shape as `inTransit`: the goods have to move off the
            // delivery address before a return can be "received".
            satisfied: (d) =>
                (d.carryingUserId ?? 0) > 0 &&
                (d.currentAddressId ?? 0) > 0 &&
                (d.currentAddressId ?? 0) != (d.addressId ?? 0),
          ),
        ];

      case DeliveryAction.fail:
        return [
          DeliveryTransitionRequirement(
            label: l10n.deliveryTransitionReqCarrier,
            description: l10n.deliveryTransitionReqCarrierDesc,
            // Policy: `incident_is_open` — fallback is
            // `has_carrier && has_tracking_started`. A failure has to be
            // accountable to a carrier who has actually picked up the
            // delivery.
            satisfied: (d) =>
                (d.carryingUserId ?? 0) > 0 && (d.currentAddressId ?? 0) > 0,
          ),
        ];

      case DeliveryAction.cancel:
      case DeliveryAction.refund:
        return const [];
    }
  }

  Future<void> _openFix(DeliveryDetailsFocus focus) async {
    final notifier = widget.notifier;
    final live = _live;

    final providerId = live.deliveryProviderId ?? notifier.currentProviderId;

    final initialProductIds = <int>{};
    // for (final item in live.orderItems) {
    //   final id = item.orderedProductId ?? 0;
    //   if (id <= 0) continue;
    //   final embedded = item.orderedProduct;
    //   if (embedded != null &&
    //       embedded.idProduct != null &&
    //       embedded.idProduct! > 0) {
    //     if (providerId <= 0 || embedded.productProviderId == providerId) {
    //       initialProductIds.add(embedded.idProduct!);
    //     }
    //   } else {
    //     initialProductIds.add(id);
    //   }
    // }

    if (!mounted) return;

    await DeliveryDetailsSheet.open(
      context,
      notifier: notifier,
      delivery: live,
      providerId: providerId,
      initialProductIds: initialProductIds.toList(),
      focusOn: focus,
    );
  }

  Future<void> _commit(AppLocalizations l10n) async {
    setState(() => _isCommitting = true);
    try {
      final ok = await _run();
      if (!mounted) return;
      Navigator.of(context).pop(ok);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(
          ok
              ? l10n.deliveryTransitionSuccess(_action.verb(l10n))
              : l10n.deliveryTransitionFailure(_action.verb(l10n)),
        ),
        backgroundColor: ok ? Colors.green : Colors.red,
      ));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(l10n.deliveryDetailsSaveError(e.toString())),
        backgroundColor: Colors.red,
      ));
    } finally {
      if (mounted) setState(() => _isCommitting = false);
    }
  }

  Future<bool> _run() async {
    final id = widget.delivery.idDelivery;
    switch (_action) {
      case DeliveryAction.accept:
        return widget.notifier.acceptDelivery(id);
      case DeliveryAction.confirm:
        return widget.notifier.confirmDelivery(id);
      case DeliveryAction.ship:
        return widget.notifier.shipDelivery(
          id,
          body: {'delivery_confirmed': true},
        );
      case DeliveryAction.inTransit:
        return widget.notifier.markInTransit(
          id,
          body: {'in_transit_acknowledged': true},
        );
      case DeliveryAction.outForDelivery:
        return widget.notifier.markOutForDelivery(id);
      case DeliveryAction.deliver:
        return widget.notifier.deliverDelivery(id, proofCaptured: true);
      case DeliveryAction.fail:
        return widget.notifier.failDelivery(id, failureReported: true);
      case DeliveryAction.cancel:
        return widget.notifier.cancelDelivery(id);
      case DeliveryAction.returnDelivery:
        return widget.notifier.returnDelivery(id, returnConfirmed: true);
      case DeliveryAction.refund:
        return widget.notifier.refundDelivery(id, refundCompleted: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    return Consumer<DeliveryChangeNotifier>(
      builder: (context, notifier, _) {
        final live = notifier.getDeliveryByIdSync(widget.delivery.idDelivery) ??
            widget.delivery;
        return _buildSheet(context, live, l10n);
      },
    );
  }

  Widget _buildSheet(
    BuildContext context,
    Delivery live,
    AppLocalizations l10n,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final requirements = _requirements(l10n);
    final allMet = requirements.every((r) => r.satisfied(live));
    final missing = requirements.where((r) => !r.satisfied(live)).toList();

    final accent = _action.isDestructive ? cs.error : cs.primary;

    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        24,
        12,
        24,
        24 + MediaQuery.of(context).padding.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(_action.icon, color: accent, size: 26),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _action.verb(l10n),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.deliveryTransitionDeliveryId(live.idDelivery),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _StateTransitionPreview(
              from: live.deliveryStatus,
              to: _action.targetStatus!,
              accent: accent,
              l10n: l10n,
            ),
            const SizedBox(height: 20),
            if (_requiresCarrierQr) ...[
              _CarrierAcceptanceCard(
                delivery: live,
                notifier: widget.notifier,
                l10n: l10n,
              ),
              const SizedBox(height: 20),
            ],
            if (requirements.isNotEmpty) ...[
              Text(
                allMet
                    ? l10n.deliveryTransitionReady
                    : l10n.deliveryTransitionMissing,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: allMet ? cs.primary : cs.error,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                ),
              ),
              const SizedBox(height: 10),
              for (final req in requirements) ...[
                _RequirementRow(
                  requirement: req,
                  satisfied: req.satisfied(live),
                  onFix: req.fixable ? () => _openFix(req.fixTarget!) : null,
                  l10n: l10n,
                ),
                const SizedBox(height: 8),
              ],
              const SizedBox(height: 12),
            ],
            if (missing.isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.errorContainer.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: cs.error.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded, color: cs.error, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        l10n.deliveryTransitionMissingHint(missing.length),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
            ],
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed:
                    (_isCommitting || !allMet) ? null : () => _commit(l10n),
                icon: _isCommitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(_action.icon, size: 20),
                label: Text(
                  _isCommitting
                      ? l10n.deliveryTransitionWorking
                      : l10n.deliveryTransitionCommit(_action.verb(l10n)),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  foregroundColor: cs.onPrimary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// CARRIER ACCEPTANCE CARD
// ============================================================================

class _CarrierAcceptanceCard extends StatelessWidget {
  final Delivery delivery;
  final DeliveryChangeNotifier notifier;
  final AppLocalizations l10n;

  const _CarrierAcceptanceCard({
    required this.delivery,
    required this.notifier,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final payload = carrierAcceptancePayload(delivery);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withOpacity(0.25),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cs.primary.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.qr_code_2_rounded, size: 20, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.deliveryTransitionCarrierHeading,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.refresh_rounded, size: 20),
                tooltip: l10n.deliveryDetailRefreshTooltip,
                onPressed: () =>
                    notifier.reconcileDelivery(delivery.idDelivery),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            l10n.deliveryTransitionCarrierBody,
            style: theme.textTheme.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: cs.outlineVariant.withOpacity(0.4),
                ),
              ),
              child: QrDisplay(
                data: payload,
                size: 180,
                paddingRatio: 0,
                moduleColor: Colors.black,
                backgroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 16),
          _PackageSummary(delivery: delivery, l10n: l10n),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _sharePayload(context, payload),
                  icon: const Icon(Icons.share_outlined, size: 18),
                  label: Text(l10n.deliveryTransitionCarrierShare),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _copyPayload(context, payload),
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(l10n.deliveryTransitionCarrierCopy),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _sharePayload(BuildContext context, String payload) async {
    final text = l10n.deliveryTransitionCarrierShareText(
      delivery.idDelivery,
      delivery.deliveryPackageCount ?? 0,
      payload,
    );

    await Share.share(
      text,
      subject: l10n.deliveryTransitionCarrierShareSubject(
        delivery.idDelivery,
      ),
    );
    if (!context.mounted) return;
    _toast(context, l10n.deliveryTransitionCarrierShared);
  }

  Future<void> _copyPayload(BuildContext context, String payload) async {
    await Clipboard.setData(ClipboardData(text: payload));
    if (!context.mounted) return;
    _toast(context, l10n.deliveryTransitionCarrierCopied);
  }

  void _toast(BuildContext context, String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.all(12),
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

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: chips,
    );
  }

  Widget _chip(
    ColorScheme cs,
    ThemeData theme,
    IconData icon,
    String label,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surface,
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

// ============================================================================
// SUB-WIDGETS
// ============================================================================

class _StateTransitionPreview extends StatelessWidget {
  final DeliveryStatus from;
  final String to;
  final Color accent;
  final AppLocalizations l10n;

  const _StateTransitionPreview({
    required this.from,
    required this.to,
    required this.accent,
    required this.l10n,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withOpacity(0.4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          _statePill(_deliveryStatusLabel(from, l10n), cs, dim: true),
          const SizedBox(width: 10),
          Icon(Icons.arrow_forward_rounded, size: 18, color: accent),
          const SizedBox(width: 10),
          _statePill(
            _targetStatusLabel(to, l10n),
            cs,
            accent: accent,
          ),
        ],
      ),
    );
  }

  Widget _statePill(
    String label,
    ColorScheme cs, {
    Color? accent,
    bool dim = false,
  }) {
    final bg = dim
        ? cs.surfaceContainerHighest
        : (accent ?? cs.primary).withOpacity(0.15);
    final fg = dim ? cs.onSurfaceVariant : (accent ?? cs.primary);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: fg,
          fontSize: 12,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  static String _deliveryStatusLabel(
    DeliveryStatus s,
    AppLocalizations l10n,
  ) {
    switch (s) {
      case DeliveryStatus.pending:
        return l10n.deliveryStatusPending;
      case DeliveryStatus.processing:
        return l10n.deliveryStatusProcessing;
      case DeliveryStatus.confirmed:
        return l10n.deliveryStatusConfirmed;
      case DeliveryStatus.shipped:
        return l10n.deliveryStatusShipped;
      case DeliveryStatus.inTransit:
        return l10n.deliveryStatusInTransit;
      case DeliveryStatus.outForDelivery:
        return l10n.deliveryStatusOutForDelivery;
      case DeliveryStatus.delivered:
        return l10n.deliveryStatusDelivered;
      case DeliveryStatus.failed:
        return l10n.deliveryStatusFailed;
      case DeliveryStatus.cancelled:
        return l10n.deliveryStatusCancelled;
      case DeliveryStatus.returned:
        return l10n.deliveryStatusReturned;
      case DeliveryStatus.refunded:
        return l10n.deliveryStatusRefunded;
    }
  }

  static String _targetStatusLabel(String wire, AppLocalizations l10n) {
    return _deliveryStatusLabel(DeliveryStatus.fromWire(wire), l10n);
  }
}

class _RequirementRow extends StatelessWidget {
  final DeliveryTransitionRequirement requirement;
  final bool satisfied;
  final VoidCallback? onFix;
  final AppLocalizations l10n;

  const _RequirementRow({
    required this.requirement,
    required this.satisfied,
    required this.l10n,
    this.onFix,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: satisfied
            ? cs.primaryContainer.withOpacity(0.25)
            : cs.errorContainer.withOpacity(0.3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: satisfied
              ? cs.primary.withOpacity(0.3)
              : cs.error.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(
            satisfied
                ? Icons.check_circle_rounded
                : Icons.radio_button_unchecked_rounded,
            size: 20,
            color: satisfied ? cs.primary : cs.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  requirement.label,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
                if (requirement.description != null && !satisfied) ...[
                  const SizedBox(height: 2),
                  Text(
                    requirement.description!,
                    style: TextStyle(
                      fontSize: 12,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!satisfied && onFix != null)
            TextButton(
              onPressed: onFix,
              child: Text(l10n.deliveryTransitionFix),
            ),
        ],
      ),
    );
  }
}
