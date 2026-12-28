import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/app_services.dart';
import '../models/entitlement.dart';
import '../services/billing/billing_service.dart';
import '../services/billing/entitlement_resolver.dart';
import '../services/billing/purchase_verifier.dart';
import 'providers.dart';

const Object _unset = Object();

/// A one-shot message for the shop UI (snackbar / banner).
class PurchaseMessage {
  const PurchaseMessage({required this.id, required this.success, required this.text});
  final int id;
  final bool success;
  final String text;
}

/// UI state for premium entitlement and the purchase flow.
class EntitlementState {
  const EntitlementState({
    this.entitlement = const PremiumEntitlement.none(),
    this.refreshing = false,
    this.storeAvailable = false,
    this.products = const [],
    this.productsLoading = false,
    this.productsError,
    this.busyPlan,
    this.restoreInProgress = false,
    this.lastMessage,
  });

  final PremiumEntitlement entitlement;

  /// A store refresh (restore + verification) is running.
  final bool refreshing;

  /// Whether the last store query succeeded.
  final bool storeAvailable;

  /// Products returned by Google Play (localised prices).
  final List<StoreProduct> products;
  final bool productsLoading;
  final String? productsError;

  /// Plan currently being purchased (waiting for Google Play).
  final PremiumPlan? busyPlan;
  final bool restoreInProgress;
  final PurchaseMessage? lastMessage;

  StoreProduct? productFor(PremiumPlan plan) {
    for (final product in products) {
      if (product.plan == plan) return product;
    }
    return null;
  }

  EntitlementState copyWith({
    PremiumEntitlement? entitlement,
    bool? refreshing,
    bool? storeAvailable,
    List<StoreProduct>? products,
    bool? productsLoading,
    Object? productsError = _unset,
    Object? busyPlan = _unset,
    bool? restoreInProgress,
    Object? lastMessage = _unset,
  }) =>
      EntitlementState(
        entitlement: entitlement ?? this.entitlement,
        refreshing: refreshing ?? this.refreshing,
        storeAvailable: storeAvailable ?? this.storeAvailable,
        products: products ?? this.products,
        productsLoading: productsLoading ?? this.productsLoading,
        productsError: identical(productsError, _unset) ? this.productsError : productsError as String?,
        busyPlan: identical(busyPlan, _unset) ? this.busyPlan : busyPlan as PremiumPlan?,
        restoreInProgress: restoreInProgress ?? this.restoreInProgress,
        lastMessage: identical(lastMessage, _unset) ? this.lastMessage : lastMessage as PurchaseMessage?,
      );
}

/// Reconciles Google Play purchases with the premium entitlement.
///
/// The local cache is only ever used as an offline grace period for an
/// entitlement that was already verified with Google Play; it is never the
/// sole source of premium access.
class EntitlementController extends Notifier<EntitlementState> {
  late AppServices _services;
  StreamSubscription<BillingEvent>? _subscription;
  Future<void>? _refreshing;
  int _messageSeq = 0;
  int _purchaseFlowToken = 0;

  static const String cacheKey = 'premium_entitlement_v1';

  @override
  EntitlementState build() {
    _services = ref.watch(appServicesProvider);
    _subscription = _services.billing.events.listen(_onBillingEvent);
    ref.onDispose(() {
      _subscription?.cancel();
      _subscription = null;
    });
    final cached = _readCache();
    final now = _services.clock();
    final initial = cached.isActiveAt(now) ? _asOfflineCopy(cached) : const PremiumEntitlement.none();
    return EntitlementState(entitlement: initial);
  }

  // --- Cache ------------------------------------------------------------------

  PremiumEntitlement _readCache() {
    final raw = _services.cacheStore.getString(cacheKey);
    if (raw == null || raw.isEmpty) return const PremiumEntitlement.none();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) return PremiumEntitlement.fromJson(decoded.cast<String, dynamic>());
    } catch (error) {
      debugPrint('ArrowEscape: could not read entitlement cache ($error)');
    }
    return const PremiumEntitlement.none();
  }

  Future<void> _writeCache(PremiumEntitlement entitlement) async {
    try {
      if (entitlement.active) {
        await _services.cacheStore.setString(cacheKey, jsonEncode(entitlement.toJson()));
      } else {
        await _services.cacheStore.remove(cacheKey);
      }
    } catch (error) {
      debugPrint('ArrowEscape: could not persist entitlement cache ($error)');
    }
  }

  PremiumEntitlement _asOfflineCopy(PremiumEntitlement cached) => PremiumEntitlement(
        active: cached.active,
        plan: cached.plan,
        productId: cached.productId,
        verifiedAt: cached.verifiedAt,
        expiresAt: cached.expiresAt,
        source: EntitlementSource.cache,
        serverVerified: cached.serverVerified,
      );

  PurchaseMessage _message(String text, {required bool success}) {
    _messageSeq++;
    return PurchaseMessage(id: _messageSeq, success: success, text: text);
  }

  // --- Refresh / restore --------------------------------------------------------

  /// Queries Google Play for owned purchases, verifies them and updates the
  /// entitlement. Safe to call repeatedly; concurrent calls share one future.
  Future<void> refresh() {
    return _refreshing ??= _refreshInternal().whenComplete(() {
      _refreshing = null;
    });
  }

  Future<void> _refreshInternal() async {
    state = state.copyWith(refreshing: true);
    var storeAvailable = false;
    final verified = <PurchaseVerification>[];
    try {
      await _services.billing.init();
      final restored = await _services.billing.restorePurchases();
      storeAvailable = true;
      final now = _services.clock();
      for (final purchase in restored) {
        final verification = await _verify(purchase, now);
        verified.add(verification);
        if (verification.accepted) unawaited(_services.billing.completePurchase(purchase));
      }
    } catch (error) {
      debugPrint('ArrowEscape: purchase refresh failed ($error)');
    }
    final now = _services.clock();
    final cached = _readCache();
    final resolution = EntitlementResolver.resolve(
      verifiedStorePurchases: verified,
      cached: cached,
      now: now,
      storeAvailable: storeAvailable,
    );
    if (resolution.cacheChanged) unawaited(_writeCache(resolution.entitlement));
    state = state.copyWith(
      entitlement: resolution.entitlement,
      refreshing: false,
      storeAvailable: storeAvailable,
    );
  }

  Future<PurchaseVerification> _verify(StorePurchase purchase, DateTime now) async {
    try {
      return await _services.purchaseVerifier.verify(purchase, now: now);
    } catch (error) {
      debugPrint('ArrowEscape: verifier threw ($error)');
      return const PurchaseVerification.rejected('verifier_error');
    }
  }

  /// Manual "Restore purchases" button in the shop.
  Future<void> restorePurchases() async {
    if (state.restoreInProgress) return;
    state = state.copyWith(restoreInProgress: true, lastMessage: null);
    await refresh();
    final active = state.entitlement.isActiveAt(_services.clock());
    state = state.copyWith(
      restoreInProgress: false,
      lastMessage: _message(
        active ? 'Premium restored! All benefits are unlocked.' : 'No active premium purchase was found for this Google account.',
        success: active,
      ),
    );
  }

  // --- Products & purchase flow -------------------------------------------------

  Future<void> loadProducts() async {
    if (state.productsLoading) return;
    state = state.copyWith(productsLoading: true, productsError: null);
    try {
      await _services.billing.init();
      final products = await _services.billing.queryProducts();
      state = state.copyWith(products: products, productsLoading: false, storeAvailable: true);
    } catch (error) {
      debugPrint('ArrowEscape: loading products failed ($error)');
      state = state.copyWith(
        productsLoading: false,
        storeAvailable: false,
        productsError: 'Google Play is unavailable right now. Check your connection and try again.',
      );
    }
  }

  Future<void> purchase(PremiumPlan plan) async {
    if (state.busyPlan != null) return;
    final token = ++_purchaseFlowToken;
    state = state.copyWith(busyPlan: plan, lastMessage: null);
    try {
      await _services.billing.init();
      final launched = await _services.billing.buy(plan);
      if (!launched) {
        if (token == _purchaseFlowToken) {
          state = state.copyWith(
            busyPlan: null,
            lastMessage: _message('Could not open Google Play for this purchase. Check your connection and try again.', success: false),
          );
        }
        return;
      }
      // Safety net: if Google Play never reports back, release the button.
      unawaited(Future<void>.delayed(const Duration(minutes: 3), () {
        if (token == _purchaseFlowToken && state.busyPlan == plan) {
          state = state.copyWith(
            busyPlan: null,
            lastMessage: _message('No purchase was completed. You have not been charged.', success: false),
          );
        }
      }));
    } catch (error) {
      if (token == _purchaseFlowToken) {
        state = state.copyWith(
          busyPlan: null,
          lastMessage: _message('Could not start the purchase. Please try again.', success: false),
        );
      }
    }
  }

  // --- Store events -------------------------------------------------------------

  void _onBillingEvent(BillingEvent event) {
    switch (event.type) {
      case BillingEventType.purchaseCandidate:
        final purchase = event.purchase;
        if (purchase != null) unawaited(_handleCandidate(purchase));
      case BillingEventType.pending:
        _purchaseFlowToken++;
        state = state.copyWith(
          busyPlan: null,
          lastMessage: _message('Payment pending. Premium unlocks automatically once Google Play confirms it.', success: false),
        );
      case BillingEventType.canceled:
        _purchaseFlowToken++;
        state = state.copyWith(
          busyPlan: null,
          lastMessage: _message('Purchase cancelled. You have not been charged.', success: false),
        );
      case BillingEventType.error:
        _purchaseFlowToken++;
        state = state.copyWith(
          busyPlan: null,
          lastMessage: _message(
            event.message == null || event.message!.isEmpty
                ? 'Google Play could not complete the purchase. Please try again.'
                : 'Google Play could not complete the purchase: ${event.message}',
            success: false,
          ),
        );
    }
  }

  Future<void> _handleCandidate(StorePurchase purchase) async {
    _purchaseFlowToken++;
    final now = _services.clock();
    final verification = await _verify(purchase, now);
    if (!verification.accepted) {
      state = state.copyWith(
        busyPlan: null,
        lastMessage: _message(
          'Google Play returned a purchase that could not be verified (${verification.reason}). If you were charged, tap "Restore purchases".',
          success: false,
        ),
      );
      return;
    }
    // Acknowledge with Google Play as soon as the purchase is verified.
    await _services.billing.completePurchase(purchase);

    final current = state.entitlement;
    final candidates = <PurchaseVerification>[verification];
    if (current.active && current.source == EntitlementSource.playStore && current.plan != null) {
      candidates.add(PurchaseVerification.accepted(
        plan: current.plan!,
        expiresAt: current.plan == PremiumPlan.lifetime ? null : current.expiresAt,
        serverVerified: current.serverVerified,
      ));
    }
    final resolution = EntitlementResolver.resolve(
      verifiedStorePurchases: candidates,
      cached: _readCache(),
      now: now,
      storeAvailable: true,
    );
    if (resolution.cacheChanged) unawaited(_writeCache(resolution.entitlement));

    final plan = resolution.entitlement.plan;
    state = state.copyWith(
      entitlement: resolution.entitlement,
      busyPlan: null,
      storeAvailable: true,
      lastMessage: _message(
        plan == PremiumPlan.lifetime
            ? 'Lifetime Premium unlocked. Thank you for supporting Arrow Escape!'
            : '${(plan ?? PremiumPlan.monthly).title} Premium is active. Enjoy the game ad-free!',
        success: true,
      ),
    );
  }

  void clearMessage() => state = state.copyWith(lastMessage: null);
}
