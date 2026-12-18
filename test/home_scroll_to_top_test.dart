import 'package:d202_shortdrama/core/constants/app_constants.dart';
import 'package:d202_shortdrama/core/di/injection.dart';
import 'package:d202_shortdrama/core/l10n/app_l10n.dart';
import 'package:d202_shortdrama/core/utils/screen_utils.dart';
import 'package:d202_shortdrama/models/drama_card.dart';
import 'package:d202_shortdrama/models/home_response.dart';
import 'package:d202_shortdrama/providers/app_providers.dart';
import 'package:d202_shortdrama/screens/home/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSessionNotifier extends SessionNotifier {
  @override
  Future<SessionState> build() async {
    return const SessionState(
      isInitialized: true,
      loadedLang: 'vi',
    );
  }

  @override
  Future<void> refreshSession() async {}
}

class _FakeHomeNotifier extends HomeNotifier {
  final HomeState initialState;

  _FakeHomeNotifier(this.initialState);

  @override
  Future<HomeState> build() async => initialState;

  @override
  Future<void> fetchHome(String lang) async {}

  @override
  Future<void> loadMoreRecommended({String? lang}) async {}
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppConstants.selectedLanguageCode = 'vi';
    await setupDependencies();
  });

  test('All language packs include a non-empty scroll_to_top label', () {
    for (final pack in AppStrings.allPacks) {
      final value = pack.ui['scroll_to_top']?.trim() ?? '';
      expect(
        value,
        isNotEmpty,
        reason: 'Missing scroll_to_top localization in pack "${pack.code}"',
      );
    }
  });

  testWidgets(
    'HomeScreen scroll-to-top button stays hidden until scrolled past 2 pages, appears top-center, and scrolls back to top on tap',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final dramas = List<DramaCard>.generate(
        60,
        (i) => DramaCard(
          dramaId: 'drama_$i',
          title: 'Short Drama #${i + 1}',
        ),
      );
      final fakeHomeState = HomeState(
        homeData: HomeResponse(recommended: dramas),
        recommendedDramas: dramas,
        loadedLang: 'vi',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(_FakeSessionNotifier.new),
            homeProvider.overrideWith(() => _FakeHomeNotifier(fakeHomeState)),
          ],
          child: ScreenUtilInit(
            designSize: AppScreenUtils.designSize,
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (context, child) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(body: child),
            ),
            child: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final buttonFinder = find.byKey(const ValueKey('home_scroll_to_top_button'));
      final opacityFinder = find.descendant(
        of: buttonFinder,
        matching: find.byType(AnimatedOpacity),
      );
      final ignorePointerFinder = find.descendant(
        of: buttonFinder,
        matching: find.byType(IgnorePointer),
      );
      final scrollView = tester.widget<CustomScrollView>(
        find.byType(CustomScrollView),
      );
      final controller = scrollView.controller!;
      final viewportHeight = controller.position.viewportDimension;

      expect(controller.position.maxScrollExtent, greaterThan(viewportHeight * 2.5));

      // 1. Initially at top -> hidden & non-interactive
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 0.0);
      expect(tester.widget<IgnorePointer>(ignorePointerFinder).ignoring, isTrue);

      // 2. Scrolled 1.5 pages -> still hidden
      controller.jumpTo(viewportHeight * 1.5);
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 0.0);
      expect(tester.widget<IgnorePointer>(ignorePointerFinder).ignoring, isTrue);

      // 3. Scrolled exactly 2.0 pages -> still hidden (threshold is strictly past 2 pages)
      controller.jumpTo(viewportHeight * 2.0);
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 0.0);
      expect(tester.widget<IgnorePointer>(ignorePointerFinder).ignoring, isTrue);

      // 4. Scrolled past 2 pages -> visible at top-center
      controller.jumpTo(viewportHeight * 2.0 + 48);
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 1.0);
      expect(tester.widget<IgnorePointer>(ignorePointerFinder).ignoring, isFalse);

      final screenRect = tester.getRect(find.byType(HomeScreen));
      final buttonRect = tester.getRect(buttonFinder);
      expect(
        (buttonRect.center.dx - screenRect.center.dx).abs(),
        lessThanOrEqualTo(2.0),
      );
      expect(buttonRect.top, lessThan(screenRect.top + 80));

      // 5. Scrolling back up to <= 2 pages hides the button automatically
      controller.jumpTo(viewportHeight * 1.8);
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 0.0);
      expect(tester.widget<IgnorePointer>(ignorePointerFinder).ignoring, isTrue);

      // 6. Scroll past 2 pages again and tap button -> scrolls smoothly to top & hides
      controller.jumpTo(viewportHeight * 2.5);
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 1.0);
      expect(tester.widget<IgnorePointer>(ignorePointerFinder).ignoring, isFalse);

      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();
      expect(controller.offset, closeTo(0.0, 0.1));
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, 0.0);
      expect(tester.widget<IgnorePointer>(ignorePointerFinder).ignoring, isTrue);
    },
  );
}
