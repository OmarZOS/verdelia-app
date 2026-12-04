// delivery_provider.dart
import 'package:decimal/decimal.dart';

/// One delivery provider, as embedded in a delivery payload.
///
/// The wire emits `delivery_provider` as a nested object. It's the
/// minimal id-bundle version of the full `Supplier` model — no name,
/// no address, no contact. Everything except [idProductProvider] is
/// nullable, because the payload varies per endpoint.
///
/// `verified_provider` is tri-state on the wire: `null` (unknown),
/// `0` (unverified), `1` (verified). Keeping it as `bool?` preserves
/// the distinction — `null` means "the payload didn't say," not "not
/// verified."
class DeliveryProvider {
  final int idProductProvider;
  final int? userId;
  final int? orgId;
  final int? walletId;
  final int? detailsId;
  final int? typeId;
  final int? locationId;
  final bool? verified;

  const DeliveryProvider({
    required this.idProductProvider,
    this.userId,
    this.orgId,
    this.walletId,
    this.detailsId,
    this.typeId,
    this.locationId,
    this.verified,
  });

  factory DeliveryProvider.fromJson(Map<String, dynamic> json) {
    final rawVerified = json['verified_provider'];
    final verified = rawVerified == null
        ? null
        : rawVerified is bool
            ? rawVerified
            : rawVerified is num
                ? rawVerified != 0
                : null;

    return DeliveryProvider(
      idProductProvider: _asInt(json['id_product_provider']) ?? 0,
      userId: _asInt(json['product_provider_user_id']),
      orgId: _asInt(json['product_provider_org_id']),
      walletId: _asInt(json['product_provider_wallet_id']),
      detailsId: _asInt(json['product_provider_details_id']),
      typeId: _asInt(json['product_provider_type_id']),
      locationId: _asInt(json['product_provider_location_id']),
      verified: verified,
    );
  }

  Map<String, dynamic> toJson() => {
        'id_product_provider': idProductProvider,
        if (userId != null) 'product_provider_user_id': userId,
        if (orgId != null) 'product_provider_org_id': orgId,
        if (walletId != null) 'product_provider_wallet_id': walletId,
        if (detailsId != null) 'product_provider_details_id': detailsId,
        if (typeId != null) 'product_provider_type_id': typeId,
        if (locationId != null) 'product_provider_location_id': locationId,
        if (verified != null) 'verified_provider': verified! ? 1 : 0,
      };

  String get displayName => 'Provider #$idProductProvider';

  static int? _asInt(dynamic v) {
    if (v == null) return null;
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }
}
