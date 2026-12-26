// delivery_change_notifier.dart
//
// DeliveryChangeNotifier — single owner of the delivery list, its
// cache, and its in-flight fetch queue.
//
// Talks only to the abstract `DeliveryService`. No cast, no impl
// reference. Whatever the locator registers is a DeliveryService.
//
// Mutations apply the returned row locally. Transitions additionally
// reconcile the current list in the background, because a transition
// can cascade on the server (order advancement, inventory, sibling
// deliveries). Metadata edits touch one row and skip the reconcile.
//
// Filtering contract
// ------------------
// The server's /delivery list endpoint requires at least one filter
// (provider_id / source_id / carrier_id / status) and rejects any
// request that carries none of them. This notifier therefore never
// issues an unfiltered fetch — every entry point (fetchDeliveries,
// fetchFirstPage, refreshDeliveries, clearFilters, the by-* helpers,
// reconcile) either passes a filter explicitly or bails out.

import 'dart:async';

import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:verdelia_core/business/Delivery.dart';
import 'package:verdelia_core/business/DeliveryBroker.dart';
import 'package:verdelia_core/business/services/DeliveryService.dart';
import 'package:locator/locator.dart';
import 'package:collection/collection.dart';

// ============================================================================
// STATE
// ============================================================================

class DeliveryState {
  final List<Delivery> deliveries = [];
  final List<Delivery> searchResults = [];
  int currentPage = 0;
  bool isLoading = false;
  bool hasMore = true;
  String? lastError;
  String searchQuery = '';
  int providerId = 0;
  int orderId = 0;
  int brokerId = 0;
  int carrierId = 0;
  int itemsPerPage = 10;

  void reset() {
    deliveries.clear();
    searchResults.clear();
    currentPage = 0;
    isLoading = false;
    hasMore = true;
    lastError = null;
    searchQuery = '';
    providerId = 0;
    orderId = 0;
    brokerId = 0;
    carrierId = 0;
  }

  void resetPagination() {
    currentPage = 0;
    hasMore = true;
    deliveries.clear();
  }

  void setLoading(bool v) => isLoading = v;
  void setError(String? v) => lastError = v;
  void clearError() => lastError = null;
  void setSearchQuery(String q) => searchQuery = q;

  /// True when at least one server-side filter is set. The router's
  /// /delivery list endpoint requires one — see the file header.
  bool get hasServerFilter => providerId > 0 || orderId > 0 || carrierId > 0;
}

// ============================================================================
// BROKER STATE
// ============================================================================

/// State for the broker list. Kept separate from [DeliveryState]
/// because brokers have a different lifecycle — they're a catalogue
/// the app reads from, not a list the app mutates. Loading flags and
/// pagination are independent of the delivery list's.
class BrokerState {
  final List<DeliveryBroker> brokers = [];
  bool isLoading = false;
  bool hasMore = true;
  int currentPage = 0;
  int itemsPerPage = 100;
  String? lastError;
  bool verifiedOnly = false;

  void reset() {
    brokers.clear();
    isLoading = false;
    hasMore = true;
    currentPage = 0;
    lastError = null;
    verifiedOnly = false;
  }

  void setLoading(bool v) => isLoading = v;
  void setError(String? v) => lastError = v;
  void clearError() => lastError = null;
}

// ============================================================================
// FETCH — brokers
// ============================================================================

class BrokerFetch {
  final DeliveryService _service;
  final BrokerState _state;

  BrokerFetch({
    required DeliveryService service,
    required BrokerState state,
  })  : _service = service,
        _state = state;

  Future<void> fetchBrokers({
    bool verifiedOnly = false,
    bool reset = false,
  }) async {
    if (_state.isLoading) return;

    if (reset ||
        _state.verifiedOnly != verifiedOnly ||
        _state.currentPage == 0) {
      _state.verifiedOnly = verifiedOnly;
      if (reset) {
        _state.currentPage = 0;
        _state.brokers.clear();
        _state.hasMore = true;
      }
    }

    _state.setLoading(true);
    _state.clearError();

    try {
      final offset = _state.currentPage * _state.itemsPerPage;
      final fetched = await _service.getAllDeliveryBrokers(
        offset: offset,
        limit: _state.itemsPerPage,
        verifiedOnly: verifiedOnly,
      );

      if (fetched.isEmpty) {
        _state.hasMore = false;
      } else {
        if (_state.currentPage == 0) _state.brokers.clear();
        final seen = _state.brokers.map((b) => b.id).toSet();
        for (final b in fetched) {
          if (!seen.contains(b.id)) _state.brokers.add(b);
        }
        _state.currentPage++;
        _state.hasMore = fetched.length == _state.itemsPerPage;
      }
    } catch (e) {
      _state.setError('Error fetching brokers: $e');
    } finally {
      _state.setLoading(false);
    }
  }

  DeliveryBroker? findById(int id) {
    for (final b in _state.brokers) {
      if (b.id == id) return b;
    }
    return null;
  }
}

// ============================================================================
// CACHE
// ============================================================================

class DeliveryCache {
  final Map<int, Delivery> _deliveryCache = {};
  final Map<String, List<Delivery>> _listCache = {};
  bool _enabled = true;

  bool get isEnabled => _enabled;
  void enable(bool v) => _enabled = v;

  void cacheDelivery(Delivery d) {
    if (!_enabled) return;
    _deliveryCache[d.idDelivery] = d;
  }

  Delivery? getDelivery(int id) => _deliveryCache[id];

  void cacheDeliveries(String key, List<Delivery> list) {
    if (!_enabled) return;
    _listCache[key] = list;
    for (final d in list) {
      cacheDelivery(d);
    }
  }

  List<Delivery>? getDeliveries(String key) => _listCache[key];

  void invalidateDelivery(int id) => _deliveryCache.remove(id);
  void clearAll() {
    _deliveryCache.clear();
    _listCache.clear();
  }

  int get deliveryCacheSize => _deliveryCache.length;
  int get listCacheSize => _listCache.length;
}

// ============================================================================
// FETCH — reads
// ============================================================================

class DeliveryFetch {
  final DeliveryService _service;
  final DeliveryCache _cache;
  final DeliveryState _state;

  DeliveryFetch({
    required DeliveryService service,
    required DeliveryCache cache,
    required DeliveryState state,
  })  : _service = service,
        _cache = cache,
        _state = state;

  Future<void> fetchDeliveries({
    int providerId = 0,
    int orderId = 0,
    int brokerId = 0,
    int carrierId = 0,
    String query = '',
    bool reset = false,
  }) async {
    if (_state.isLoading) return;

    final paramsChanged = reset ||
        _state.providerId != providerId ||
        _state.orderId != orderId ||
        _state.brokerId != brokerId ||
        _state.carrierId != carrierId ||
        _state.searchQuery != query;

    if (paramsChanged) {
      _state.providerId = providerId;
      _state.orderId = orderId;
      _state.brokerId = brokerId;
      _state.carrierId = carrierId;
      _state.searchQuery = query;
      _state.resetPagination();
    }

    // Guard: the router rejects any /delivery request with no filter.
    // Bail before touching the network so we never emit the 400.
    if (!_state.hasServerFilter) {
      _state.setError(
        'No server-side filter set — the /delivery list endpoint '
        'requires one of provider / order / carrier.',
      );
      _state.deliveries.clear();
      _state.hasMore = false;
      return;
    }

    final cacheKey =
        'deliveries_${providerId}_${orderId}_${brokerId}_${carrierId}_$query';

    if (query.isEmpty && !reset && _state.currentPage == 0) {
      final cached = _cache.getDeliveries(cacheKey);
      if (cached != null && cached.isNotEmpty) {
        _state.deliveries
          ..clear()
          ..addAll(cached);
        _state.currentPage = 1;
        _state.hasMore = cached.length >= _state.itemsPerPage;
        _state.clearError();
        return;
      }
    }

    _state.setLoading(true);
    _state.clearError();

    try {
      final offset = _state.currentPage * _state.itemsPerPage;
      final fetched = await _service.getAllDeliveries(
        offset,
        _state.itemsPerPage,
        providerId: providerId,
        orderId: orderId,
        brokerId: brokerId,
        carrierId: carrierId,
      );

      if (fetched.isEmpty) {
        _state.hasMore = false;
      } else {
        if (_state.currentPage == 0) _state.deliveries.clear();
        _state.deliveries.addAll(fetched);
        _state.currentPage++;
        _state.hasMore = fetched.length == _state.itemsPerPage;
        _cache.cacheDeliveries(cacheKey, fetched);
      }
    } catch (e) {
      _state.setError('Error fetching deliveries: $e');
    } finally {
      _state.setLoading(false);
    }
  }

  Future<Delivery?> getById(int id, {bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = _cache.getDelivery(id);
      if (cached != null) return cached;
    }
    try {
      final d = await _service.getDelivery(id.toString());
      if (d != null) _cache.cacheDelivery(d);
      return d;
    } catch (e) {
      _state.setError('Error fetching delivery: $e');
      return null;
    }
  }

  Delivery? getByIdSync(int id) => _cache.getDelivery(id);
}

// ============================================================================
// NOTIFIER
// ============================================================================

class DeliveryChangeNotifier extends ChangeNotifier {
  final DeliveryService _service;

  bool _fetchInProgress = false;
  bool _brokerFetchInProgress = false;

  late final DeliveryState _state;
  late final DeliveryCache _cache;
  late final DeliveryFetch _fetch;

  late final BrokerState _brokerState;
  late final BrokerFetch _brokerFetch;

  DeliveryChangeNotifier({
    DeliveryService? service,
  }) : _service = service ?? AppLocator.get<DeliveryService>() {
    _state = DeliveryState();
    _cache = DeliveryCache();
    _fetch = DeliveryFetch(service: _service, cache: _cache, state: _state);

    _brokerState = BrokerState();
    _brokerFetch = BrokerFetch(service: _service, state: _brokerState);
  }

  void _notify() {
    if (!_state.isLoading && hasListeners) notifyListeners();
  }

  // ── Getters ────────────────────────────────────────────────────

  List<Delivery> get deliveries => _state.deliveries;
  List<Delivery> get searchResults => _state.searchResults;
  bool get isLoading => _state.isLoading;
  bool get hasMore => _state.hasMore;
  int get currentPage => _state.currentPage;
  String? get lastError => _state.lastError;
  String get searchQuery => _state.searchQuery;
  int get providerId => _state.providerId;
  int get currentProviderId => _state.providerId;
  int get orderId => _state.orderId;
  int get brokerId => _state.brokerId;

  int get carrierId => _state.carrierId;
  int get currentCarrierId => _state.carrierId;

  List<Delivery> get pendingDeliveries => _state.deliveries
      .where((d) => d.deliveryStatus.wireValue.toUpperCase() == 'PENDING')
      .toList();

  List<Delivery> get deliveredDeliveries => _state.deliveries
      .where((d) => d.deliveryStatus.wireValue.toUpperCase() == 'DELIVERED')
      .toList();

  Map<String, List<Delivery>> get groupedByStatus =>
      groupBy(_state.deliveries, (Delivery d) => d.deliveryStatus.wireValue);

  int get totalDeliveries => _state.deliveries.length;
  int get pendingCount => pendingDeliveries.length;
  int get deliveredCount => deliveredDeliveries.length;

  int get cancelledCount => _state.deliveries
      .where((d) => d.deliveryStatus.wireValue.toUpperCase() == 'CANCELLED')
      .length;

  /// Sum of `delivery_total_weight` across every loaded delivery, in
  /// [Decimal].
  ///
  /// `Delivery.delivery_total_weight` is `Decimal?` after the
  /// Delivery migration; `?? Decimal.zero` matches the old `?? 0`
  /// fallback.
  Decimal get totalWeight => _state.deliveries.fold(
        Decimal.zero,
        (sum, d) => sum + (d.deliveryTotalWeight ?? Decimal.zero),
      );

  int get totalPackages => _state.deliveries
      .fold(0, (sum, d) => sum + (d.deliveryPackageCount ?? 0));

  // ── Brokers ────────────────────────────────────────────────────

  List<DeliveryBroker> get brokers => _brokerState.brokers;
  bool get isBrokersLoading => _brokerState.isLoading;
  bool get hasMoreBrokers => _brokerState.hasMore;
  String? get brokerError => _brokerState.lastError;

  List<DeliveryBroker> get verifiedBrokers =>
      _brokerState.brokers.where((b) => b.verified).toList();

  DeliveryBroker? brokerById(int id) => _brokerFetch.findById(id);

  Future<void> fetchBrokers({
    bool verifiedOnly = false,
    bool reset = false,
  }) async {
    if (_brokerFetchInProgress) return;
    _brokerFetchInProgress = true;
    try {
      await _brokerFetch.fetchBrokers(
        verifiedOnly: verifiedOnly,
        reset: reset,
      );
      _notify();
    } finally {
      _brokerFetchInProgress = false;
    }
  }

  Future<void> setBrokerFilter({required bool verifiedOnly}) =>
      fetchBrokers(verifiedOnly: verifiedOnly, reset: true);

  Future<void> fetchNextBrokerPage() async {
    if (_brokerState.isLoading || !_brokerState.hasMore) return;
    await fetchBrokers(
      verifiedOnly: _brokerState.verifiedOnly,
    );
  }

  Future<void> refreshBrokers() =>
      fetchBrokers(verifiedOnly: _brokerState.verifiedOnly, reset: true);

  // ── Reconcile ──────────────────────────────────────────────────

  final Map<int, Future<void>> _pendingReconcile = {};

  /// Reconcile one delivery: refresh the row from the server and
  /// merge it in place. Shared with the screen's post-action refresh.
  ///
  /// Coalesces concurrent calls for the same id — the screen and a
  /// background reconcile triggered by `_op` won't double-fetch.
  Future<void> reconcileDelivery(int id) {
    final existing = _pendingReconcile[id];
    if (existing != null) return existing;

    final fut = _reconcileDeliveryInner(id);
    _pendingReconcile[id] = fut;
    fut.whenComplete(() {
      if (identical(_pendingReconcile[id], fut)) {
        _pendingReconcile.remove(id);
      }
    });
    return fut;
  }

  Future<void> _reconcileDeliveryInner(int id) async {
    try {
      final fresh = await _service.getDelivery(id.toString());
      if (fresh == null) return;
      _merge(fresh);
      _notify();
    } catch (e) {
      _state.setError('Reconcile failed for delivery $id: $e');
    }
  }

  // ── Filters ────────────────────────────────────────────────────

  Future<void> setFilters({
    int providerId = 0,
    int orderId = 0,
    int brokerId = 0,
    int carrierId = 0,
  }) {
    _state.providerId = providerId;
    _state.orderId = orderId;
    _state.brokerId = brokerId;
    _state.carrierId = carrierId;
    return fetchDeliveries(
      providerId: providerId,
      orderId: orderId,
      brokerId: brokerId,
      carrierId: carrierId,
      reset: true,
    );
  }

  /// Clear local filter state without issuing a request.
  ///
  /// The /delivery list endpoint rejects unfiltered requests, so a
  /// "clear and refetch" would 400. Screens that want fresh data after
  /// clearing should call [fetchDeliveries] with whatever filter they
  /// want to scope by.
  void clearFilters() {
    _state.providerId = 0;
    _state.orderId = 0;
    _state.brokerId = 0;
    _state.carrierId = 0;
    _state.resetPagination();
    _notify();
  }

  // ── Fetch ──────────────────────────────────────────────────────

  Future<void> fetchDeliveries({
    int providerId = 0,
    int orderId = 0,
    int brokerId = 0,
    int carrierId = 0,
    String query = '',
    bool reset = false,
  }) async {
    if (_fetchInProgress) return;
    _fetchInProgress = true;
    try {
      await _fetch.fetchDeliveries(
        providerId: providerId,
        orderId: orderId,
        brokerId: brokerId,
        carrierId: carrierId,
        query: query,
        reset: reset,
      );
      _notify();
    } finally {
      _fetchInProgress = false;
    }
  }

  Future<void> fetchDeliveriesByProvider(int pid) =>
      fetchDeliveries(providerId: pid, reset: true);

  Future<void> fetchDeliveriesByOrder(int oid) =>
      fetchDeliveries(orderId: oid, reset: true);

  Future<void> fetchDeliveriesByBroker(int bid) =>
      fetchDeliveries(brokerId: bid, reset: true);

  Future<void> fetchDeliveriesByCarrier(int cid) =>
      fetchDeliveries(carrierId: cid, reset: true);

  Future<void> fetchFirstPage() {
    if (!_state.hasServerFilter) return Future.value();
    return fetchDeliveries(
      providerId: _state.providerId,
      orderId: _state.orderId,
      brokerId: _state.brokerId,
      carrierId: _state.carrierId,
      query: _state.searchQuery,
      reset: true,
    );
  }

  Future<void> fetchNextPage() async {
    if (_state.isLoading || !_state.hasMore) return;
    if (!_state.hasServerFilter) return;
    await fetchDeliveries(
      providerId: _state.providerId,
      orderId: _state.orderId,
      brokerId: _state.brokerId,
      carrierId: _state.carrierId,
    );
  }

  Future<Delivery?> getDeliveryById(int id, {bool forceRefresh = false}) =>
      _fetch.getById(id, forceRefresh: forceRefresh);

  Delivery? getDeliveryByIdSync(int id) => _fetch.getByIdSync(id);

  // ── Search ─────────────────────────────────────────────────────

  Future<void> searchDeliveries(String query) async {
    _state.setSearchQuery(query);
    if (query.isEmpty) {
      _state.searchResults.clear();
      if (_state.hasServerFilter) {
        await fetchDeliveries(
          providerId: _state.providerId,
          orderId: _state.orderId,
          brokerId: _state.brokerId,
          carrierId: _state.carrierId,
          reset: true,
        );
      } else {
        _notify();
      }
      return;
    }

    final term = query.toLowerCase();
    _state.searchResults
      ..clear()
      ..addAll(_state.deliveries.where((d) =>
          d.idDelivery.toString().contains(term) ||
          (d.deliveryGoodsDescription?.toLowerCase().contains(term) ?? false) ||
          d.deliveryStatus.wireValue.toLowerCase().contains(term) ||
          (d.deliverySourceType?.toLowerCase().contains(term) ?? false)));
    _notify();
  }

  void clearSearch() {
    _state.searchQuery = '';
    _state.searchResults.clear();
    _notify();
  }

  // ── Create ─────────────────────────────────────────────────────

  Future<bool> createDelivery(Map<String, dynamic> deliveryData) async {
    if (_state.isLoading) return false;
    _state.setLoading(true);
    _state.clearError();
    try {
      final result = await _service.addDelivery(deliveryData);
      if (result == null) return false;

      _cache.cacheDelivery(result);
      _state.deliveries.insert(0, result);
      if (_state.searchQuery.isNotEmpty) {
        _state.searchResults.insert(0, result);
      }
      _notify();
      return true;
    } catch (e) {
      _state.setError('Error creating delivery: $e');
      return false;
    } finally {
      _state.setLoading(false);
    }
  }

  // ============================================================
  // OPS
  // ============================================================

  Future<bool> _op(
    Future<Delivery?> Function() call, {
    bool reconcile = false,
    bool reconcileList = false,
  }) async {
    if (_state.isLoading) return false;
    _state.setLoading(true);
    _state.clearError();
    try {
      final result = await call();
      if (result == null) return false;

      _merge(result);
      _notify();

      if (reconcile) await reconcileDelivery(result.idDelivery);
      if (reconcileList) await _reconcile();
      return true;
    } catch (e) {
      _state.setError('Delivery op failed: $e');
      return false;
    } finally {
      _state.setLoading(false);
    }
  }

  void _merge(Delivery d) {
    _cache.cacheDelivery(d);
    final i = _state.deliveries.indexWhere((x) => x.idDelivery == d.idDelivery);
    if (i != -1) _state.deliveries[i] = d;
    final si =
        _state.searchResults.indexWhere((x) => x.idDelivery == d.idDelivery);
    if (si != -1) _state.searchResults[si] = d;
  }

  Future<void> _reconcile() async {
    if (!_state.hasServerFilter) return;
    try {
      await fetchDeliveries(
        providerId: _state.providerId,
        orderId: _state.orderId,
        brokerId: _state.brokerId,
        carrierId: _state.carrierId,
        reset: true,
      );
    } catch (_) {}
  }

  // ── Transitions (reconcile after) ──────────────────────────────

  Future<bool> acceptDelivery(int id, {Map<String, dynamic>? body}) => _op(
        () => _service.acceptDelivery(id, body: body),
        reconcile: true,
        reconcileList: true,
      );

  Future<bool> confirmDelivery(int id, {Map<String, dynamic>? body}) =>
      _op(() => _service.confirmDelivery(id, body: body), reconcile: true);

  Future<bool> shipDelivery(int id, {Map<String, dynamic>? body}) =>
      _op(() => _service.shipDelivery(id, body: body), reconcile: true);

  Future<bool> markInTransit(int id, {Map<String, dynamic>? body}) =>
      _op(() => _service.markInTransit(id, body: body), reconcile: true);

  Future<bool> markOutForDelivery(int id, {Map<String, dynamic>? body}) =>
      _op(() => _service.markOutForDelivery(id, body: body), reconcile: true);

  Future<bool> deliverDelivery(
    int id, {
    bool? proofCaptured,
    Map<String, dynamic>? body,
  }) =>
      _op(
        () => _service.deliverDelivery(
          id,
          proofCaptured: proofCaptured,
          body: body,
        ),
        reconcile: true,
      );

  Future<bool> cancelDelivery(
    int id, {
    String? reason,
    Map<String, dynamic>? body,
  }) =>
      _op(
        () => _service.cancelDelivery(id, reason: reason, body: body),
        reconcile: true,
      );

  String buildCarrierAcceptancePayload(Delivery d) {
    final params = <String, String>{
      'v': '1',
      'id': d.idDelivery.toString(),
      if (d.deliveryProviderId != null)
        'provider': d.deliveryProviderId!.toString(),
      if (d.deliveryPackageCount != null)
        'packages': d.deliveryPackageCount!.toString(),
      if (d.deliveryTotalWeight != null)
        'weight': d.deliveryTotalWeight!.toString(),
      if (d.deliveryFee != null) 'fee': d.deliveryFee!.toString(),
      if (d.deliveryShippingMethod != null) 'method': d.deliveryShippingMethod!,
    };
    return Uri(
      scheme: 'verdelia',
      host: 'delivery',
      path: '/accept',
      queryParameters: params,
    ).toString();
  }

  /// Parse a `verdelia://delivery/accept?...` URI back into the
  /// delivery id, or null if the payload isn't a carrier-acceptance
  /// QR.
  ///
  /// Inverse of [buildCarrierAcceptancePayload]. Tolerant of query
  /// params in any order and of extra params the receiving side
  /// doesn't know about — only the scheme, host, path, and `id`
  /// matter.
  int? parseCarrierAcceptancePayload(String raw) {
    if (raw.isEmpty) return null;
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    if (uri.scheme != 'verdelia') return null;
    if (uri.host != 'delivery') return null;
    if (uri.path != '/accept') return null;
    return int.tryParse(uri.queryParameters['id'] ?? '');
  }

  Future<bool> failDelivery(
    int id, {
    bool? failureReported,
    String? reason,
    Map<String, dynamic>? body,
  }) =>
      _op(
        () => _service.failDelivery(
          id,
          failureReported: failureReported,
          reason: reason,
          body: body,
        ),
        reconcile: true,
      );

  Future<bool> returnDelivery(
    int id, {
    bool? returnConfirmed,
    Map<String, dynamic>? body,
  }) =>
      _op(
        () => _service.returnDelivery(
          id,
          returnConfirmed: returnConfirmed,
          body: body,
        ),
        reconcile: true,
      );

  Future<bool> refundDelivery(
    int id, {
    bool? refundCompleted,
    Map<String, dynamic>? body,
  }) =>
      _op(
        () => _service.refundDelivery(
          id,
          refundCompleted: refundCompleted,
          body: body,
        ),
        reconcile: true,
      );

  // ── Metadata (no reconcile) ────────────────────────────────────

  Future<bool> updateDetails(int id, {Map<String, dynamic>? body}) =>
      _op(() => _service.updateDetails(id, body: body));

  Future<bool> recordTrackingPing(int id, int addressId) =>
      _op(() => _service.recordTrackingPing(id, addressId));

  Future<bool> rerouteDelivery(int id, int addressId) =>
      _op(() => _service.rerouteDelivery(id, addressId));

  Future<bool> assignCarrier(int id, {required int? carrierId}) => _op(
        () => _service.assignCarrier(id, carrierId: carrierId),
        reconcile: true,
        reconcileList: true,
      );

  // ── Archive (remove locally) ───────────────────────────────────

  Future<bool> archiveDelivery(int id) async {
    if (_state.isLoading) return false;
    _state.setLoading(true);
    _state.clearError();
    try {
      final result = await _service.archiveDelivery(id);
      if (result == null) return false;
      _cache.invalidateDelivery(id);
      _state.deliveries.removeWhere((d) => d.idDelivery == id);
      _state.searchResults.removeWhere((d) => d.idDelivery == id);
      _notify();
      return true;
    } catch (e) {
      _state.setError('Archive failed: $e');
      return false;
    } finally {
      _state.setLoading(false);
    }
  }

  Future<List<String>?> nextStates(int id) => _service.nextStates(id);

  /// Build the `verdelia://delivery/accept?...` URI embedded in the
  /// carrier-acceptance QR. Delegates to the free function so the
  /// URI shape lives in one place (`DeliveryTransitionSheet.dart`).
  String buildCarrierAcceptanceQr(Delivery d) => carrierAcceptancePayload(d);

  /// Parse a `verdelia://delivery/accept?...` URI back into the
  /// delivery id, or null if it isn't a carrier-acceptance QR.
  /// Delegates to the free function in `DeliveryTransitionSheet.dart`.
  int? parseCarrierAcceptanceQr(String raw) =>
      parseCarrierAcceptancePayload(raw);
  // ── Bulk ───────────────────────────────────────────────────────

  Future<({int ok, List<int> failed})> bulkRun(
    Future<Delivery?> Function(int id) call,
    List<int> ids,
  ) async {
    if (_state.isLoading || ids.isEmpty) {
      return (ok: 0, failed: List<int>.from(ids));
    }
    _state.setLoading(true);
    _state.clearError();
    var ok = 0;
    final failed = <int>[];
    try {
      for (final id in ids) {
        try {
          final result = await call(id);
          if (result == null) {
            failed.add(id);
            continue;
          }
          _merge(result);
          ok++;
        } catch (_) {
          failed.add(id);
        }
      }
      _notify();
      if (ok > 0) unawaited(_reconcile());
      return (ok: ok, failed: failed);
    } finally {
      _state.setLoading(false);
    }
  }

  Future<({int ok, List<int> failed})> bulkCancel(List<int> ids) =>
      bulkRun((id) => _service.cancelDelivery(id), ids);

  Future<({int ok, List<int> failed})> bulkDeliver(List<int> ids) =>
      bulkRun((id) => _service.deliverDelivery(id, proofCaptured: true), ids);

  Future<({int ok, List<int> failed})> bulkFail(List<int> ids) =>
      bulkRun((id) => _service.failDelivery(id, failureReported: true), ids);

  // ── Status helpers ─────────────────────────────────────────────

  List<Delivery> getDeliveriesByStatus(String status) {
    final source = _state.searchQuery.isNotEmpty
        ? _state.searchResults
        : _state.deliveries;
    if (status.toUpperCase() == 'ALL' || status.isEmpty) return source;
    return source
        .where((d) =>
            d.deliveryStatus.wireValue.toUpperCase() == status.toUpperCase())
        .toList();
  }

  void clearDeliveries() {
    _state.reset();
    _cache.clearAll();
    _brokerState.reset();
    _notify();
  }

  Future<void> refreshDeliveries() async {
    if (!_state.hasServerFilter) return;
    await fetchDeliveries(
      providerId: _state.providerId,
      orderId: _state.orderId,
      brokerId: _state.brokerId,
      carrierId: _state.carrierId,
      reset: true,
    );
    if (_state.searchQuery.isNotEmpty) {
      await searchDeliveries(_state.searchQuery);
    }
  }

  Future<void> refreshDelivery(int id) =>
      getDeliveryById(id, forceRefresh: true);

  // ── Cache ──────────────────────────────────────────────────────

  void enableCaching(bool enable) {
    _cache.enable(enable);
    _notify();
  }

  void invalidateDeliveryCache({int? deliveryId}) {
    if (deliveryId != null) {
      _cache.invalidateDelivery(deliveryId);
    } else {
      _cache.clearAll();
    }
    _notify();
  }

  void reset() {
    _state.reset();
    _cache.clearAll();
    _brokerState.reset();
    _notify();
  }

  Map<String, int> getCacheStats() => {
        'deliveryCache': _cache.deliveryCacheSize,
        'listCache': _cache.listCacheSize,
        'brokerCount': _brokerState.brokers.length,
      };
}

String carrierAcceptancePayload(Delivery d) {
  final params = <String, String>{
    'v': '1',
    'id': d.idDelivery.toString(),
    if (d.deliveryProviderId != null)
      'provider': d.deliveryProviderId!.toString(),
    if (d.deliveryPackageCount != null)
      'packages': d.deliveryPackageCount!.toString(),
    if (d.deliveryTotalWeight != null)
      'weight': d.deliveryTotalWeight!.toString(),
    if (d.deliveryFee != null) 'fee': d.deliveryFee!.toString(),
    if (d.deliveryShippingMethod != null) 'method': d.deliveryShippingMethod!,
  };
  return Uri(
    scheme: 'verdelia',
    host: 'delivery',
    path: '/accept',
    queryParameters: params,
  ).toString();
}
