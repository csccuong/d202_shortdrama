import 'package:d202_shortdrama/core/constants/app_constants.dart';
import 'package:d202_shortdrama/core/di/injection.dart';
import 'package:d202_shortdrama/core/network/drama_dio_interceptor.dart';
import 'package:d202_shortdrama/core/utils/screen_utils.dart';
import 'package:d202_shortdrama/models/drama_card.dart';
import 'package:d202_shortdrama/models/iap_models.dart';
import 'package:d202_shortdrama/models/play_response.dart';
import 'package:d202_shortdrama/models/user_profile.dart';
import 'package:d202_shortdrama/providers/app_providers.dart';
import 'package:d202_shortdrama/services/api/account_api_service.dart';
import 'package:d202_shortdrama/services/api/drama_api_service.dart';
import 'package:d202_shortdrama/services/api/event_tracker_service.dart';
import 'package:d202_shortdrama/services/iap_service.dart';
import 'package:d202_shortdrama/widgets/short_video_item.dart';
import 'package:d202_shortdrama/widgets/vip_gift_offer_screen.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _NoopEventTracker extends DramaEventTracker {
  _NoopEventTracker() : super(Dio()) {
    dispose();
  }

  @override
  void track(
    String eventType, {
    String dramaId = '',
    int episodeNumber = 0,
    int positionSec = 0,
    int watchedSec = 0,
    String sourceScreen = '',
    Map<String, dynamic>? props,
  }) {}
}

class _FakeAccountApiService extends AccountApiService {
  final Future<Map<String, dynamic>> Function(String productId) onVerify;
  final UserProfile profileToReturn;

  _FakeAccountApiService({
    required this.onVerify,
    required this.profileToReturn,
  }) : super(Dio());

  @override
  Future<Map<String, dynamic>> verifyIap({
    required String productId,
    required String purchaseToken,
    String orderId = '',
    bool isRestore = false,
    bool? isIosOverride,
  }) =>
      onVerify(productId);

  @override
  Future<UserProfile> fetchProfile() async => profileToReturn;
}

class _FakeGiftPurchasingAccountNotifier extends AccountNotifier {
  @override
  AccountState build() => const AccountState(
        iapCatalog: IapCatalog(
          subscriptions: IapCatalog.defaultVipSubscriptions,
        ),
      );

  @override
  Future<IapCatalog?> fetchIapCatalog({
    String? lang,
    bool forceRefresh = false,
  }) async =>
      state.iapCatalog;

  @override
  Future<IapPurchaseResult> purchaseProduct({
    required String productId,
    required bool isConsumable,
    bool preferFreeTrial = false,
  }) async {
    // Simulate backend verification succeeding and syncing VIP state across providers
    ref.read(walletProvider.notifier).applyIapVerifyResponse(
          const {'is_vip': true, 'ads_enabled': false},
          fallbackIsVip: true,
        );
    AppConstants.serverAdsEnabled.value = false;
    AppConstants.isPremiumUser.value = true;
    ref.read(userWalletProvider.notifier).syncFromApi(
          isVip: true,
          vipPlanName: productId,
        );
    return IapPurchaseResult(
      outcome: IapPurchaseOutcome.success,
      productId: productId,
    );
  }
}

class _PaywallThenPlayDramaApiService extends DramaApiService {
  bool shouldLock;
  int playCalls = 0;

  _PaywallThenPlayDramaApiService({required this.shouldLock}) : super(Dio());

  @override
  Future<PlayResponse> playEpisode(
    String dramaId,
    int epNum, {
    String lang = 'en',
  }) async {
    playCalls++;
    if (shouldLock) {
      final reqOpts = RequestOptions(path: '/v1/dramas/$dramaId/episodes/$epNum/play');
      throw DramaPaywallException(
        requestOptions: reqOpts,
        response: Response(requestOptions: reqOpts, statusCode: 402),
        paywallData: {
          'episode_number': epNum,
          'block_reason': 'EPISODE_LOCKED',
          'unlock_options': {
            'can_watch_ad': true,
            'ad_unlocks_remaining_today': 3,
            'ad_unlocks_limit_today': 3,
            'can_buy_vip': true,
          },
        },
      );
    }
    return PlayResponse.fromJson({
      'episode_number': epNum,
      'video_url': 'https://example.com/ep$epNum.m3u8',
      'subtitles': const <dynamic>[],
    });
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppConstants.selectedLanguageCode = 'vi';
    AppConstants.isPremiumUser.value = false;
    AppConstants.serverAdsEnabled.value = true;
    await setupDependencies();
  });

  tearDown(() async {
    AppConstants.isPremiumUser.value = false;
    AppConstants.serverAdsEnabled.value = true;
    await getIt.reset();
  });

  test(
    'AccountNotifier.verifyIap recovers VIP on IapVerificationException (already processed) and post-verify grace prevents 402 revocation',
    () async {
      final fakeApi = _FakeAccountApiService(
        onVerify: (_) async => throw const IapVerificationException(
          statusCode: 409,
          message: 'Receipt already processed',
        ),
        profileToReturn: UserProfile(
          userUid: 'u1',
          deviceId: 'dev1',
          isVip: false, // Simulate brief server replica lag
        ),
      );
      if (getIt.isRegistered<AccountApiService>()) {
        getIt.unregister<AccountApiService>();
      }
      getIt.registerSingleton<AccountApiService>(fakeApi);

      final container = ProviderContainer();
      addTearDown(container.dispose);

      final res = await container.read(accountProvider.notifier).verifyIap(
            const IapVerifyRequest(
              productId: IapCatalog.weeklySaleProductId,
              purchaseToken: 'tok_123',
              orderId: 'GPA.123',
            ),
          );

      expect(res.verified, isTrue);
      expect(res.isVip, isTrue);
      expect(container.read(walletProvider).isVip, isTrue);
      expect(container.read(userWalletProvider).isVip, isTrue);
      expect(AppConstants.isPremiumUser.value, isTrue);
      expect(AppConstants.serverAdsEnabled.value, isFalse);

      // Even if a stale HTTP 402 hits immediately after verify, grace window preserves VIP
      container.read(sessionProvider.notifier).handleInAppRefundDetected();
      expect(container.read(walletProvider).isVip, isTrue);
      expect(container.read(userWalletProvider).isVip, isTrue);
      expect(AppConstants.isPremiumUser.value, isTrue);

      // Wait for async post-verify fetchProfile(preserveVerifiedVip: true)
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(container.read(accountProvider).profile?.isVip, isTrue);
      expect(container.read(walletProvider).isVip, isTrue);
      expect(container.read(userWalletProvider).isVip, isTrue);
    },
  );

  testWidgets(
    'Buying Gift offer auto-closes VipGiftOfferScreen without pressing close and immediately hides Remove Ads button in player',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountProvider.overrideWith(_FakeGiftPurchasingAccountNotifier.new),
            eventTrackerProvider.overrideWithValue(_NoopEventTracker()),
          ],
          child: ScreenUtilInit(
            designSize: AppScreenUtils.designSize,
            builder: (_, _) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: ShortVideoItem(
                  drama: DramaCard(dramaId: 'd_1', title: 'Vương Quốc Bí Mật'),
                  episodeNo: 5,
                  isActive: false,
                  showFullDramaButton: false,
                  sourceScreen: 'player',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Remove Ads button visible for non-VIP
      final removeAdsBtn = find.byKey(const ValueKey('player_remove_ads_button'));
      expect(removeAdsBtn, findsOneWidget);

      // Tap Remove Ads -> dismiss main VIP popup -> Gift Offer popup opens
      await tester.tap(removeAdsBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('premium_upgrade_close_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(VipGiftOfferScreen), findsOneWidget);

      // Tap Gift Offer CTA immediately (before 4s close button even appears!)
      await tester.tap(find.byKey(const ValueKey('vip_gift_cta_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Popup Gift MUST auto-close AND Remove Ads button MUST immediately disappear
      expect(find.byType(VipGiftOfferScreen), findsNothing);
      expect(removeAdsBtn, findsNothing);

      // Flush AppToast timer cleanly
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    'Locked ShortVideoItem automatically clears paywall and retries playback as soon as user becomes VIP',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeDramaApi = _PaywallThenPlayDramaApiService(shouldLock: true);
      final container = ProviderContainer(
        overrides: [
          dramaApiServiceProvider.overrideWithValue(fakeDramaApi),
          eventTrackerProvider.overrideWithValue(_NoopEventTracker()),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: ScreenUtilInit(
            designSize: AppScreenUtils.designSize,
            builder: (_, _) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: ShortVideoItem(
                  drama: DramaCard(dramaId: 'd_locked', title: 'Locked Drama'),
                  episodeNo: 6,
                  isActive: true,
                  showFullDramaButton: false,
                  sourceScreen: 'player',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Episode 6 is locked -> paywall shown
      expect(fakeDramaApi.playCalls, 1);
      expect(find.byKey(const ValueKey('unlock_upgrade_vip_button')), findsOneWidget);

      // Now user upgrades to VIP and server unlocks episode
      fakeDramaApi.shouldLock = false;
      container.read(walletProvider.notifier).applyIapVerifyResponse(
            const {'is_vip': true},
            fallbackIsVip: true,
          );
      container.read(userWalletProvider.notifier).syncFromApi(isVip: true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Paywall cleared and /play retried automatically
      expect(find.byKey(const ValueKey('unlock_upgrade_vip_button')), findsNothing);
      expect(fakeDramaApi.playCalls, greaterThanOrEqualTo(2));
    },
  );
}
