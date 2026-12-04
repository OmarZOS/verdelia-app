// delivery_invoice_chip.dart
import 'package:flutter/material.dart';
import 'package:verdelia_core/business/finance/FinancialDocument.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';

import 'invoice_status_helpers.dart';

/// A compact chip showing a delivery-invoice's status, tappable to
/// open the delivery. Labeled `Delivery #N` to distinguish it from
/// the order's own invoice chip.
class DeliveryInvoiceChip extends StatelessWidget {
  final int deliveryId;
  final FinancialDocument invoice;
  final VoidCallback? onTap;

  const DeliveryInvoiceChip({
    super.key,
    required this.deliveryId,
    required this.invoice,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loc = AppLocalizations.of(context)!;
    final color = invoiceStatusColor(invoice.documentStatus, theme);
    final label = invoiceStatusText(invoice.documentStatus, loc);

    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.local_shipping_outlined,
            size: 11,
            color: color,
          ),
          const SizedBox(width: 3),
          Text(
            '#$deliveryId',
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.1,
            ),
          ),
          const SizedBox(width: 4),
          Container(
            width: 1,
            height: 9,
            color: color.withOpacity(0.3),
          ),
          const SizedBox(width: 4),
          if (invoice.isOverdue) ...[
            Icon(Icons.warning_amber_rounded, size: 10, color: color),
            const SizedBox(width: 2),
          ],
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w600,
              color: color,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: content,
    );
  }
}
