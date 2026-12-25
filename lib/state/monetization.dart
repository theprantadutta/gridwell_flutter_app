import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/ads/ad_service.dart';
import '../services/analytics/analytics_service.dart';
import '../services/purchases/product_ids.dart';
import '../services/purchases/store_service.dart';
import 'new_player.dart';
import 'online.dart';
import 'providers.dart';
import 'services.dart';

export '../services/purchases/product_ids.dart' show ProductIds;

/// Overridden in main() with the initialized store connection.
final storeServiceProvider = Provider<StoreService>((ref) => StoreService());

/// What the store screen shows.
class StoreState {
  const StoreState({this.prices = const {}, this.busy, this.message});

  /// Product id -> localized price. Empty until the products exist in the
  /// stores (after approval).
  final Map<String, String> prices;

  /// Product id currently being bought.
  final String? busy;
  final String? message;

  bool get available => prices.isNotEmpty;

  StoreState copyWith({Map<String, String>? prices, String? Function()? busy, String? Function()? message}) =>
      StoreState(
        prices: prices ?? this.prices,
        busy: busy == null ? this.busy : busy(),
        message: message == null ? this.message : message(),
      );
}

/// Purchases: grant locally the moment the store says "purchased", verify
/// with the server when online, then finish the transaction. Owned purchases
/// are re-read from the store at launch, so entitlements survive reinstalls
/// and work offline.
class PurchaseController extends Notifier<StoreState> {
  StreamSubscription<StorePurchase>? _sub;

  @override
  StoreState build() {
    final store = ref.read(storeServiceProvider);
    _sub = store.purchases.listen(_onPurchase);
    ref.onDispose(() => _sub?.cancel());
    unawaited(_reconcileOwned());
    // The store connects in the background after launch: pick up prices that
    // arrive after this notifier was first built.
    unawaited(store.ready.then((_) {
      if (ref.mounted) state = state.copyWith(prices: Map.of(store.products));
    }));
    return StoreState(prices: Map.of(store.products));
  }

  Future<void> _onPurchase(StorePurchase p) async {
    _grantLocally(p.productId);
    unawaited(ref.read(analyticsProvider).log(AnalyticsEvents.iapPurchased, {'product_id': p.productId}));
    await _verify(p);
    await ref.read(storeServiceProvider).finish(p);
    state = state.copyWith(busy: () => null, message: () => 'Thank you. It is yours.');
  }

  void _grantLocally(String productId) {
    final current = ref.read(entitlementsProvider);
    final theme = ProductIds.themeKeyOf(productId);
    ref.read(entitlementsProvider.notifier).set(Entitlements(
          removeAds: current.removeAds || productId == ProductIds.removeAds,
          premium: current.premium || ProductIds.subscriptions.contains(productId),
          themes: theme == null ? current.themes : {...current.themes, theme},
        ));
  }

  Future<void> _verify(StorePurchase p) async {
    final online = ref.read(onlineSessionProvider);
    if (!await online.ensureSignedIn()) return; // re-verified on the next restore
    final res = await ref.read(apiClientProvider).verifyPurchase(
          platform: p.platform,
          productId: p.productId,
          purchaseToken: p.platform == 'android' ? p.token : null,
          signedTransaction: p.platform == 'ios' ? p.token : null,
        );
    final ent = res?['entitlements'];
    if (ent is Map<String, Object?>) online.applyEntitlements(ent);
  }

  Future<void> _reconcileOwned() async {
    final owned = await ref.read(storeServiceProvider).owned();
    if (owned == null) return; // store unreachable: keep what we have
    final ids = owned.map((p) => p.productId).toSet();
    final current = ref.read(entitlementsProvider);
    ref.read(entitlementsProvider.notifier).set(Entitlements(
          // Non-consumables are always listed while owned; keep a server grant too.
          removeAds: current.removeAds || ids.contains(ProductIds.removeAds),
          // A lapsed subscription is no longer listed, so premium follows the store.
          premium: ids.any(ProductIds.subscriptions.contains),
          // Themes are non-consumables too.
          themes: {...current.themes, ...ids.map(ProductIds.themeKeyOf).nonNulls},
        ));
    for (final p in owned) {
      await _verify(p);
      await ref.read(storeServiceProvider).finish(p);
    }
  }

  Future<void> buy(String productId) async {
    unawaited(ref.read(analyticsProvider).log(AnalyticsEvents.iapViewed, {'product_id': productId}));
    state = state.copyWith(busy: () => productId, message: () => null);
    final started = await ref.read(storeServiceProvider).buy(productId);
    if (!started) {
      state = state.copyWith(
        busy: () => null,
        message: () => 'Purchases are not available right now. Nothing was charged.',
      );
    }
  }

  Future<void> restore() async {
    state = state.copyWith(busy: () => 'restore', message: () => null);
    await _reconcileOwned();
    final e = ref.read(entitlementsProvider);
    state = state.copyWith(
      busy: () => null,
      message: () => e.premium || e.removeAds || e.themes.isNotEmpty
          ? 'Your purchases are restored.'
          : 'No purchases were found for this account.',
    );
  }
}

final purchaseControllerProvider = NotifierProvider<PurchaseController, StoreState>(PurchaseController.new);

/// Bonus hints: earned by solving (see [bonusHintsFor]), doubled with a video
/// the player asks for, or from a rewarded interstitial between puzzles.
/// Spent before any rewarded video is asked for, in any puzzle.
class BonusHints extends Notifier<int> {
  @override
  int build() => ref.watch(initialBonusHintsProvider);

  void add(int n) => _set(state + n);

  /// Uses one if available. Returns false when there are none.
  bool spend() {
    if (state <= 0) return false;
    _set(state - 1);
    return true;
  }

  void _set(int v) {
    state = v;
    ref.read(settingsRepositoryProvider).put('bonus_hints', '$v', DateTime.now());
  }
}

/// How "Double it" went, so the card can say so.
enum DoubleOutcome { doubled, onUs, notWatched }

/// "Watch a video to double it", on the bonus hint a solve just earned. Only
/// ever on the player's own tap.
class RewardDoubler {
  RewardDoubler(this._ref);

  final Ref _ref;

  Future<DoubleOutcome> doubleIt(int earned) async {
    final ads = _ref.read(adServiceProvider);
    final grantsBefore = ads.freeGrants;
    if (!await ads.showRewarded(AdPlacement.doubleReward)) return DoubleOutcome.notWatched;
    _ref.read(bonusHintsProvider.notifier).add(earned);
    unawaited(_ref.read(analyticsProvider).log(AnalyticsEvents.bonusHintEarned, {'doubled': 'yes'}));
    return ads.freeGrants > grantsBefore ? DoubleOutcome.onUs : DoubleOutcome.doubled;
  }
}

final rewardDoublerProvider = Provider((ref) => RewardDoubler(ref));

/// Overridden in main() with the count saved on this device.
final initialBonusHintsProvider = Provider<int>((ref) => 0);

final bonusHintsProvider = NotifierProvider<BonusHints, int>(BonusHints.new);

/// What the between-puzzle slot should do after "Next puzzle".
enum BetweenPuzzleAd { none, offerRewardedInterstitial, interstitial }

/// The between-puzzle ad slot: only after a completed puzzle, only from
/// "Next puzzle", never for a new player ([inAdFreeWindow]: the first days and
/// the first fifteen solves), at most every third completion and never within four minutes of the last one. Never for
/// Remove Ads or Premium. Never on restart or resume (it is only ever asked
/// from the completion page).
///
/// Prefers a rewarded interstitial (behind an intro screen that offers a
/// bonus hint and a skip button, as Google requires) and falls back to a
/// plain interstitial when none is loaded.
class InterstitialPolicy {
  InterstitialPolicy(this._ref);

  final Ref _ref;
  static const everyNthCompletion = 3;
  static const cooldown = Duration(minutes: 4);

  int _completionsSinceLast = 0;
  DateTime? _lastShown;

  void recordCompletion() => _completionsSinceLast++;

  BetweenPuzzleAd decide() {
    if (_ref.read(entitlementsProvider).noInterstitials) return BetweenPuzzleAd.none;
    // Unknown progress counts as new: no ad rather than a wrong one.
    if (inAdFreeWindow(_ref.read(progressProvider).value ?? const {}, DateTime.now())) return BetweenPuzzleAd.none;
    if (_completionsSinceLast < everyNthCompletion) return BetweenPuzzleAd.none;
    final last = _lastShown;
    if (last != null && DateTime.now().difference(last) < cooldown) return BetweenPuzzleAd.none;
    return _ref.read(adServiceProvider).rewardedInterstitialReady
        ? BetweenPuzzleAd.offerRewardedInterstitial
        : BetweenPuzzleAd.interstitial;
  }

  /// The slot was used (an ad played, or the offer was seen and declined), so
  /// the frequency counters reset either way: a "No thanks" is not asked again
  /// on the very next puzzle.
  void _consumed() {
    _completionsSinceLast = 0;
    _lastShown = DateTime.now();
  }

  /// After the player accepted (or let the countdown run). Returns true if a
  /// bonus hint was earned.
  Future<bool> playRewardedInterstitial() async {
    final analytics = _ref.read(analyticsProvider);
    final outcome = await _ref.read(adServiceProvider).showRewardedInterstitial(AdPlacement.afterCompletion);
    _consumed();
    if (outcome == RewardedInterstitialOutcome.unavailable) return false;
    unawaited(analytics.log(AnalyticsEvents.adShown, {'placement': 'between_puzzles_rewarded'}));
    if (outcome == RewardedInterstitialOutcome.earned) {
      _ref.read(bonusHintsProvider.notifier).add(1);
      unawaited(analytics.log(AnalyticsEvents.adCompleted, {'placement': 'between_puzzles_rewarded'}));
      return true;
    }
    return false;
  }

  void declinedOffer() {
    _consumed();
    unawaited(_ref.read(analyticsProvider).log('ad_offer_declined', {'placement': 'between_puzzles_rewarded'}));
  }

  Future<void> playInterstitial() async {
    final analytics = _ref.read(analyticsProvider);
    final shown = await _ref.read(adServiceProvider).showInterstitial(AdPlacement.afterCompletion);
    if (shown) {
      _consumed();
      unawaited(analytics.log(AnalyticsEvents.adShown, {'placement': 'after_completion'}));
      unawaited(analytics.log(AnalyticsEvents.adCompleted, {'placement': 'after_completion'}));
    }
  }
}

final interstitialPolicyProvider = Provider((ref) => InterstitialPolicy(ref));
