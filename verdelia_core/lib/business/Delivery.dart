// Delivery.dart
import 'package:decimal/decimal.dart';
import 'package:verdelia_core/app/AppUser.dart';
import 'package:verdelia_core/app/Person.dart';
import 'package:verdelia_core/business/DeliveryBroker.dart';
import 'package:verdelia_core/business/delivery_provider.dart';
import 'package:verdelia_core/business/finance/FinancialDocument.dart';
import 'package:verdelia_core/business/finance/Order.dart';
import 'package:verdelia_core/business/finance/OrderedItem.dart';

class Delivery {
  final int idDelivery;

  final int? deliverySourceId;
  final String? deliverySourceType;

  final int? deliveryBrokerId;
  final int? deliveryProviderId;
  final int? recipientPersonId;
  final int? recipientProviderId;
  final int? carryingUserId;

  final String? deliveryShippingMethod;

  /// Delivery fee, in [Decimal]. Null when the payload didn't carry
  /// one — matches [Delivery.delivery_fee].
  final Decimal? deliveryFee;

  final int? deliveryPackageCount;

  /// Total cargo weight, in [Decimal] — matches
  /// [Delivery.delivery_total_weight].
  final Decimal? deliveryTotalWeight;

  final String? deliveryCargoDimensions;
  final String? deliveryGoodsDescription;
  final String? specialInstructions;
  final String? hsCode;

  /// Same enum as [Delivery.delivery_status].
  final DeliveryStatus deliveryStatus;

  final int? deliveryInvoiceRef;

  final int? addressId;
  final int? currentAddressId;

  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Nested address — same class as [Delivery.delivery_address].
  final DeliveryAddress? deliveryAddress;

  /// Invoice attached to this delivery, when the wire inlines one.
  /// Null when the endpoint omits it (some payloads only carry the
  /// invoice at the parent `Order` level).
  final FinancialDocument? invoice;

  /// Structured provider snapshot from the wire. Kept as a
  /// `Map<String, dynamic>` for the same reason [deliveryBroker] is:
  /// the payload varies (sometimes the full `Supplier` shape,
  /// sometimes just the ids), and a parallel model would have to be
  /// kept in sync with the server's projection choices.
  final DeliveryProvider? deliveryProvider;
  final DeliveryBroker? deliveryBroker;

  final Person? recipientPerson;
  final AppUser? recipientAppUser;

  Delivery({
    required this.idDelivery,
    this.deliverySourceId,
    this.deliverySourceType,
    this.deliveryBrokerId,
    this.deliveryProviderId,
    this.recipientPersonId,
    this.recipientProviderId,
    this.carryingUserId,
    this.deliveryShippingMethod,
    this.deliveryFee,
    this.deliveryPackageCount,
    this.deliveryTotalWeight,
    this.deliveryCargoDimensions,
    this.deliveryGoodsDescription,
    this.specialInstructions,
    this.recipientPerson,
    this.recipientAppUser,
    this.hsCode,
    this.deliveryStatus = DeliveryStatus.pending,
    this.deliveryInvoiceRef,
    this.addressId,
    this.currentAddressId,
    this.createdAt,
    this.updatedAt,
    this.deliveryAddress,
    this.invoice,
    this.deliveryProvider,
    this.deliveryBroker,
  });

  factory Delivery.fromJson(Map<String, dynamic> json) {
    DeliveryAddress? parsedAddress;
    final rawAddress = json['delivery_address'] ?? json['address'];
    if (rawAddress is Map) {
      try {
        parsedAddress = DeliveryAddress.fromJson(
          Map<String, dynamic>.from(rawAddress),
        );
      } catch (_) {
        parsedAddress = null;
      }
    }

    Person? parsedRecipient;
    final rawRecipient = json['recipient_person'];
    if (rawRecipient is Map) {
      try {
        parsedRecipient = Person.fromJson(
          Map<String, dynamic>.from(rawRecipient),
        );
      } catch (_) {
        parsedRecipient = null;
      }
    }

    AppUser? parsedRecipientUser;
    if (rawRecipient is Map) {
      parsedRecipientUser = AppUser.fromRecipientPersonJson(
        Map<String, dynamic>.from(rawRecipient),
      );
    }

    FinancialDocument? parsedInvoice;
    final rawInvoice = json['invoice'];
    if (rawInvoice is Map) {
      try {
        parsedInvoice = FinancialDocument.fromJson(
          Map<String, dynamic>.from(rawInvoice),
        );
      } catch (_) {
        parsedInvoice = null;
      }
    }

    final rawProvider = json['delivery_provider'];
    DeliveryProvider? parsedProvider;
    if (rawProvider is Map) {
      try {
        parsedProvider = DeliveryProvider.fromJson(
          Map<String, dynamic>.from(rawProvider),
        );
      } catch (_) {
        parsedProvider = null;
      }
    }

    final rawBroker = json['delivery_broker'];
    DeliveryBroker? parsedBroker;
    if (rawBroker is Map) {
      try {
        parsedBroker = DeliveryBroker.fromJson(
          Map<String, dynamic>.from(rawBroker),
        );
      } catch (_) {
        parsedBroker = null;
      }
    }
    return Delivery(
      idDelivery: (json['id_delivery'] as num?)?.toInt() ?? 0,
      deliverySourceId: (json['delivery_source_id'] as num?)?.toInt(),
      deliverySourceType: json['delivery_source_type'] as String?,
      deliveryBrokerId: (json['delivery_broker_id'] as num?)?.toInt(),
      deliveryProviderId: (json['delivery_provider_id'] as num?)?.toInt(),
      recipientPersonId: (json['recipient_person_id'] as num?)?.toInt(),
      recipientProviderId: (json['recipient_provider_id'] as num?)?.toInt(),
      carryingUserId: (json['carrying_user_id'] as num?)?.toInt(),
      deliveryShippingMethod: json['delivery_shipping_method'] as String?,
      deliveryFee: _readDecimal(json['delivery_fee']),
      deliveryPackageCount: (json['delivery_package_count'] as num?)?.toInt(),
      deliveryTotalWeight: _readDecimal(json['delivery_total_weight']),
      deliveryCargoDimensions: json['delivery_cargo_dimensions'] as String?,
      deliveryGoodsDescription: json['delivery_goods_description'] as String?,
      specialInstructions: (json['special_instructions'] ??
          json['delivery_special_instructions']) as String?,
      hsCode: json['hs_code'] as String?,
      deliveryStatus:
          DeliveryStatus.fromWire(json['delivery_status'] as String?),
      deliveryInvoiceRef: (json['delivery_invoice_ref'] as num?)?.toInt(),
      addressId: ((json['address_id'] ?? json['delivery_address_id']) as num?)
          ?.toInt(),
      currentAddressId: ((json['current_address_id'] ??
              json['delivery_current_address_id']) as num?)
          ?.toInt(),
      createdAt: _parseNullableDateTime(
        json['created_at'] ?? json['delivery_created_at'],
      ),
      updatedAt: _parseNullableDateTime(
        json['updated_at'] ?? json['delivery_updated_at'],
      ),
      deliveryAddress: parsedAddress,
      invoice: parsedInvoice,
      deliveryProvider: parsedProvider,
      deliveryBroker: parsedBroker,
    );
  }

  bool get hasRecipient => recipientPerson != null || recipientPersonId != null;
  String? get recipientName => recipientPerson?.fullName.isNotEmpty == true
      ? recipientPerson!.fullName
      : recipientAppUser?.displayName;
  String? get recipientPhone => recipientPerson?.phone;
  String? get recipientEmail => recipientPerson?.email;

  // ── Invoice-derived line items ──────────────────────────────

  /// Every ordered line item attached to this delivery, pulled from
  /// the nested invoice's placed orders.
  ///
  /// The wire nests items under
  /// `delivery.invoice.placed_order[*].ordered_item[*]`. `FinancialDocument`
  /// already parses those into `placedOrders`, and each `Order` already
  /// parses its `ordered_item` into `items`. This getter flattens the
  /// two levels and filters by this delivery's id, so a delivery that
  /// shares an invoice with sibling deliveries only sees its own lines.
  List<OrderedItem> get orderedItems {
    final inv = invoice;
    if (inv == null) return const [];

    final out = <OrderedItem>[];
    for (final order in inv.placedOrders) {
      if (order is! Order) continue;
      for (final item in order.items ?? []) {
        // The line carries its own `delivery` record; if it matches
        // this delivery, keep it. If the line's delivery is null but
        // the invoice has a single placed order, the item belongs to
        // this delivery — a line can reference the invoice without
        // duplicating the delivery block on the wire.
        if (item.delivery?.idDelivery == idDelivery) {
          out.add(item);
        } else if (item.delivery == null && inv.placedOrders.length == 1) {
          out.add(item);
        }
      }
    }
    return out;
  }

  /// True when the delivery payload carries line items (either
  /// directly or via the nested invoice's placed orders).
  bool get hasOrderedItems => orderedItems.isNotEmpty;

  // ── Provider snapshot accessors ─────────────────────────────

  int? get providerUserId => deliveryProvider?.userId ?? deliveryProviderId;
  int? get providerOrgId => deliveryProvider?.orgId;
  int? get providerWalletId => deliveryProvider?.walletId;
  int? get providerTypeId => deliveryProvider?.typeId;
  int? get providerDetailsId => deliveryProvider?.detailsId;
  int? get providerLocationId => deliveryProvider?.locationId;
  bool? get providerVerified => deliveryProvider?.verified;

// Broker
  int? get brokerId => deliveryBroker?.id ?? deliveryBrokerId;
  String? get brokerName => deliveryBroker?.name;
  String? get brokerLabel => deliveryBroker?.label;
  String? get brokerLogoUrl => deliveryBroker?.logoUrl;
  int? get brokerWalletId => deliveryBroker?.walletId;
  bool get brokerVerified => deliveryBroker?.verified ?? false;

  static int? _asInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  // ── Serialization ───────────────────────────────────────────

  Map<String, dynamic> toJson() {
    return {
      'id_delivery': idDelivery,
      'delivery_source_id': deliverySourceId,
      'delivery_source_type': deliverySourceType,
      'delivery_broker_id': deliveryBrokerId,
      'delivery_provider_id': deliveryProviderId,
      'recipient_person_id': recipientPersonId,
      'recipient_provider_id': recipientProviderId,
      'carrying_user_id': carryingUserId,
      'delivery_shipping_method': deliveryShippingMethod,
      'delivery_fee': deliveryFee != null ? _decimalToWire(deliveryFee!) : null,
      'delivery_package_count': deliveryPackageCount,
      'delivery_total_weight': deliveryTotalWeight != null
          ? _decimalToWire(deliveryTotalWeight!)
          : null,
      'delivery_cargo_dimensions': deliveryCargoDimensions,
      'delivery_goods_description': deliveryGoodsDescription,
      'special_instructions': specialInstructions,
      'hs_code': hsCode,
      'delivery_status': deliveryStatus.wireValue,
      'delivery_invoice_ref': deliveryInvoiceRef,
      'address_id': addressId,
      'current_address_id': currentAddressId,
      'created_at': createdAt?.toIso8601String(),
      'updated_at': updatedAt?.toIso8601String(),
      if (deliveryProvider != null)
        'delivery_provider': deliveryProvider!.toJson(),
      if (deliveryBroker != null) 'delivery_broker': deliveryBroker!.toJson(),
      if (deliveryAddress != null) 'address': deliveryAddress!.toJson(),
      if (invoice != null) 'invoice': invoice!.toInvoiceWireJson(),
      if (deliveryProvider != null) 'delivery_provider': deliveryProvider,
      if (deliveryBroker != null) 'delivery_broker': deliveryBroker,
    };
  }

  Map<String, dynamic> toJsonForService() {
    return {
      'id': idDelivery,
      'source_id': deliverySourceId,
      'source_type': deliverySourceType,
      'broker_id': deliveryBrokerId,
      'provider_id': deliveryProviderId,
      'shipping_method': deliveryShippingMethod,
      'fee': deliveryFee != null ? _decimalToWire(deliveryFee!) : null,
      'package_count': deliveryPackageCount,
      'total_weight': deliveryTotalWeight != null
          ? _decimalToWire(deliveryTotalWeight!)
          : null,
      'cargo_dimensions': deliveryCargoDimensions,
      'goods_description': deliveryGoodsDescription,
      'special_instructions': specialInstructions,
      'hs_code': hsCode,
      'status': deliveryStatus.wireValue,
      'invoice_ref': deliveryInvoiceRef,
      'address_id': addressId,
      'current_address_id': currentAddressId,
      if (deliveryAddress != null) 'address': deliveryAddress!.toJson(),
    };
  }

  // ── Status helpers ──────────────────────────────────────────

  bool get isConfirmed => deliveryStatus.isConfirmed;
  bool get isPending => deliveryStatus.isPending;
  bool get isInTransit => deliveryStatus.isInTransit;
  bool get isDelivered => deliveryStatus.isDelivered;
  bool get isCancelled => deliveryStatus.isCancelled;
  bool get isFailed => deliveryStatus.isFailed;
  bool get isReturned => deliveryStatus.isReturned;

  bool get isTerminal => deliveryStatus.isTerminal;
  bool get canBeUpdated => deliveryStatus.canBeUpdated;
  bool get canBeCancelled => deliveryStatus.canBeCancelled;

  // ── Derived flags ───────────────────────────────────────────

  bool get hasFee => deliveryFee != null && deliveryFee! > Decimal.zero;

  bool get hasWeight =>
      deliveryTotalWeight != null && deliveryTotalWeight! > Decimal.zero;

  bool get hasAddress => deliveryAddress != null || addressId != null;

  bool get hasInvoice => invoice != null;

  bool get hasProvider =>
      deliveryProvider != null || deliveryProviderId != null;

  bool get hasBroker => deliveryBroker != null || deliveryBrokerId != null;

  @override
  String toString() => 'Delivery(id: $idDelivery, '
      'source: $deliverySourceType#$deliverySourceId, '
      'provider: $deliveryProviderId, '
      'status: ${deliveryStatus.wireValue}, '
      'fee: ${deliveryFee ?? Decimal.zero})';
}

// ============================================================================
// Parse helpers
// ============================================================================

Decimal? _readDecimal(dynamic v) {
  if (v == null) return null;
  if (v is Decimal) return v;
  if (v is int) return Decimal.fromInt(v);
  if (v is double) {
    if (v.isNaN || v.isInfinite) return null;
    return Decimal.tryParse(v.toString());
  }
  if (v is String) return Decimal.tryParse(v);
  return null;
}

double _decimalToDouble(Decimal v) => double.parse(v.toString());

num _decimalToWire(Decimal v) => _decimalToDouble(v);

DateTime? _parseNullableDateTime(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v);
  return null;
}

enum DeliveryStatus {
  pending,
  processing,
  confirmed,
  shipped,
  inTransit,
  outForDelivery,
  delivered,
  failed,
  cancelled,
  returned,
  refunded;

  String get wireValue {
    switch (this) {
      case DeliveryStatus.pending:
        return 'pending';
      case DeliveryStatus.processing:
        return 'processing';
      case DeliveryStatus.confirmed:
        return 'confirmed';
      case DeliveryStatus.shipped:
        return 'shipped';
      case DeliveryStatus.inTransit:
        return 'in_transit';
      case DeliveryStatus.outForDelivery:
        return 'out_for_delivery';
      case DeliveryStatus.delivered:
        return 'delivered';
      case DeliveryStatus.failed:
        return 'failed';
      case DeliveryStatus.cancelled:
        return 'cancelled';
      case DeliveryStatus.returned:
        return 'returned';
      case DeliveryStatus.refunded:
        return 'refunded';
    }
  }

  String get label {
    switch (this) {
      case DeliveryStatus.pending:
        return 'Pending';
      case DeliveryStatus.processing:
        return 'Processing';
      case DeliveryStatus.confirmed:
        return 'Confirmed';
      case DeliveryStatus.shipped:
        return 'Shipped';
      case DeliveryStatus.inTransit:
        return 'In Transit';
      case DeliveryStatus.outForDelivery:
        return 'Out for Delivery';
      case DeliveryStatus.delivered:
        return 'Delivered';
      case DeliveryStatus.failed:
        return 'Failed';
      case DeliveryStatus.cancelled:
        return 'Cancelled';
      case DeliveryStatus.returned:
        return 'Returned';
      case DeliveryStatus.refunded:
        return 'Refunded';
    }
  }

  static DeliveryStatus fromWire(String? raw) {
    if (raw == null || raw.isEmpty) return DeliveryStatus.pending;
    switch (raw.toLowerCase().trim()) {
      case 'pending':
        return DeliveryStatus.pending;
      case 'processing':
        return DeliveryStatus.processing;
      case 'confirmed':
        return DeliveryStatus.confirmed;
      case 'shipped':
        return DeliveryStatus.shipped;
      case 'in_transit':
        return DeliveryStatus.inTransit;
      case 'out_for_delivery':
        return DeliveryStatus.outForDelivery;
      case 'delivered':
        return DeliveryStatus.delivered;
      case 'failed':
        return DeliveryStatus.failed;
      case 'cancelled':
      case 'canceled':
        return DeliveryStatus.cancelled;
      case 'returned':
        return DeliveryStatus.returned;
      case 'refunded':
        return DeliveryStatus.refunded;
      default:
        return DeliveryStatus.pending;
    }
  }

  bool get isPending => this == DeliveryStatus.pending;
  bool get isProcessing => this == DeliveryStatus.processing;
  bool get isConfirmed => this == DeliveryStatus.confirmed;
  bool get isShipped => this == DeliveryStatus.shipped;
  bool get isInTransit => this == DeliveryStatus.inTransit;
  bool get isOutForDelivery => this == DeliveryStatus.outForDelivery;
  bool get isDelivered => this == DeliveryStatus.delivered;
  bool get isFailed => this == DeliveryStatus.failed;
  bool get isCancelled => this == DeliveryStatus.cancelled;
  bool get isReturned => this == DeliveryStatus.returned;
  bool get isRefunded => this == DeliveryStatus.refunded;

  bool get isActive =>
      isPending ||
      isProcessing ||
      isConfirmed ||
      isShipped ||
      isInTransit ||
      isOutForDelivery;

  bool get isTerminal =>
      isDelivered || isFailed || isCancelled || isReturned || isRefunded;

  bool get canBeCancelled => isPending || isProcessing || isConfirmed;
  bool get canBeUpdated => !isTerminal;
}

class DeliveryAddress {
  final int idAddress;
  final String? addressCity;
  final String? addressStreet;
  final String? addressPostalCode;
  final String? addressCountry;

  DeliveryAddress({
    required this.idAddress,
    this.addressCity,
    this.addressStreet,
    this.addressPostalCode,
    this.addressCountry,
  });

  factory DeliveryAddress.fromJson(Map<String, dynamic> json) {
    return DeliveryAddress(
      idAddress: (json['id_address'] as num?)?.toInt() ?? 0,
      addressCity: json['address_city'] as String?,
      addressStreet: json['address_street'] as String?,
      addressPostalCode: json['address_postal_code'] as String?,
      addressCountry: json['address_country'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id_address': idAddress,
        if (addressCity != null) 'address_city': addressCity,
        if (addressStreet != null) 'address_street': addressStreet,
        if (addressPostalCode != null) 'address_postal_code': addressPostalCode,
        if (addressCountry != null) 'address_country': addressCountry,
      };

  String get fullAddress {
    final parts = <String>[];
    if (addressStreet != null && addressStreet!.isNotEmpty) {
      parts.add(addressStreet!);
    }
    if (addressCity != null && addressCity!.isNotEmpty) parts.add(addressCity!);
    if (addressPostalCode != null && addressPostalCode!.isNotEmpty) {
      parts.add(addressPostalCode!);
    }
    if (addressCountry != null && addressCountry!.isNotEmpty) {
      parts.add(addressCountry!);
    }
    return parts.join(', ');
  }

  @override
  String toString() => fullAddress;
}

class DeliveryData {
  int idDelivery;
  int recipientPerson;
  int recipientProvider;
  int? deliveryPackageCount;

  /// Total cargo weight, in [Decimal].
  Decimal? deliveryTotalWeight;

  String? deliveryCargoDimensions;
  String? deliveryGoodsDescription;
  String? hsCode;
  String? deliveryMerchantName;
  String deliveryShippingMethod;
  String? deliverySpecialInstructions;
  String deliveryStatus;
  int? deliveryAddressId;
  int? deliveryCurrentAddressId;

  /// Delivery fee, in [Decimal].
  Decimal? deliveryFee;

  int? deliveryInvoiceRef;
  int? deliveryProviderId;
  int? deliveryBrokerId;
  String? deliverySourceType;
  int? deliverySourceId;

  DeliveryData({
    this.idDelivery = 0,
    this.recipientPerson = 0,
    this.recipientProvider = 0,
    this.deliveryPackageCount,
    this.deliveryTotalWeight,
    this.deliveryCargoDimensions,
    this.deliveryGoodsDescription,
    this.hsCode,
    this.deliveryMerchantName,
    this.deliveryShippingMethod = 'standard',
    this.deliverySpecialInstructions,
    this.deliveryStatus = 'pending',
    this.deliveryAddressId,
    this.deliveryCurrentAddressId,
    this.deliveryFee,
    this.deliveryInvoiceRef,
    this.deliveryProviderId,
    this.deliveryBrokerId,
    this.deliverySourceType,
    this.deliverySourceId,
  });

  factory DeliveryData.fromDelivery(Delivery delivery) {
    return DeliveryData(
      idDelivery: delivery.idDelivery,
      recipientPerson: delivery.recipientPersonId ?? 0,
      recipientProvider: delivery.recipientProviderId ?? 0,
      deliveryPackageCount: delivery.deliveryPackageCount,
      deliveryTotalWeight: delivery.deliveryTotalWeight,
      deliveryCargoDimensions: delivery.deliveryCargoDimensions,
      deliveryGoodsDescription: delivery.deliveryGoodsDescription,
      hsCode: delivery.hsCode,
      deliveryShippingMethod: delivery.deliveryShippingMethod ?? "",
      deliverySpecialInstructions: delivery.specialInstructions,
      deliveryStatus: delivery.deliveryStatus.wireValue,
      deliveryAddressId: delivery.addressId,
      deliveryCurrentAddressId: delivery.currentAddressId,
      deliveryFee: delivery.deliveryFee,
      deliveryInvoiceRef: delivery.deliveryInvoiceRef,
      deliveryProviderId: delivery.deliveryProviderId,
      deliveryBrokerId: delivery.deliveryBrokerId,
      deliverySourceType: delivery.deliverySourceType,
      deliverySourceId: delivery.deliverySourceId,
    );
  }

  factory DeliveryData.fromJson(Map<String, dynamic> json) {
    return DeliveryData(
      idDelivery: (json['id_delivery'] as num?)?.toInt() ?? 0,
      recipientPerson:
          ((json['recipient_person_id'] ?? json['recipient_person']) as num?)
                  ?.toInt() ??
              0,
      recipientProvider: ((json['recipient_provider_id'] ??
                  json['recipient_provider']) as num?)
              ?.toInt() ??
          0,
      deliveryPackageCount: (json['delivery_package_count'] as num?)?.toInt(),
      deliveryTotalWeight: _readDecimal(json['delivery_total_weight']),
      deliveryCargoDimensions: json['delivery_cargo_dimensions'] as String?,
      deliveryGoodsDescription: json['delivery_goods_description'] as String?,
      hsCode: json['hs_code'] as String?,
      deliveryMerchantName: json['delivery_merchant_name'] as String?,
      deliveryShippingMethod:
          json['delivery_shipping_method'] as String? ?? 'standard',
      deliverySpecialInstructions:
          json['delivery_special_instructions'] as String?,
      deliveryStatus: json['delivery_status'] as String? ?? 'pending',
      deliveryAddressId:
          ((json['address_id'] ?? json['delivery_address_id']) as num?)
              ?.toInt(),
      deliveryCurrentAddressId: ((json['current_address_id'] ??
              json['delivery_current_address_id']) as num?)
          ?.toInt(),
      deliveryFee: _readDecimal(json['delivery_fee']),
      deliveryInvoiceRef:
          ((json['invoice_id'] ?? json['delivery_invoice_ref']) as num?)
              ?.toInt(),
      deliveryProviderId:
          ((json['delivery_provider_id'] ?? json['delivery_provider']) as num?)
              ?.toInt(),
      deliveryBrokerId: (json['delivery_broker_id'] as num?)?.toInt(),
      deliverySourceType: json['delivery_source_type'] as String?,
      deliverySourceId: (json['delivery_source_id'] as num?)?.toInt(),
    );
  }

  DeliveryData copyWith({
    int? idDelivery,
    int? recipientPerson,
    int? recipientProvider,
    int? deliveryPackageCount,
    Decimal? deliveryTotalWeight,
    String? deliveryCargoDimensions,
    String? deliveryGoodsDescription,
    String? hsCode,
    String? deliveryMerchantName,
    String? deliveryShippingMethod,
    String? deliverySpecialInstructions,
    String? deliveryStatus,
    int? deliveryAddressId,
    int? deliveryCurrentAddressId,
    Decimal? deliveryFee,
    int? deliveryInvoiceRef,
    int? deliveryProviderId,
    int? deliveryBrokerId,
    String? deliverySourceType,
    int? deliverySourceId,
  }) {
    return DeliveryData(
      idDelivery: idDelivery ?? this.idDelivery,
      recipientPerson: recipientPerson ?? this.recipientPerson,
      recipientProvider: recipientProvider ?? this.recipientProvider,
      deliveryPackageCount: deliveryPackageCount ?? this.deliveryPackageCount,
      deliveryTotalWeight: deliveryTotalWeight ?? this.deliveryTotalWeight,
      deliveryCargoDimensions:
          deliveryCargoDimensions ?? this.deliveryCargoDimensions,
      deliveryGoodsDescription:
          deliveryGoodsDescription ?? this.deliveryGoodsDescription,
      hsCode: hsCode ?? this.hsCode,
      deliveryMerchantName: deliveryMerchantName ?? this.deliveryMerchantName,
      deliveryShippingMethod:
          deliveryShippingMethod ?? this.deliveryShippingMethod,
      deliverySpecialInstructions:
          deliverySpecialInstructions ?? this.deliverySpecialInstructions,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      deliveryAddressId: deliveryAddressId ?? this.deliveryAddressId,
      deliveryCurrentAddressId:
          deliveryCurrentAddressId ?? this.deliveryCurrentAddressId,
      deliveryFee: deliveryFee ?? this.deliveryFee,
      deliveryInvoiceRef: deliveryInvoiceRef ?? this.deliveryInvoiceRef,
      deliveryProviderId: deliveryProviderId ?? this.deliveryProviderId,
      deliveryBrokerId: deliveryBrokerId ?? this.deliveryBrokerId,
      deliverySourceType: deliverySourceType ?? this.deliverySourceType,
      deliverySourceId: deliverySourceId ?? this.deliverySourceId,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id_delivery': idDelivery,
      'recipient_person': recipientPerson,
      'recipient_provider': recipientProvider,
      if (deliveryPackageCount != null)
        'delivery_package_count': deliveryPackageCount,
      if (deliveryTotalWeight != null)
        'delivery_total_weight': _decimalToWire(deliveryTotalWeight!),
      if (deliveryCargoDimensions != null)
        'delivery_cargo_dimensions': deliveryCargoDimensions,
      if (deliveryGoodsDescription != null)
        'delivery_goods_description': deliveryGoodsDescription,
      if (hsCode != null) 'hs_code': hsCode,
      if (deliveryMerchantName != null)
        'delivery_merchant_name': deliveryMerchantName,
      'delivery_shipping_method': deliveryShippingMethod,
      if (deliverySpecialInstructions != null)
        'delivery_special_instructions': deliverySpecialInstructions,
      'delivery_status': deliveryStatus,
      if (deliveryAddressId != null) 'delivery_address_id': deliveryAddressId,
      if (deliveryCurrentAddressId != null)
        'delivery_current_address_id': deliveryCurrentAddressId,
      if (deliveryFee != null) 'delivery_fee': _decimalToWire(deliveryFee!),
      if (deliveryInvoiceRef != null)
        'delivery_invoice_ref': deliveryInvoiceRef,
      if (deliveryProviderId != null)
        'delivery_provider_id': deliveryProviderId,
      if (deliveryBrokerId != null) 'delivery_broker_id': deliveryBrokerId,
      if (deliverySourceType != null)
        'delivery_source_type': deliverySourceType,
      if (deliverySourceId != null) 'delivery_source_id': deliverySourceId,
    };
  }
}
