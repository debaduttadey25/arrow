import '../../models/entitlement.dart';
import 'purchase_verifier.dart';

/// Result of reconciling store purchases with the local entitlement cache.
class EntitlementResolution {
  const EntitlementResolution({required this.entitlement, required this.cacheChanged});
  final PremiumEntitlement entitlement;

  /// True when the persisted cache should be rewritten.
  final bool cacheChanged;
}

/// Pure decision logic for premium access.
///
/// Rules:
/// * When the store answered, only purchases verified *in this session* grant
///   premium. A locally cached flag alone never does.
/// * When the store is unreachable (offline launch), a previously verified
///   entitlement keeps working until its offline grace expiry (lifetime never
///   expires), and is then re-checked on the next online launch.
abstract final class EntitlementResolver {
  static EntitlementResolution resolve({
    required List<PurchaseVerification> verifiedStorePurchases,
    required PremiumEntitlement cached,
    required DateTime now,
    required bool storeAvailable,
  }) {
    if (storeAvailable) {
      final active = verifiedStorePurchases
          .where((v) =>
              v.accepted &&
              v.plan != null &&
              (v.expiresAt == null || v.expiresAt!.isAfter(now)))
          .toList();

      if (active.isEmpty) {
        return EntitlementResolution(
          entitlement: const PremiumEntitlement.none(),
          cacheChanged: cached.active,
        );
      }

      // Prefer lifetime, then the subscription that runs the longest.
      active.sort((a, b) {
        final aLife = a.plan == PremiumPlan.lifetime;
        final bLife = b.plan == PremiumPlan.lifetime;
        if (aLife != bLife) return aLife ? -1 : 1;
        final aExp = a.expiresAt;
        final bExp = b.expiresAt;
        if (aExp == null && bExp == null) return 0;
        if (aExp == null) return 1;
        if (bExp == null) return -1;
        return bExp.compareTo(aExp);
      });
      final best = active.first;
      final entitlement = PremiumEntitlement(
        active: true,
        plan: best.plan,
        productId: best.plan!.productId,
        verifiedAt: now,
        expiresAt: best.plan == PremiumPlan.lifetime ? null : best.expiresAt,
        source: EntitlementSource.playStore,
        serverVerified: best.serverVerified,
      );
      return EntitlementResolution(
        entitlement: entitlement,
        // The persisted cache always stores the Play-verified record itself
        // (source = playStore), never the offline presentation copy.
        cacheChanged: _cacheDiffers(cached, entitlement),
      );
    }

    // Store unavailable: honour the cache only within its offline grace.
    // The cache itself is left untouched so access survives further offline
    // restarts until the grace period runs out.
    if (cached.active && cached.isActiveAt(now)) {
      final offline = PremiumEntitlement(
        active: true,
        plan: cached.plan,
        productId: cached.productId,
        verifiedAt: cached.verifiedAt,
        expiresAt: cached.expiresAt,
        source: EntitlementSource.cache,
        serverVerified: cached.serverVerified,
      );
      return EntitlementResolution(entitlement: offline, cacheChanged: false);
    }
    return EntitlementResolution(
      entitlement: const PremiumEntitlement.none(),
      cacheChanged: cached.active,
    );
  }

  static bool _cacheDiffers(PremiumEntitlement a, PremiumEntitlement b) =>
      a.active != b.active ||
      a.plan != b.plan ||
      a.productId != b.productId ||
      a.expiresAt != b.expiresAt ||
      a.serverVerified != b.serverVerified;
}
