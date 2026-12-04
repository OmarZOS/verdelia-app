import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:verdelia_core/business/finance/Order.dart';
import 'package:verdelia_core/business/finance/OrderedItem.dart';
import 'package:verdelia_localizations/gen_l10n/app_localizations.dart';
import 'package:ui/components/finance/financial_ui_manager.dart';
import 'package:ui/components/order/order_ui_manager.dart';

class OrderItemsCard extends StatefulWidget {
  final Order order;
  final bool showActions;
  final Function(OrderedItem)? onItemTap;
  final Function(OrderedItem, int)? onQuantityUpdate;
  final bool isEditable;

  const OrderItemsCard({
    super.key,
    required this.order,
    this.showActions = true,
    this.onItemTap,
    this.onQuantityUpdate,
    this.isEditable = false,
  });

  @override
  State<OrderItemsCard> createState() => _OrderItemsCardState();
}

class _OrderItemsCardState extends State<OrderItemsCard> {
  bool _isExpanded = true;
  String _sortOption = 'position';
  bool _groupByCategory = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final hasItems = widget.order.hasItems();
    final items = widget.order.items ?? const <OrderedItem>[];

    if (!hasItems) {
      return _buildEmptyItemsState(theme, l10n);
    }

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.shadow.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: theme.colorScheme.outline.withOpacity(0.1),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(theme, l10n, items.length),
          if (_isExpanded) ...[
            const SizedBox(height: 12),
            _buildSortingOptions(theme, l10n, items),
            const SizedBox(height: 8),
            _buildItemsList(theme, l10n, items),
            const SizedBox(height: 20),
            _buildOrderSummary(theme, l10n),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(
    ThemeData theme,
    AppLocalizations l10n,
    int itemCount,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: theme.colorScheme.primary.withOpacity(0.2),
              ),
            ),
            child: Icon(
              Icons.shopping_basket_rounded,
              color: theme.colorScheme.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.orderItemsTxt,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  l10n.items(itemCount, _getTotalQuantity(), 0),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () {
              setState(() => _isExpanded = !_isExpanded);
            },
            icon: Icon(
              _isExpanded
                  ? Icons.expand_less_rounded
                  : Icons.expand_more_rounded,
              color: theme.colorScheme.onSurfaceVariant,
              size: 24,
            ),
            // tooltip: _isExpanded
            //     ? l10n.orderItemsCollapseTooltip
            //     : l10n.orderItemsExpandTooltip,
          ),
        ],
      ),
    );
  }

  Widget _buildSortingOptions(
    ThemeData theme,
    AppLocalizations l10n,
    List<OrderedItem> items,
  ) {
    final canGroup = items.any(
      (item) => item.orderedProduct?.productCategoryId != null,
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: [
          PopupMenuButton<String>(
            icon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.sort_rounded,
                  size: 18,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Text(
                  l10n.order,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onSelected: (value) => setState(() => _sortOption = value),
            itemBuilder: (context) => [
              // _sortMenuItem(
              //   theme,
              //   value: 'position',
              //   icon: Icons.format_list_numbered,
              //   label: l10n.orderItemsSortPosition,
              // ),
              _sortMenuItem(
                theme,
                value: 'name',
                icon: Icons.sort_by_alpha,
                label: l10n.productNameTxt,
              ),
              _sortMenuItem(
                theme,
                value: 'price',
                icon: Icons.attach_money,
                label: l10n.priceText,
              ),
              _sortMenuItem(
                theme,
                value: 'quantity',
                icon: Icons.format_list_numbered_rtl,
                label: l10n.quantityLabel,
              ),
            ],
          ),
          const Spacer(),
          if (canGroup)
            FilterChip(
              label: Text(l10n.categoryText),
              selected: _groupByCategory,
              onSelected: (selected) {
                setState(() => _groupByCategory = selected);
              },
              avatar: Icon(
                _groupByCategory ? Icons.check : Icons.category_outlined,
                size: 18,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _sortMenuItem(
    ThemeData theme, {
    required String value,
    required IconData icon,
    required String label,
  }) {
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(icon, size: 20, color: theme.colorScheme.onSurface),
          const SizedBox(width: 12),
          Text(label),
        ],
      ),
    );
  }

  Widget _buildItemsList(
    ThemeData theme,
    AppLocalizations l10n,
    List<OrderedItem> items,
  ) {
    final sortedItems = _sortItems(items);

    if (_groupByCategory) {
      return _buildGroupedItems(theme, l10n, sortedItems);
    }

    return ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: sortedItems.length,
      separatorBuilder: (context, index) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Divider(
          height: 1,
          color: theme.colorScheme.outline.withOpacity(0.1),
        ),
      ),
      itemBuilder: (context, index) {
        return _buildOrderItemTile(
          theme,
          l10n,
          sortedItems[index],
          index + 1,
        );
      },
    );
  }

  Widget _buildGroupedItems(
    ThemeData theme,
    AppLocalizations l10n,
    List<OrderedItem> items,
  ) {
    final groupedItems = <int, List<OrderedItem>>{};
    for (final item in items) {
      final categoryId = item.orderedProduct?.productCategoryId ?? 0;
      groupedItems.putIfAbsent(categoryId, () => []).add(item);
    }

    return Column(
      children: groupedItems.entries.map((entry) {
        final categoryItems = entry.value;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    _getCategoryIcon(entry.key),
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${categoryItems.length}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ...categoryItems.asMap().entries.map((itemEntry) {
              final index = itemEntry.key;
              final item = itemEntry.value;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    _buildOrderItemTile(theme, l10n, item, index + 1),
                    if (index < categoryItems.length - 1)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Divider(
                          height: 1,
                          color: theme.colorScheme.outline.withOpacity(0.1),
                          indent: 56,
                        ),
                      ),
                  ],
                ),
              );
            }),
          ],
        );
      }).toList(),
    );
  }

  Widget _buildOrderItemTile(
    ThemeData theme,
    AppLocalizations l10n,
    OrderedItem item,
    int position,
  ) {
    final product = item.orderedProduct;
    final isDelivered = item.isDelivered;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: () => widget.onItemTap?.call(item),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '$position',
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product?.productName ?? l10n.unknown,
                            style: theme.textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (widget.isEditable &&
                            widget.onQuantityUpdate != null)
                          _buildQuantitySelector(theme, item),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (product?.productBrand != null &&
                        product!.productBrand.isNotEmpty)
                      Row(
                        children: [
                          Icon(
                            Icons.branding_watermark_outlined,
                            size: 14,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            product.productBrand,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceVariant,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            l10n.price(
                              item.unitPrice.toStringAsFixed(2),
                            ),
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            l10n.orderAmountText(
                                item.orderedQuantity.toString()),
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          FinancialUIManager.formatCurrency(
                            item.totalPrice,
                            context,
                          ),
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    if ((item.productDiscount ?? Decimal.zero) >
                        Decimal.zero) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.local_offer_outlined,
                                  size: 12,
                                  color: Colors.green,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  l10n.price(
                                    item.productDiscount!.toStringAsFixed(2),
                                  ),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: Colors.green,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (item.orderedItemDeliveryStatus != null ||
                        (item.orderedItemDeliveryFee ?? Decimal.zero) >
                            Decimal.zero) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            isDelivered
                                ? Icons.check_circle_outline_rounded
                                : Icons.local_shipping_outlined,
                            size: 14,
                            color: isDelivered
                                ? Colors.green
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              _getDeliveryStatusText(l10n, item),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: isDelivered
                                    ? Colors.green
                                    : theme.colorScheme.onSurfaceVariant,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if ((item.orderedItemDeliveryFee ?? Decimal.zero) >
                              Decimal.zero)
                            Text(
                              l10n.price(
                                item.orderedItemDeliveryFee!.toStringAsFixed(2),
                              ),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuantitySelector(ThemeData theme, OrderedItem item) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outline.withOpacity(0.2)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              Icons.remove,
              size: 16,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            onPressed: () {
              final newQty = item.orderedQuantity - 1;
              if (newQty > 0) {
                widget.onQuantityUpdate?.call(item, newQty);
              }
            },
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              '${item.orderedQuantity}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            icon: Icon(
              Icons.add,
              size: 16,
              color: theme.colorScheme.primary,
            ),
            onPressed: () {
              widget.onQuantityUpdate?.call(item, item.orderedQuantity + 1);
            },
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderSummary(ThemeData theme, AppLocalizations l10n) {
    final items = widget.order.items ?? const <OrderedItem>[];

    final subtotal = widget.order.totalPrice;
    final discount = widget.order.orderDiscount ?? Decimal.zero;
    final vat = items.fold(
      Decimal.zero,
      (sum, item) => sum + (item.vatAmount ?? Decimal.zero),
    );
    final delivery = items.fold(
      Decimal.zero,
      (sum, item) => sum + (item.orderedItemDeliveryFee ?? Decimal.zero),
    );
    final total = subtotal - discount + vat + delivery;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceVariant.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: theme.colorScheme.outline.withOpacity(0.1),
          ),
        ),
        child: Column(
          children: [
            _buildSummaryRow(
              theme,
              l10n.subtotal,
              l10n.price(subtotal.toStringAsFixed(2)),
            ),
            if (discount > Decimal.zero) ...[
              const SizedBox(height: 4),
              _buildSummaryRow(
                theme,
                l10n.discount,
                l10n.price(discount.toStringAsFixed(2)),
                color: Colors.green,
              ),
            ],
            if (vat > Decimal.zero) ...[
              const SizedBox(height: 4),
              _buildSummaryRow(
                theme,
                l10n.vatLabel,
                l10n.price(vat.toStringAsFixed(2)),
                color: Colors.blue,
              ),
            ],
            if (delivery > Decimal.zero) ...[
              const SizedBox(height: 4),
              _buildSummaryRow(
                theme,
                l10n.delivery,
                l10n.price(delivery.toStringAsFixed(2)),
                color: Colors.orange,
              ),
            ],
            const SizedBox(height: 8),
            Divider(
              height: 1,
              color: theme.colorScheme.outline.withOpacity(0.2),
            ),
            const SizedBox(height: 8),
            _buildSummaryRow(
              theme,
              l10n.total,
              l10n.price(total.toStringAsFixed(2)),
              isTotal: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryRow(
    ThemeData theme,
    String label,
    String value, {
    Color? color,
    bool isTotal = false,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: isTotal ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
        ),
        Text(
          value,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: color ??
                (isTotal
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurface),
            fontWeight: isTotal ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyItemsState(ThemeData theme, AppLocalizations l10n) {
    return Container(
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.outline.withOpacity(0.1),
        ),
      ),
      child: Column(
        children: [
          Icon(
            Icons.shopping_basket_outlined,
            size: 64,
            color: theme.colorScheme.onSurfaceVariant.withOpacity(0.5),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.deliveryDetailEmptyItems,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.deliveryDetailEmptyItems,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant.withOpacity(0.7),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ── Helpers ────────────────────────────────────────────────

  List<OrderedItem> _sortItems(List<OrderedItem> items) {
    // Sort a copy — the caller's list is the order's own `items`
    // reference; mutating it corrupts the model across rebuilds.
    final copy = List<OrderedItem>.from(items);
    switch (_sortOption) {
      case 'name':
        copy.sort((a, b) => (a.orderedProduct?.productName ?? '')
            .compareTo(b.orderedProduct?.productName ?? ''));
        break;
      case 'price':
        copy.sort((a, b) => b.totalPrice.compareTo(a.totalPrice));
        break;
      case 'quantity':
        copy.sort((a, b) => b.orderedQuantity.compareTo(a.orderedQuantity));
        break;
      case 'position':
      default:
        break;
    }
    return copy;
  }

  IconData _getCategoryIcon(int categoryId) {
    switch (categoryId) {
      case 1:
        return Icons.electrical_services;
      case 2:
        return Icons.checkroom;
      case 3:
        return Icons.restaurant;
      case 4:
        return Icons.home;
      case 5:
        return Icons.menu_book;
      case 6:
        return Icons.sports_soccer;
      default:
        return Icons.category;
    }
  }

  String _getDeliveryStatusText(AppLocalizations l10n, OrderedItem item) {
    final raw = item.orderedItemDeliveryStatus?.toLowerCase();
    switch (raw) {
      case 'delivered':
        return l10n.deliveredTxt;
      case 'in_transit':
        return l10n.inTransitTxt;
      case 'out_for_delivery':
        return l10n.deliveryOutForDelivery;
      case 'shipped':
        return l10n.shippedTxt;
      case 'confirmed':
        return l10n.deliveryConfirmed;
      case 'processing':
        return l10n.processing;
      case 'pending':
        return l10n.pending;
      case 'cancelled':
      case 'canceled':
        return l10n.canceled;
      case 'failed':
        return l10n.failed;
      case 'returned':
        return l10n.deliveryReturned;
      default:
        return l10n.unknown;
    }
  }

  int _getTotalQuantity() {
    return widget.order.items
            ?.fold<int>(0, (sum, item) => sum + item.orderedQuantity) ??
        0;
  }
}
