import 'package:meta/meta.dart';

/// Premium subscription tiers sold through Google Play Billing.
enum PremiumPlan { monthly, yearly, lifetime }

/// Product identifiers configured in Google Play Console. They must match the
/// in-app products / subscription base plans created for the app.
abstract final class PremiumProducts {
  static const String monthly = 'arrow_escape_premium_monthly';
  static const String yearly = 'arrow_escape_premium_yearly';
  static const String lifetime = 'arrow_escape_premium_lifetime';

  static const List<String> allIds = [monthly, yearly, lifetime];
}

extension PremiumPlanX on PremiumPlan {
  String get productId => switch (this) {
        PremiumPlan.monthly => PremiumProducts.monthly,
        PremiumPlan.yearly => PremiumProducts.yearly,
        PremiumPlan.lifetime => PremiumProducts.lifetime,
      };

  String get title => switch (this) {
        PremiumPlan.monthly => 'Monthly',
        PremiumPlan.yearly => 'Yearly',
        PremiumPlan.lifetime => 'Lifetime',
      };

  String get periodLabel => switch (this) {
        PremiumPlan.monthly => 'per month',
        PremiumPlan.yearly => 'per year',
        PremiumPlan.lifetime => 'one-time',
      };

  String get tagline => switch (this) {
        PremiumPlan.monthly => 'Flexible, cancel anytime',
        PremiumPlan.yearly => 'Best value for regular players',
        PremiumPlan.lifetime => 'Pay once, premium forever',
      };

  /// Offline grace window for cached subscriptions. Play is always re-queried
  /// when online, so this only affects periods without connectivity.
  Duration? get offlineGracePeriod => switch (this) {
        PremiumPlan.monthly => const Duration(days: 35),
        PremiumPlan.yearly => const Duration(days: 370),
        PremiumPlan.lifetime => null,
      };

  static PremiumPlan? fromProductId(String productId) {
    for (final plan in PremiumPlan.values) {
      if (plan.productId == productId) return plan;
    }
    return null;
  }
}

/// Where an entitlement came from.
enum EntitlementSource {
  /// No premium.
  none,

  /// Freshly verified from a Google Play purchase during this app session.
  playStore,

  /// Restored from the local cache while Play could not be reached.
  cache,
}

/// The premium entitlement state.
@immutable
class PremiumEntitlement {
  const PremiumEntitlement({
    required this.active,
    this.plan,
    this.productId,
    this.verifiedAt,
    this.expiresAt,
    this.source = EntitlementSource.none,
    this.serverVerified = false,
  });

  const PremiumEntitlement.none()
      : active = false,
        plan = null,
        productId = null,
        verifiedAt = null,
        expiresAt = null,
        source = EntitlementSource.none,
        serverVerified = false;

  final bool active;
  final PremiumPlan? plan;
  final String? productId;
  final DateTime? verifiedAt;

  /// Null for lifetime purchases.
  final DateTime? expiresAt;
  final EntitlementSource source;

  /// True when a verification server confirmed the purchase (remote verifier).
  final bool serverVerified;

  bool isActiveAt(DateTime now) {
    if (!active) return false;
    final expiry = expiresAt;
    return expiry == null || expiry.isAfter(now);
  }

  bool get isLifetime => active && productId == PremiumPlan.lifetime.productId;

  Map<String, dynamic> toJson() => {
        'active': active,
        'plan': plan?.name,
        'productId': productId,
        'verifiedAt': verifiedAt?.toUtc().toIso8601String(),
        'expiresAt': expiresAt?.toUtc().toIso8601String(),
        'source': source.name,
        'serverVerified': serverVerified,
      };

  static PremiumEntitlement fromJson(Map<String, dynamic> json) {
    PremiumPlan? plan;
    final planName = json['plan'] as String?;
    for (final p in PremiumPlan.values) {
      if (p.name == planName) plan = p;
    }
    EntitlementSource source = EntitlementSource.none;
    for (final s in EntitlementSource.values) {
      if (s.name == json['source']) source = s;
    }
    return PremiumEntitlement(
      active: json['active'] as bool? ?? false,
      plan: plan,
      productId: json['productId'] as String?,
      verifiedAt: DateTime.tryParse(json['verifiedAt'] as String? ?? '')?.toLocal(),
      expiresAt: DateTime.tryParse(json['expiresAt'] as String? ?? '')?.toLocal(),
      source: source,
      serverVerified: json['serverVerified'] as bool? ?? false,
    );
  }

  @override
  String toString() => 'PremiumEntitlement(active: $active, plan: $plan, source: $source, expiresAt: $expiresAt)';
}

/// A purchasable item as offered by the store (price comes from Google Play).
@immutable
class StoreProduct {
  const StoreProduct({
    required this.id,
    required this.plan,
    required this.title,
    required this.description,
    required this.price,
  });

  final String id;
  final PremiumPlan plan;
  final String title;
  final String description;

  /// Localised, formatted price string from the store (e.g. "$3.99").
  final String price;
}

/// A purchase event normalised from the billing plugin.
@immutable
class StorePurchase {
  const StorePurchase({
    required this.productId,
    required this.purchaseId,
    required this.verificationData,
    required this.localVerificationData,
    required this.purchaseTime,
    this.pending = false,
    this.autoRenewing = false,
    this.storeStatus = 'purchased',
  });

  final String productId;
  final String purchaseId;

  /// Play Billing purchase token / signed payload proving the purchase.
  final String verificationData;

  /// Raw local receipt JSON.
  final String localVerificationData;
  final DateTime? purchaseTime;
  final bool pending;
  final bool autoRenewing;

  /// 'purchased', 'restored', 'pending', 'canceled', 'error'.
  final String storeStatus;

  @override
  String toString() => 'StorePurchase($productId, id: $purchaseId, status: $storeStatus, pending: $pending)';
}
