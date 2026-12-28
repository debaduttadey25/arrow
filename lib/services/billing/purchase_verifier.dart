import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../models/entitlement.dart';

/// Outcome of verifying one store purchase.
class PurchaseVerification {
  const PurchaseVerification._({
    required this.accepted,
    required this.reason,
    this.plan,
    this.expiresAt,
    this.serverVerified = false,
  });

  const PurchaseVerification.accepted({
    required PremiumPlan plan,
    DateTime? expiresAt,
    bool serverVerified = false,
  }) : this._(accepted: true, reason: 'verified', plan: plan, expiresAt: expiresAt, serverVerified: serverVerified);

  const PurchaseVerification.rejected(String reason) : this._(accepted: false, reason: reason);

  final bool accepted;
  final String reason;
  final PremiumPlan? plan;

  /// Null for lifetime purchases. Non-null for time limited subscriptions.
  final DateTime? expiresAt;

  /// Whether an authoritative verification server confirmed the purchase.
  final bool serverVerified;

  @override
  String toString() => 'PurchaseVerification(accepted: $accepted, reason: $reason, plan: $plan, expiresAt: $expiresAt)';
}

/// Verifies that a purchase event from the store grants premium access.
abstract interface class PurchaseVerifier {
  Future<PurchaseVerification> verify(StorePurchase purchase, {required DateTime now});
}

/// Verifies purchases using the purchase state and signature data delivered
/// by Google Play Billing through the purchase stream.
///
/// Google Play only delivers purchases after validating their signature with
/// the Play Store app, and our [BillingService] only forwards `purchased` /
/// `restored` events, so a purchase reaching this verifier is an active Play
/// transaction. We still validate product id, state, non-empty purchase token
/// and subscription freshness, and treat the local document purely as a cache.
class PlayStorePurchaseVerifier implements PurchaseVerifier {
  const PlayStorePurchaseVerifier();

  @override
  Future<PurchaseVerification> verify(StorePurchase purchase, {required DateTime now}) async {
    final plan = PremiumPlanX.fromProductId(purchase.productId);
    if (plan == null) return const PurchaseVerification.rejected('unknown_product');
    if (purchase.pending || purchase.storeStatus == 'pending') {
      return const PurchaseVerification.rejected('pending');
    }
    if (purchase.storeStatus != 'purchased' && purchase.storeStatus != 'restored') {
      return PurchaseVerification.rejected('not_purchased:${purchase.storeStatus}');
    }
    if (purchase.verificationData.trim().isEmpty) {
      return const PurchaseVerification.rejected('missing_purchase_token');
    }
    final grace = plan.offlineGracePeriod;
    if (grace == null) {
      // Lifetime purchase: no expiry.
      return PurchaseVerification.accepted(plan: plan);
    }
    // Play refreshes transaction dates on every renewal, so a purchase whose
    // (local) transaction date plus one period is already in the past is stale.
    final base = purchase.purchaseTime ?? now;
    final expiresAt = base.add(grace);
    if (!expiresAt.isAfter(now)) {
      return const PurchaseVerification.rejected('expired');
    }
    return PurchaseVerification.accepted(plan: plan, expiresAt: expiresAt);
  }
}

/// Optional server-side verification. When `VERIFY_URL` is configured, the
/// purchase token is posted to the developer's backend (which should call the
/// Google Play Developer API). If the server accepts, its expiry is
/// authoritative. If the server is unreachable, verification gracefully falls
/// back to the Play-verified purchase state so paying players keep access.
class RemotePurchaseVerifier implements PurchaseVerifier {
  RemotePurchaseVerifier({
    required this.endpoint,
    required this.fallback,
    http.Client? client,
    this.timeout = const Duration(seconds: 6),
  }) : _client = client ?? http.Client();

  final Uri endpoint;
  final PurchaseVerifier fallback;
  final http.Client _client;
  final Duration timeout;

  @override
  Future<PurchaseVerification> verify(StorePurchase purchase, {required DateTime now}) async {
    try {
      final response = await _client
          .post(
            endpoint,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'productId': purchase.productId,
              'purchaseId': purchase.purchaseId,
              'purchaseToken': purchase.verificationData,
              'store': 'google_play',
            }),
          )
          .timeout(timeout);
      if (response.statusCode == 200) {
        final body = jsonDecode(response.body);
        if (body is Map && body['valid'] == true) {
          final plan = PremiumPlanX.fromProductId(purchase.productId)!;
          DateTime? expiresAt;
          final rawExpiry = body['expiresAt'];
          if (rawExpiry is String) {
            expiresAt = DateTime.tryParse(rawExpiry)?.toLocal();
          } else if (plan != PremiumPlan.lifetime) {
            // Server said valid but gave no expiry: apply a conservative grace.
            expiresAt = (purchase.purchaseTime ?? now).add(plan.offlineGracePeriod!);
          }
          if (expiresAt != null && !expiresAt.isAfter(now)) {
            return const PurchaseVerification.rejected('server_expired');
          }
          return PurchaseVerification.accepted(plan: plan, expiresAt: expiresAt, serverVerified: true);
        }
        return const PurchaseVerification.rejected('server_rejected');
      }
      // 4xx means the server explicitly refused; anything else is transient.
      if (response.statusCode >= 400 && response.statusCode < 500) {
        return PurchaseVerification.rejected('server_http_${response.statusCode}');
      }
      return await fallback.verify(purchase, now: now);
    } on TimeoutException {
      return fallback.verify(purchase, now: now);
    } catch (_) {
      return fallback.verify(purchase, now: now);
    }
  }
}
