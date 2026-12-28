import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../../models/entitlement.dart';
import 'billing_service.dart';

/// Google Play Billing implementation backed by `in_app_purchase`.
class PlayBillingService implements BillingService {
  PlayBillingService({
    InAppPurchase? iap,
    this.restoreSettleTime = const Duration(milliseconds: 400),
  }) : _iap = iap ?? InAppPurchase.instance;

  final InAppPurchase _iap;

  /// Time given to the plugin to deliver restored purchases on the stream
  /// after `restorePurchases()` completes.
  final Duration restoreSettleTime;

  final StreamController<BillingEvent> _events = StreamController<BillingEvent>.broadcast();
  StreamSubscription<List<PurchaseDetails>>? _subscription;
  final Map<String, ProductDetails> _productDetails = {};
  final Map<String, PurchaseDetails> _rawPurchases = {};

  bool _available = false;
  bool _initialized = false;
  bool _collectingRestore = false;
  List<StorePurchase> _restoreBuffer = [];

  @override
  bool get isAvailable => _available;

  @override
  Stream<BillingEvent> get events => _events.stream;

  @override
  Future<bool> init() async {
    if (_initialized) return _available;
    _initialized = true;
    try {
      _available = await _iap.isAvailable();
    } catch (error) {
      debugPrint('ArrowEscape: billing availability check failed ($error)');
      _available = false;
    }
    // Always listen: pending purchases can complete while the app is closed
    // and are delivered as soon as the billing client connects.
    _subscription = _iap.purchaseStream.listen(
      _onPurchaseUpdates,
      onError: (Object error) {
        if (!_events.isClosed) {
          _events.add(BillingEvent(type: BillingEventType.error, message: '$error'));
        }
      },
    );
    return _available;
  }

  String _keyFor(PurchaseDetails details) => details.purchaseID ?? details.productID;

  StorePurchase _normalize(PurchaseDetails details) {
    DateTime? purchaseTime;
    final rawDate = details.transactionDate;
    if (rawDate != null) {
      final ms = int.tryParse(rawDate);
      if (ms != null) purchaseTime = DateTime.fromMillisecondsSinceEpoch(ms);
    }
    return StorePurchase(
      productId: details.productID,
      purchaseId: details.purchaseID ?? details.productID,
      verificationData: details.verificationData.serverVerificationData,
      localVerificationData: details.verificationData.localVerificationData,
      purchaseTime: purchaseTime,
      pending: details.status == PurchaseStatus.pending,
      storeStatus: details.status.name,
    );
  }

  void _onPurchaseUpdates(List<PurchaseDetails> updates) {
    for (final details in updates) {
      final raw = _normalize(details);
      switch (details.status) {
        case PurchaseStatus.purchased:
          _rawPurchases[_keyFor(details)] = details;
          _rawPurchases[details.productID] = details;
          if (!_events.isClosed) {
            _events.add(BillingEvent(type: BillingEventType.purchaseCandidate, purchase: raw));
          }
        case PurchaseStatus.restored:
          _rawPurchases[_keyFor(details)] = details;
          _rawPurchases[details.productID] = details;
          if (_collectingRestore) {
            // Avoid duplicates when Play returns the same purchase twice.
            if (!_restoreBuffer.any((p) => p.purchaseId == raw.purchaseId && p.productId == raw.productId)) {
              _restoreBuffer.add(raw);
            }
          } else if (!_events.isClosed) {
            _events.add(BillingEvent(type: BillingEventType.purchaseCandidate, purchase: raw));
          }
        case PurchaseStatus.pending:
          if (!_events.isClosed) {
            _events.add(BillingEvent(
              type: BillingEventType.pending,
              plan: PremiumPlanX.fromProductId(details.productID),
              purchase: raw,
            ));
          }
        case PurchaseStatus.canceled:
          if (!_events.isClosed) {
            _events.add(BillingEvent(
              type: BillingEventType.canceled,
              plan: PremiumPlanX.fromProductId(details.productID),
            ));
          }
        case PurchaseStatus.error:
          if (!_events.isClosed) {
            _events.add(BillingEvent(
              type: BillingEventType.error,
              plan: PremiumPlanX.fromProductId(details.productID),
              message: details.error?.message ?? 'Purchase failed',
            ));
          }
      }
    }
  }

  ProductDetails? _detailsFor(PremiumPlan plan) {
    final direct = _productDetails[plan.productId];
    if (direct != null) return direct;
    for (final details in _productDetails.values) {
      if (details.id == plan.productId) return details;
    }
    return null;
  }

  @override
  Future<List<StoreProduct>> queryProducts() async {
    if (!_available) throw const BillingException('Google Play is not available on this device.');
    final ProductDetailsResponse response;
    try {
      response = await _iap.queryProductDetails(PremiumProducts.allIds.toSet());
    } catch (error) {
      throw BillingException('Could not load products: $error');
    }
    if (response.error != null) {
      throw BillingException(response.error!.message.isEmpty ? 'Could not load products.' : response.error!.message);
    }
    for (final details in response.productDetails) {
      _productDetails[details.id] = details;
    }
    final products = <StoreProduct>[];
    for (final plan in PremiumPlan.values) {
      final details = _detailsFor(plan);
      if (details == null) continue;
      products.add(StoreProduct(
        id: plan.productId,
        plan: plan,
        title: plan.title,
        description: plan.tagline,
        price: details.price,
      ));
    }
    return products;
  }

  @override
  Future<bool> buy(PremiumPlan plan) async {
    if (!_available) return false;
    var details = _detailsFor(plan);
    if (details == null) {
      try {
        final response = await _iap.queryProductDetails({plan.productId});
        for (final d in response.productDetails) {
          _productDetails[d.id] = d;
        }
        details = _detailsFor(plan);
      } catch (error) {
        debugPrint('ArrowEscape: product lookup failed ($error)');
      }
    }
    if (details == null) return false;
    try {
      // Subscriptions and one-time products both use buyNonConsumable in the
      // unified in_app_purchase API; the plugin attaches the base-plan offer
      // token from the GooglePlayProductDetails.
      return await _iap.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: details));
    } catch (error) {
      debugPrint('ArrowEscape: launch billing flow failed ($error)');
      return false;
    }
  }

  @override
  Future<void> completePurchase(StorePurchase purchase) async {
    final details = _rawPurchases[purchase.purchaseId] ?? _rawPurchases[purchase.productId];
    if (details == null) {
      debugPrint('ArrowEscape: no raw purchase to complete for ${purchase.productId}');
      return;
    }
    try {
      await _iap.completePurchase(details);
    } catch (error) {
      // Non-fatal: Play retries acknowledgement on the next launch.
      debugPrint('ArrowEscape: completePurchase failed ($error)');
    }
  }

  @override
  Future<List<StorePurchase>> restorePurchases() async {
    if (!_available) throw const BillingException('Google Play is not available on this device.');
    _restoreBuffer = [];
    _collectingRestore = true;
    try {
      await _iap.restorePurchases();
      // The Android plugin pushes restored purchases onto the purchase stream
      // right before completing; give the listener a moment to drain them.
      await Future<void>.delayed(restoreSettleTime);
    } catch (error) {
      throw BillingException('Could not restore purchases: $error');
    } finally {
      _collectingRestore = false;
    }
    final result = List<StorePurchase>.unmodifiable(_restoreBuffer);
    _restoreBuffer = [];
    return result;
  }

  @override
  Future<void> dispose() async {
    await _subscription?.cancel();
    _subscription = null;
    await _events.close();
  }
}
