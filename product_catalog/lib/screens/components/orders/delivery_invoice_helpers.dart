// delivery_invoice_helpers.dart
import 'package:verdelia_core/business/Delivery.dart';
import 'package:verdelia_core/business/finance/FinancialDocument.dart';
import 'package:verdelia_core/business/finance/Order.dart';

/// One delivery-invoice attached to an order.
class DeliveryInvoiceRef {
  /// The delivery the invoice belongs to.
  final Delivery delivery;

  /// The invoice itself (a [FinancialDocument], same shape as the
  /// order's own invoice so downstream code doesn't branch on type).
  final FinancialDocument invoice;

  const DeliveryInvoiceRef({
    required this.delivery,
    required this.invoice,
  });

  int get deliveryId => delivery.idDelivery;
  int get invoiceId => invoice.documentId;
}

/// Return every delivery-invoice on [order] that is **not** the
/// order's own invoice.
///
/// The wire can nest the same invoice under both `order.invoice` and
/// `order.orderedItems[*].delivery.invoice` — if they match by id,
/// it's the same invoice and should only be shown once. This helper
/// filters that case out, so callers always get "invoices that live
/// on deliveries and aren't the order's primary invoice."
///
/// Orders where the delivery carries no invoice, or where every
/// delivery-invoice matches the order invoice, return an empty list.
List<DeliveryInvoiceRef> deliveryOnlyInvoices(Order order) {
  final orderInvoiceId = order.invoice?.invoiceId ?? 0;

  // Dedup by invoice id: an order with multiple line items may have
  // the same delivery repeated under each item's `delivery` field.
  final seen = <int>{};
  final out = <DeliveryInvoiceRef>[];

  for (final item in order.orderedItems) {
    final delivery = item.delivery;
    if (delivery == null) continue;
    final invoice = delivery.invoice;
    if (invoice == null) continue;

    // Skip the order's own invoice.
    if (orderInvoiceId > 0 && invoice.documentId == orderInvoiceId) {
      continue;
    }

    // Skip duplicates (same delivery appeared under multiple items).
    if (!seen.add(invoice.documentId)) continue;

    out.add(DeliveryInvoiceRef(
      delivery: delivery,
      invoice: invoice,
    ));
  }

  return out;
}

/// Convenience: is there at least one delivery-only invoice?
bool hasDeliveryOnlyInvoices(Order order) =>
    deliveryOnlyInvoices(order).isNotEmpty;
