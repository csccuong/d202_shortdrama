import 'package:d202_shortdrama/core/constants/app_constants.dart';
import 'package:d202_shortdrama/core/di/injection.dart';
import 'package:d202_shortdrama/core/l10n/app_l10n.dart';
import 'package:d202_shortdrama/core/utils/screen_utils.dart';
import 'package:d202_shortdrama/models/drama_card.dart';
import 'package:d202_shortdrama/models/iap_models.dart';
import 'package:d202_shortdrama/providers/app_providers.dart';
import 'package:d202_shortdrama/widgets/floating_drama_native_ad.dart';
import 'package:d202_shortdrama/widgets/premium_upgrade_dialog.dart';
import 'package:d202_shortdrama/widgets/short_video_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _StubAccountNotifier extends AccountNotifier {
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
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppConstants.selectedLanguageCode = 'vi';
    AppConstants.isPremiumUser.value = false;
    await setupDependencies();
  });

  tearDown(() {
    AppConstants.isPremiumUser.value = false;
  });

  test('All 13 language packs define player_remove_ads label', () {
    for (final pack in AppStrings.allPacks) {
      final label = pack.ui['player_remove_ads']?.trim() ?? '';
      expect(
        label,
        isNotEmpty,
        reason: 'Missing player_remove_ads in pack "${pack.code}"',
      );
    }
    expect(AppStrings.tr('en', 'player_remove_ads'), 'Remove Ads');
    expect(AppStrings.tr('vi', 'player_remove_ads'), 'Gỡ quảng cáo');
  });

  testWidgets(
    'FloatingDramaNativeAd defaults to exact horizontal and vertical center of screen',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          child: ScreenUtilInit(
            designSize: AppScreenUtils.designSize,
            builder: (_, _) => const MaterialApp(
              home: Scaffold(
                body: Stack(
                  children: [
                    FloatingDramaNativeAd(
                      dramaSlug: 'drama_center_test',
                      debugForcePreview: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final cardFinder =
          find.byKey(const ValueKey('floating_drama_native_ad_card'));
      expect(cardFinder, findsOneWidget);

      final cardRect = tester.getRect(cardFinder);
      expect(cardRect.center.dx, closeTo(390 / 2, 1.5));
      expect(cardRect.center.dy, closeTo(844 / 2, 1.5));
    },
  );

  testWidgets(
    'ShortVideoItem shows Remove Ads button at upper-right, opens PremiumUpgradeDialog on tap, and hides for VIP users',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountProvider.overrideWith(_StubAccountNotifier.new),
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

      final removeAdsBtn = find.byKey(const ValueKey('player_remove_ads_button'));
      expect(removeAdsBtn, findsOneWidget);
      expect(find.text('Gỡ quảng cáo'), findsOneWidget);

      // Docked flush to right edge in upper-right area below top header
      final btnRect = tester.getRect(removeAdsBtn);
      expect(btnRect.right, closeTo(390.0, 1.0));
      expect(btnRect.top, inInclusiveRange(50.0, 140.0));

      // Tap Remove Ads -> opens PremiumUpgradeDialog
      await tester.tap(removeAdsBtn);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(PremiumUpgradeDialog), findsOneWidget);

      // Dismiss popup & gift popup cleanly
      await tester.tap(
        find.byKey(const ValueKey('premium_upgrade_close_button')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('vip_gift_close_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // VIP user -> Remove Ads button must not render
      AppConstants.isPremiumUser.value = true;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountProvider.overrideWith(_StubAccountNotifier.new),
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
      expect(removeAdsBtn, findsNothing);
    },
  );
}
