// delivery_broker.dart
import 'dart:convert';

import 'package:decimal/decimal.dart';

/// One delivery broker as embedded in a delivery payload.
///
/// The wire emits `delivery_broker` as a nested object. Almost all
/// fields are optional — a broker can be referenced by id alone, with
/// just a name, or fully populated. The class mirrors that shape so a
/// consumer that only has the id (from a list endpoint) still gets a
/// usable object.
///
/// `delivery_broker_price_matrix` arrives as a JSON-encoded *string*
/// on the wire, not a nested object. It's parsed lazily via
/// [priceMatrix] so a malformed matrix can't crash the parse of the
/// rest of the broker.
class DeliveryBroker {
  final int idDeliveryBroker;
  final String? brokerName;
  final String? brokerLabel;
  final String? logoUrl;
  final String? imageUrl;
  final int? walletId;
  final bool verified;

  /// Raw JSON string from the wire. Use [priceMatrix] for the parsed
  /// map; this field is kept so a round-trip through [toJson] doesn't
  /// lose data the model doesn't understand yet.
  final String? priceMatrixRaw;

  const DeliveryBroker({
    required this.idDeliveryBroker,
    this.brokerName,
    this.brokerLabel,
    this.logoUrl,
    this.imageUrl,
    this.walletId,
    this.verified = false,
    this.priceMatrixRaw,
  });

  factory DeliveryBroker.fromJson(Map<String, dynamic> json) {
    final rawVerified = json['verified_delivery_broker'];
    final verified = rawVerified is bool
        ? rawVerified
        : rawVerified is num
            ? rawVerified != 0
            : false;

    return DeliveryBroker(
      idDeliveryBroker: _asInt(json['id_delivery_broker']) ?? 0,
      brokerName: json['delivery_broker_name'] as String?,
      brokerLabel: json['delivery_broker_label'] as String?,
      logoUrl: json['delivery_broker_logo_url'] as String?,
      imageUrl: json['delivery_broker_image_url'] as String?,
      walletId: _asInt(json['delivery_broker_wallet_id']),
      verified: verified,
      priceMatrixRaw: json['delivery_broker_price_matrix'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id_delivery_broker': idDeliveryBroker,
        if (brokerName != null) 'delivery_broker_name': brokerName,
        if (brokerLabel != null) 'delivery_broker_label': brokerLabel,
        if (logoUrl != null) 'delivery_broker_logo_url': logoUrl,
        if (imageUrl != null) 'delivery_broker_image_url': imageUrl,
        if (walletId != null) 'delivery_broker_wallet_id': walletId,
        'verified_delivery_broker': verified ? 1 : 0,
        if (priceMatrixRaw != null)
          'delivery_broker_price_matrix': priceMatrixRaw,
      };

  /// Parsed `delivery_broker_price_matrix`. Returns `null` when the
  /// raw string is absent, empty, or not valid JSON — the caller gets
  /// a clean null rather than an exception.
  ///
  /// Expected shape (from the sample payload):
  /// ```json
  /// {
  ///   "home":     { "base": 400, "per_kg_over_5": 50 },
  ///   "stopdesk": { "base": 250, "per_kg_over_5": 30 },
  ///   "regions":  { "north_center": 1.0, "north_east": 1.1, ... }
  /// }
  /// ```
  Map<String, dynamic>? get priceMatrix {
    final raw = priceMatrixRaw;
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Base home-delivery price from the price matrix, when present.
  Decimal? get homeBasePrice => _matrixPrice('home', 'base');

  /// Base stop-desk (pickup point) price from the price matrix.
  Decimal? get stopDeskBasePrice => _matrixPrice('stopdesk', 'base');

  Decimal? _matrixPrice(String tier, String key) {
    final matrix = priceMatrix;
    if (matrix == null) return null;
    final tierMap = matrix[tier];
    if (tierMap is! Map) return null;
    final raw = tierMap[key];
    if (raw is num) return Decimal.tryParse(raw.toString());
    if (raw is String) return Decimal.tryParse(raw);
    return null;
  }

  /// Display name falls back to the label, then a generic placeholder.
  String get displayName {
    if (brokerName != null && brokerName!.trim().isNotEmpty) {
      return brokerName!;
    }
    if (brokerLabel != null && brokerLabel!.trim().isNotEmpty) {
      return brokerLabel!;
    }
    return 'Broker #$idDeliveryBroker';
  }

  static int? _asInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }
}
