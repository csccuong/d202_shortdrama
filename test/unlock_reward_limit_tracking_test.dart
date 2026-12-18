import 'package:dio/dio.dart';
import 'package:d202_shortdrama/core/constants/app_constants.dart';
import 'package:d202_shortdrama/core/di/injection.dart';
import 'package:d202_shortdrama/core/helper/firebase_helper.dart';
import 'package:d202_shortdrama/core/l10n/app_l10n.dart';
import 'package:d202_shortdrama/core/network/drama_dio_interceptor.dart';
import 'package:d202_shortdrama/core/utils/screen_utils.dart';
import 'package:d202_shortdrama/models/drama_card.dart';
import 'package:d202_shortdrama/models/play_response.dart';
import 'package:d202_shortdrama/providers/app_providers.dart';
import 'package:d202_shortdrama/services/api/drama_api_service.dart';
import 'package:d202_shortdrama/services/api/event_tracker_service.dart';
import 'package:d202_shortdrama/services/firebase_remote_config_service.dart';
import 'package:d202_shortdrama/services/shared_preference_service.dart';
import 'package:d202_shortdrama/widgets/short_video_item.dart';
import 'package:d202_shortdrama/widgets/unlock_reward_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeLockedDramaApiService extends Fake implements DramaApiService {
  final Map<String, dynamic> paywallPayload;

  _FakeLockedDramaApiService(this.paywallPayload);

  @override
  Future<PlayResponse> playEpisode(
    String dramaId,
    int epNo, {
    String lang = 'en',
  }) async {
    final reqOptions = RequestOptions(path: '/v1/dramas/$dramaId/episodes/$epNo/play');
    throw DramaPaywallException(
      requestOptions: reqOptions,
      response: Response(
        requestOptions: reqOptions,
        statusCode: 402,
        data: {'data': paywallPayload},
      ),
      paywallData: paywallPayload,
    );
  }
}

class _SpyEventTracker extends Fake implements DramaEventTracker {
  final List<
      ({
        String event,
        String dramaId,
        int episodeNumber,
        String sourceScreen,
        Map<String, dynamic>? props,
      })> events = [];

  @override
  void track(
    String event, {
    String dramaId = '',
    int episodeNumber = 0,
    int positionSec = 0,
    int watchedSec = 0,
    String sourceScreen = '',
    Map<String, dynamic>? props,
  }) {
    events.add((
      event: event,
      dramaId: dramaId,
      episodeNumber: episodeNumber,
      sourceScreen: sourceScreen,
      props: props,
    ));
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferenceService.resetForTesting();
    FirebaseRemoteConfigService.debugOverrides = null;
    FirebaseHelper.debugEventObserver = null;
    AppConstants.selectedLanguageCode = 'vi';
    AppConstants.isPremiumUser.value = false;
    await setupDependencies();
  });

  tearDown(() {
    FirebaseRemoteConfigService.debugOverrides = null;
    FirebaseHelper.debugEventObserver = null;
    SharedPreferenceService.resetForTesting();
  });

  test('Remote Config default reward_number is 3 and all 13 locales define daily_ad_limit_reached', () {
    expect(FirebaseRemoteConfigService.rewardNumberLimit, 3);
    FirebaseRemoteConfigService.debugOverrides = {
      FirebaseRemoteConfigService.reward_number: 5,
    };
    expect(FirebaseRemoteConfigService.rewardNumberLimit, 5);

    for (final pack in AppStrings.allPacks) {
      final text = pack.ui['daily_ad_limit_reached']?.trim() ?? '';
      expect(text, isNotEmpty, reason: 'Missing daily_ad_limit_reached in ${pack.code}');
      expect(text, contains('{remaining}'));
      expect(text, contains('{limit}'));
    }
  });

  test('UnlockOptions.resolveEffectiveAdQuota enforces reward_number cap and merges server + local usage', () {
    final freshOpts = UnlockOptions(
      allowAdUnlock: true,
      adUnlocksRemainingToday: 10,
      adUnlockDailyLimit: 10,
    );
    expect(
      freshOpts.resolveEffectiveAdQuota(remoteLimit: 3, localUsedToday: 0),
      (remaining: 3, limit: 3),
    );
    expect(
      freshOpts.resolveEffectiveAdQuota(remoteLimit: 3, localUsedToday: 1),
      (remaining: 2, limit: 3),
    );
    expect(
      freshOpts.resolveEffectiveAdQuota(remoteLimit: 3, localUsedToday: 3),
      (remaining: 0, limit: 3),
    );

    // Server already recorded 2 ad unlocks even if local storage was cleared
    final serverUsed2 = UnlockOptions(
      allowAdUnlock: true,
      adUnlocksRemainingToday: 8,
      adUnlockDailyLimit: 10,
    );
    expect(
      serverUsed2.resolveEffectiveAdQuota(remoteLimit: 3, localUsedToday: 0),
      (remaining: 1, limit: 3),
    );

    // Remote Config set to 0 disables ad unlock completely
    expect(
      freshOpts.resolveEffectiveAdQuota(remoteLimit: 0, localUsedToday: 0),
      (remaining: 0, limit: 0),
    );
  });

  test('SharedPreferenceService daily reward unlock count persists for today and resets next day', () async {
    final day1 = DateTime(2026, 12, 9, 12, 0);
    final day2 = DateTime(2026, 12, 10, 0, 5);

    expect(await SharedPreferenceService.getDailyRewardUnlockCount(now: day1), 0);
    expect(
      await SharedPreferenceService.incrementDailyRewardUnlockCount(now: day1),
      1,
    );
    expect(
      await SharedPreferenceService.incrementDailyRewardUnlockCount(now: day1),
      2,
    );
    expect(await SharedPreferenceService.getDailyRewardUnlockCount(now: day1), 2);
    // Next calendar day resets automatically
    expect(await SharedPreferenceService.getDailyRewardUnlockCount(now: day2), 0);
  });

  testWidgets(
    'UnlockRewardOverlay shows 3/3 under reward_number=3 and hides Watch Ad button when 0/3 reached',
    (WidgetTester tester) async {
      const locale = LocaleState(appLanguage: 'vi');
      final serverOpts = UnlockOptions(
        allowAdUnlock: true,
        adUnlocksRemainingToday: 10,
        adUnlockDailyLimit: 10,
      );

      // 1. Default reward_number = 3 -> displays 3/3 (not 10/10)
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: AppScreenUtils.designSize,
          builder: (_, _) => MaterialApp(
            home: Scaffold(
              body: UnlockRewardOverlay(
                coverUrl: '',
                episodeNo: 6,
                blockReason: 'EPISODE_LOCKED',
                options: serverOpts,
                isUnlocking: false,
                locale: locale,
                onUnlockWithAd: () {},
                onOpenRewardsOrVip: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('3/3'), findsOneWidget);
      expect(find.text('10/10'), findsNothing);
      expect(find.byKey(const ValueKey('unlock_watch_ad_button')), findsOneWidget);
      expect(find.byKey(const ValueKey('unlock_daily_limit_pill')), findsNothing);

      // 2. When 3/3 used -> effectiveRemainingToday = 0 -> hides Watch Ad & shows 0/3 pill
      await tester.pumpWidget(
        ScreenUtilInit(
          designSize: AppScreenUtils.designSize,
          builder: (_, _) => MaterialApp(
            home: Scaffold(
              body: UnlockRewardOverlay(
                coverUrl: '',
                episodeNo: 6,
                blockReason: 'EPISODE_LOCKED',
                options: serverOpts,
                effectiveRemainingToday: 0,
                effectiveDailyLimit: 3,
                isUnlocking: false,
                locale: locale,
                onUnlockWithAd: () {},
                onOpenRewardsOrVip: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('unlock_watch_ad_button')), findsNothing);
      expect(find.byKey(const ValueKey('unlock_daily_limit_pill')), findsOneWidget);
      expect(find.textContaining('0/3'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('unlock_upgrade_vip_button')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'ShortVideoItem tracks show_unlock_popup once, click_watch_ads on Watch Ad tap, and click_upgrade_vip on VIP tap',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final firebaseEvents = <({String name, Map<String, Object>? params})>[];
      FirebaseHelper.debugEventObserver = (name, params) {
        firebaseEvents.add((name: name, params: params));
      };
      final spyTracker = _SpyEventTracker();
      final fakeApi = _FakeLockedDramaApiService({
        'drama_id': 'drama_99',
        'episode_number': 6,
        'is_locked': true,
        'block_reason': 'EPISODE_LOCKED',
        'unlock_options': {
          'allow_ad_unlock': true,
          'ad_unlocks_remaining_today': 10,
          'ad_unlock_daily_limit': 10,
        },
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            dramaApiServiceProvider.overrideWithValue(fakeApi),
            eventTrackerProvider.overrideWithValue(spyTracker),
          ],
          child: ScreenUtilInit(
            designSize: AppScreenUtils.designSize,
            builder: (_, _) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: ShortVideoItem(
                  drama: DramaCard(dramaId: 'drama_99', title: 'Test Drama'),
                  episodeNo: 6,
                  isActive: true,
                  requiredUnlockEpisode: 5,
                  sourceScreen: 'player',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Popup shown with 3/3 quota and show_unlock_popup tracked exactly once
      expect(find.byType(UnlockRewardOverlay), findsOneWidget);
      expect(find.text('3/3'), findsOneWidget);
      expect(
        firebaseEvents.where((e) => e.name == 'show_unlock_popup').length,
        1,
      );
      expect(
        firebaseEvents.firstWhere((e) => e.name == 'show_unlock_popup').params,
        containsPair('reward_remaining', 3),
      );
      expect(
        firebaseEvents.firstWhere((e) => e.name == 'show_unlock_popup').params,
        containsPair('reward_limit', 3),
      );
      expect(
        spyTracker.events.where((e) => e.event == 'show_unlock_popup').length,
        1,
      );

      // Tap Watch Ad button -> tracks click_watch_ads (and does NOT re-track show_unlock_popup)
      await tester.tap(find.byKey(const ValueKey('unlock_watch_ad_button')));
      await tester.pump();
      expect(
        firebaseEvents.where((e) => e.name == 'click_watch_ads').length,
        1,
      );
      expect(
        spyTracker.events.where((e) => e.event == 'click_watch_ads').length,
        1,
      );
      expect(
        firebaseEvents.where((e) => e.name == 'show_unlock_popup').length,
        1,
      );

      // Tap Upgrade VIP button -> tracks click_upgrade_vip
      await tester.tap(find.byKey(const ValueKey('unlock_upgrade_vip_button')));
      await tester.pump();
      expect(
        firebaseEvents.where((e) => e.name == 'click_upgrade_vip').length,
        1,
      );
      expect(
        spyTracker.events.where((e) => e.event == 'click_upgrade_vip').length,
        1,
      );

      // Drain AppToast timer cleanly before teardown
      await tester.pump(const Duration(seconds: 3));
    },
  );
}
