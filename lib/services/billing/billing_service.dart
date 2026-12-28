import '../../models/entitlement.dart';

/// Normalised events emitted by a billing store.
enum BillingEventType {
  /// A purchase (new or restored) is ready to be verified.
  purchaseCandidate,

  /// The user has a pending payment (e.g. cash voucher awaiting approval).
  pending,

  /// The user cancelled the purchase sheet.
  canceled,

  /// The store reported an error.
  error,
}

class BillingEvent {
  const BillingEvent({required this.type, this.purchase, this.plan, this.message});

  final BillingEventType type;
  final StorePurchase? purchase;
  final PremiumPlan? plan;
  final String? message;

  @override
  String toString() => 'BillingEvent($type, ${purchase ?? plan ?? message})';
}

class BillingException implements Exception {
  const BillingException(this.message);
  final String message;

  @override
  String toString() => 'BillingException: $message';
}

/// Store abstraction over Google Play Billing (via `in_app_purchase`).
abstract interface class BillingService {
  /// Connects to the store and starts listening for purchase updates.
  /// Returns whether billing is available on this device/account.
  Future<bool> init();

  bool get isAvailable;

  /// Purchase candidates, pending, cancellation and error events.
  Stream<BillingEvent> get events;

  /// Queries localised product details. Throws [BillingException] on failure.
  Future<List<StoreProduct>> queryProducts();

  /// Starts the Play purchase flow for [plan]. Returns false if the flow
  /// could not be launched.
  Future<bool> buy(PremiumPlan plan);

  /// Acknowledges / finishes a verified purchase with the store.
  Future<void> completePurchase(StorePurchase purchase);

  /// Queries currently owned purchases from the store. Throws
  /// [BillingException] when the store cannot be reached.
  Future<List<StorePurchase>> restorePurchases();

  Future<void> dispose();
}
