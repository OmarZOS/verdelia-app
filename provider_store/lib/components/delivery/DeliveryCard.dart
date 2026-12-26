// lib/provider_store/components/delivery/DeliveryCard.dart

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:provider_store/components/orders/details/delivery_details_screen.dart';
import 'package:verdelia_core/business/Delivery.dart';
import 'package:event/delivery_change_notifier.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';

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
// ============================================================================
// DELIVERY CARD
// ============================================================================

class DeliveryCard extends StatelessWidget {
  final Delivery delivery;
  final DeliveryChangeNotifier notifier;
  final VoidCallback? onTap;

  const DeliveryCard({
    super.key,
    required this.delivery,
    required this.notifier,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final status = DeliveryStatusConfig.fromStatus(
      delivery.deliveryStatus.wireValue,
      l10n,
    );

    final addr = delivery.deliveryAddress;
    final hasAddress = addr != null;

    // Title = city + country (or street as fallback).
    // Subtitle = postal code (or street when postal is missing).
    final title =
        hasAddress ? _titleFrom(addr, l10n) : l10n.deliveryCardNoDestination;
    final subtitle = hasAddress ? _subtitleFrom(addr) : null;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap ?? () => _navigateToDetails(context),
          splashColor: status.color.withOpacity(0.08),
          highlightColor: status.color.withOpacity(0.04),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: status.color.withOpacity(0.22),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: cs.shadow.withOpacity(0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // ── Left accent stripe ──
                  Container(
                    width: 4,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          status.color,
                          status.color.withOpacity(0.5),
                        ],
                      ),
                    ),
                  ),

                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // ── Row 1: status pill + relative time ──
                          Row(
                            children: [
                              _StatusPill(status: status),
                              const Spacer(),
                              if (delivery.updatedAt != null)
                                _TimestampText(
                                  timestamp: delivery.updatedAt!,
                                  l10n: l10n,
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // ── Row 2: destination title + subtitle ──
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _LocationBadge(color: status.color),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style:
                                          theme.textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: cs.onSurface,
                                        height: 1.2,
                                        letterSpacing: -0.2,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (subtitle != null) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        subtitle,
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: cs.onSurfaceVariant,
                                          height: 1.3,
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

                          const SizedBox(height: 12),

                          // ── Row 3: meta chips (packages, weight, method) ──
                          _MetaRow(
                            delivery: delivery,
                            l10n: l10n,
                            statusColor: status.color,
                          ),

                          // ── Row 4: goods description (optional) ──
                          if (_hasText(delivery.deliveryGoodsDescription)) ...[
                            const SizedBox(height: 10),
                            _GoodsLine(
                              text: delivery.deliveryGoodsDescription!,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // ── Fee column on the right ──
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 14, 12, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // `Delivery.delivery_fee` is `Decimal?` after
                        // the Delivery migration. `_FeeBlock` accepts
                        // `Decimal`.
                        if (delivery.hasFee)
                          _FeeBlock(amount: delivery.deliveryFee!),
                        const Spacer(),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: cs.onSurfaceVariant.withOpacity(0.5),
                          size: 22,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _navigateToDetails(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final fetchedDelivery = await notifier.getDeliveryById(
      delivery.idDelivery,
      forceRefresh: true,
    );

    if (!context.mounted) return;

    if (fetchedDelivery == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.deliveryCardLoadFailed),
          backgroundColor: Theme.of(context).colorScheme.errorContainer,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          margin: const EdgeInsets.all(12),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DeliveryDetailScreen(
          delivery: fetchedDelivery,
          notifier: notifier,
        ),
      ),
    );
  }

  // ── Title and subtitle extraction ──

  /// Title: city + country, joined. Falls back to street if city missing.
  ///
  /// [l10n] is passed in rather than threaded through a static
  /// context — the previous implementation held a `static BuildContext?`
  /// that was never populated, so the fallback threw a null-check
  /// error whenever an address had a street but no city.
  String _titleFrom(DeliveryAddress addr, AppLocalizations l10n) {
    final parts = <String>[];
    if (_hasText(addr.addressCity)) parts.add(addr.addressCity!.trim());
    if (_hasText(addr.addressCountry)) parts.add(addr.addressCountry!.trim());
    if (parts.isNotEmpty) return parts.join(', ');
    if (_hasText(addr.addressStreet)) return addr.addressStreet!.trim();
    return l10n.deliveryCardNoDestination;
  }

  /// Subtitle: street + postal code. Falls back to postal code alone.
  String? _subtitleFrom(DeliveryAddress addr) {
    final parts = <String>[];
    if (_hasText(addr.addressStreet)) parts.add(addr.addressStreet!.trim());
    if (_hasText(addr.addressPostalCode)) {
      parts.add(addr.addressPostalCode!.trim());
    }
    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  bool _hasText(String? value) => value != null && value.trim().isNotEmpty;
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
      case 'READY_FOR_PICKUP':
        return DeliveryStatusConfig(
          icon: Icons.inventory_2_outlined,
          color: const Color(0xFF14B8A6),
          label: l10n.deliveryStatusReadyForPickup,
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
// SUB-WIDGETS
// ============================================================================

class _StatusPill extends StatelessWidget {
  final DeliveryStatusConfig status;

  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: status.color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(status.icon, size: 13, color: status.color),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: TextStyle(
              fontSize: 12,
              height: 1.1,
              fontWeight: FontWeight.w700,
              color: status.color,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _TimestampText extends StatelessWidget {
  final DateTime timestamp;
  final AppLocalizations l10n;

  const _TimestampText({required this.timestamp, required this.l10n});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Text(
      _relativeTime(timestamp),
      style: TextStyle(
        fontSize: 11,
        color: cs.onSurfaceVariant,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  String _relativeTime(DateTime ts) {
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

class _LocationBadge extends StatelessWidget {
  final Color color;

  const _LocationBadge({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        shape: BoxShape.circle,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.location_on_rounded,
        size: 20,
        color: color,
      ),
    );
  }
}

class _MetaRow extends StatelessWidget {
  final Delivery delivery;
  final AppLocalizations l10n;
  final Color statusColor;

  const _MetaRow({
    required this.delivery,
    required this.l10n,
    required this.statusColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final chips = <Widget>[];

    if (delivery.deliveryPackageCount != null &&
        delivery.deliveryPackageCount! > 0) {
      chips.add(_InfoChip(
        icon: Icons.inventory_2_outlined,
        label: l10n.deliveryDetailPackageCount(
          delivery.deliveryPackageCount!,
        ),
        color: cs.primary,
      ));
    }

    final Decimal? weight = delivery.deliveryTotalWeight;
    if (weight != null && weight > Decimal.zero) {
      chips.add(_InfoChip(
        icon: Icons.monitor_weight_outlined,
        label: l10n.deliveryDetailWeightKg(weight.toStringAsFixed(2)),
        color: cs.tertiary,
      ));
    }

    chips.add(_InfoChip(
      icon: Icons.local_shipping_outlined,
      label: _shippingLabel(l10n),
      color: statusColor,
    ));

    // ── Movement chip ──
    //
    // Mirrors the server's `in_transit_event_recorded` /
    // `out_for_delivery_event_recorded` fallback: a delivery has
    // "moved" when `current_address_id` is set and differs from
    // `address_id` (the destination). The same condition gates the
    // `shipped → in_transit` and `in_transit → out_for_delivery`
    // transitions — showing it here tells the operator which
    // deliveries can actually advance.
    //
    // Both states are shown (not just "movement detected" when
    // true) because "no movement" is meaningful for a `shipped`
    // row: it's the reason the next transition will be denied.
    final movement = _movementState(delivery);
    chips.add(_InfoChip(
      icon: movement.moved
          ? Icons.trending_up_rounded
          : Icons.trending_flat_rounded,
      label: movement.moved
          ? l10n.deliveryMovementDetected
          : l10n.deliveryNoMovement,
      color: movement.moved ? const Color(0xFF10B981) : cs.onSurfaceVariant,
    ));

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: chips,
    );
  }

  _MovementState _movementState(Delivery d) {
    final current = d.currentAddressId ?? 0;
    final destination = d.addressId ?? 0;
    // No tracking started yet → not moving.
    if (current <= 0) return const _MovementState(moved: false);
    // Current == destination → the goods are at their destination,
    // not in motion. (This is the state `deliver` needs, not the
    // state `in_transit` needs.)
    if (current == destination) return const _MovementState(moved: false);
    // Current != destination, current > 0 → the goods have moved
    // off the destination. This is the state the policy treats as
    // "in motion."
    return const _MovementState(moved: true);
  }

  String _shippingLabel(AppLocalizations l10n) {
    switch (delivery.deliveryShippingMethod.toString().toLowerCase()) {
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
      case 'standard':
      default:
        return l10n.shippingMethodStandard;
    }
  }
}

class _MovementState {
  final bool moved;
  const _MovementState({required this.moved});
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              height: 1.1,
              color: color,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}

class _GoodsLine extends StatelessWidget {
  final String text;

  const _GoodsLine({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(
            Icons.description_outlined,
            size: 14,
            color: cs.onSurfaceVariant,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: cs.onSurfaceVariant,
              height: 1.3,
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Right-aligned price block with a small caption above the amount.
class _FeeBlock extends StatelessWidget {
  /// Delivery fee, in [Decimal].
  final Decimal amount;

  const _FeeBlock({required this.amount});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          l10n.deliveryDetailFieldFee,
          style: theme.textTheme.labelSmall?.copyWith(
            color: cs.onSurfaceVariant,
            letterSpacing: 0.4,
            fontSize: 10,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          l10n.deliveryDetailPriceWithCurrency(
            amount.toStringAsFixed(2),
          ),
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: cs.onSurface,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}
