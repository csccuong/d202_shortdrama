import 'dart:async';

import 'package:d202_shortdrama/core/constants/app_constants.dart';
import 'package:d202_shortdrama/core/di/injection.dart';
import 'package:d202_shortdrama/core/l10n/app_l10n.dart';
import 'package:d202_shortdrama/core/utils/screen_utils.dart';
import 'package:d202_shortdrama/core/utils/vip_package_helper.dart';
import 'package:d202_shortdrama/models/iap_models.dart';
import 'package:d202_shortdrama/providers/app_providers.dart';
import 'package:d202_shortdrama/services/api/event_tracker_service.dart';
import 'package:d202_shortdrama/services/iap_service.dart';
import 'package:d202_shortdrama/widgets/home_collapsible_ad.dart';
import 'package:d202_shortdrama/widgets/premium_upgrade_dialog.dart';
import 'package:d202_shortdrama/widgets/vip_gift_offer_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeInAppPurchase extends Fake implements InAppPurchase {
  final StreamController<List<PurchaseDetails>> _streamCtrl =
      StreamController<List<PurchaseDetails>>.broadcast();

  List<ProductDetails> productsToReturn = [];
  Set<String> lastQueriedIds = {};
  ProductDetails? lastPurchasedProduct;

  @override
  Stream<List<PurchaseDetails>> get purchaseStream => _streamCtrl.stream;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<ProductDetailsResponse> queryProductDetails(
    Set<String> identifiers,
  ) async {
    lastQueriedIds = identifiers;
    return ProductDetailsResponse(
      productDetails:
          productsToReturn.where((p) => identifiers.contains(p.id)).toList(),
      notFoundIDs: const [],
    );
  }

  @override
  Future<bool> buyNonConsumable({required PurchaseParam purchaseParam}) async {
    lastPurchasedProduct = purchaseParam.productDetails;
    return true;
  }

  @override
  Future<void> completePurchase(PurchaseDetails purchase) async {}

  void emitPurchases(List<PurchaseDetails> updates) => _streamCtrl.add(updates);

  Future<void> close() => _streamCtrl.close();
}

class _NoopEventTracker extends Fake implements DramaEventTracker {
  final List<({String event, String sourceScreen, Map<String, dynamic>? props})>
      tracked = [];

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
    tracked.add((event: event, sourceScreen: sourceScreen, props: props));
  }
}

class _SpyAccountNotifier extends AccountNotifier {
  String? lastPurchasedProductId;
  bool? lastPreferFreeTrial;
  IapPurchaseOutcome outcomeToReturn = IapPurchaseOutcome.success;

  @override
  AccountState build() {
    return AccountState(
      iapCatalog: const IapCatalog(
        subscriptions: IapCatalog.defaultVipSubscriptions,
      ),
      storeProducts: {
        IapCatalog.weeklySaleProductId: ProductDetails(
          id: IapCatalog.weeklySaleProductId,
          title: 'Exclusive VIP Gift',
          description: '3 days free trial',
          price: '139.000 ₫',
          rawPrice: 139000,
          currencyCode: 'VND',
          currencySymbol: '₫',
        ),
      },
    );
  }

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
    lastPurchasedProductId = productId;
    lastPreferFreeTrial = preferFreeTrial;
    return IapPurchaseResult(
      outcome: outcomeToReturn,
      productId: productId,
    );
  }
}

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppConstants.selectedLanguageCode = 'vi';
    AppConstants.isPremiumUser.value = false;
    await setupDependencies();
  });

  test('All 13 language packs include complete vip_gift_* translations', () {
    const requiredKeys = [
      'vip_gift_badge',
      'vip_gift_title_line1',
      'vip_gift_title_line2',
      'vip_gift_subtitle',
      'vip_gift_feat_unlock',
      'vip_gift_feat_no_ads',
      'vip_gift_feat_vip',
      'vip_gift_today',
      'vip_gift_cta',
      'vip_gift_renewal_android',
      'vip_gift_renewal_ios',
      'vip_gift_maybe_later',
      'vip_gift_plan_name',
    ];

    for (final pack in AppStrings.allPacks) {
      for (final key in requiredKeys) {
        final value = pack.ui[key]?.trim() ?? '';
        expect(
          value,
          isNotEmpty,
          reason: 'Missing "$key" in language pack "${pack.code}"',
        );
      }
      expect(pack.ui['vip_gift_renewal_android'], contains('{price}'));
      expect(pack.ui['vip_gift_renewal_android'], contains('{period}'));
      expect(pack.ui['vip_gift_renewal_ios'], contains('{price}'));
      expect(pack.ui['vip_gift_renewal_ios'], contains('{period}'));
    }
  });

  test(
    'IapService queries weekly.sale, caches paid price for display, and launches free-trial variant when preferFreeTrial is true',
    () async {
      final fakeIap = _FakeInAppPurchase();
      final iapService = IapService(
        iap: fakeIap,
        storePlatformCheck: () => true,
      );
      addTearDown(() async {
        iapService.dispose();
        await fakeIap.close();
      });

      final freeTrialVariant = ProductDetails(
        id: IapCatalog.weeklySaleProductId,
        title: 'Exclusive VIP Gift',
        description: '3 days free trial',
        price: 'Miễn phí',
        rawPrice: 0.0,
        currencyCode: 'VND',
        currencySymbol: '₫',
      );
      final paidBaseVariant = ProductDetails(
        id: IapCatalog.weeklySaleProductId,
        title: 'Exclusive VIP Gift',
        description: 'Weekly base plan',
        price: '139.000 ₫',
        rawPrice: 139000.0,
        currencyCode: 'VND',
        currencySymbol: '₫',
      );
      fakeIap.productsToReturn = [freeTrialVariant, paidBaseVariant];

      await iapService.initialize(
        onVerifyPurchase: (_) async =>
            const IapVerifyResult(verified: true, isVip: true),
      );

      final queried = await iapService.queryCatalogProducts(const IapCatalog());
      expect(fakeIap.lastQueriedIds, contains(IapCatalog.weeklySaleProductId));
      expect(
        queried[IapCatalog.weeklySaleProductId]?.price,
        '139.000 ₫',
      );
      expect(
        iapService.cachedTrialOfferProducts[IapCatalog.weeklySaleProductId]
            ?.rawPrice,
        0.0,
      );

      final buyFuture = iapService.buyProduct(
        IapCatalog.weeklySaleProductId,
        isConsumable: false,
        preferFreeTrial: true,
      );
      await Future<void>.delayed(Duration.zero);
      expect(fakeIap.lastPurchasedProduct?.rawPrice, 0.0);

      fakeIap.emitPurchases([
        PurchaseDetails(
          purchaseID: 'gpa.gift.1',
          productID: IapCatalog.weeklySaleProductId,
          verificationData: PurchaseVerificationData(
            localVerificationData: 'tok_gift',
            serverVerificationData: 'tok_gift',
            source: 'google_play',
          ),
          transactionDate: '1794800000000',
          status: PurchaseStatus.purchased,
        )..pendingCompletePurchase = true,
      ]);

      final result = await buyFuture;
      expect(result.isSuccess, isTrue);
    },
  );

  test(
    'VipPackageHelper excludes weekly.sale from 3-tier list and resolves currency-aware gift pricing',
    () {
      const viLocale = LocaleState(appLanguage: 'vi');
      const enLocale = LocaleState(appLanguage: 'en');
      const catalogWithSale = IapCatalog(
        subscriptions: [
          ...IapCatalog.defaultVipSubscriptions,
          IapCatalog.defaultWeeklySaleSubscription,
        ],
      );

      final standardPackages = VipPackageHelper.resolvePackages(
        catalog: catalogWithSale,
        storeProducts: const {},
        isLoadingCatalog: false,
        locale: viLocale,
      );
      expect(standardPackages.length, 3);
      expect(
        standardPackages.any(
          (p) => p.productId == IapCatalog.weeklySaleProductId,
        ),
        isFalse,
      );

      // Vietnamese fallback (no store product yet)
      final viFallback = VipPackageHelper.resolveWeeklySaleOffer(
        catalog: catalogWithSale,
        storeProducts: const {},
        locale: viLocale,
      );
      expect(viFallback.package.productId, IapCatalog.weeklySaleProductId);
      expect(viFallback.recurringPrice, '139.000 ₫');
      expect(viFallback.zeroPrice, '0 ₫');

      // USD store pricing
      final usdOffer = VipPackageHelper.resolveWeeklySaleOffer(
        catalog: catalogWithSale,
        storeProducts: {
          IapCatalog.weeklySaleProductId: ProductDetails(
            id: IapCatalog.weeklySaleProductId,
            title: 'Exclusive VIP Gift',
            description: 'Weekly sale',
            price: '\$4.99',
            rawPrice: 4.99,
            currencyCode: 'USD',
            currencySymbol: '\$',
          ),
        },
        locale: enLocale,
      );
      expect(usdOffer.recurringPrice, '\$4.99');
      expect(usdOffer.zeroPrice, '\$0');
    },
  );

  testWidgets(
    'Dismissing PremiumUpgradeDialog launches full-screen VipGiftOfferScreen with 4s close delay and purchases weekly.sale',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final spyAccount = _SpyAccountNotifier();
      final eventTracker = _NoopEventTracker();
      bool? flowResult;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountProvider.overrideWith(() => spyAccount),
            eventTrackerProvider.overrideWithValue(eventTracker),
          ],
          child: ScreenUtilInit(
            designSize: AppScreenUtils.designSize,
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (context, child) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Center(
                  child: Builder(
                    builder: (btnCtx) => ElevatedButton(
                      onPressed: () async {
                        flowResult = await PremiumUpgradeDialog.show(
                          btnCtx,
                          closeDelaySeconds: 0,
                          sourceScreen: 'home_popup',
                        );
                      },
                      child: const Text('Open Paywall'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Open main VIP popup
      await tester.tap(find.text('Open Paywall'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(PremiumUpgradeDialog), findsOneWidget);

      // Dismiss main VIP popup -> full-screen VipGiftOfferScreen appears
      await tester.tap(find.byKey(const ValueKey('premium_upgrade_close_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(PremiumUpgradeDialog), findsNothing);
      expect(find.byType(VipGiftOfferScreen), findsOneWidget);

      // Verify compact centered popup card (not full-screen)
      final popupCard = find.byKey(const ValueKey('vip_gift_popup_card'));
      expect(popupCard, findsOneWidget);
      final cardRect = tester.getRect(popupCard);
      expect(cardRect.width, lessThan(390));
      expect(cardRect.height, lessThan(800));

      // Verify Vietnamese popup copy & pricing
      expect(find.text('Tận hưởng VIP'), findsOneWidget);
      expect(find.text('MIỄN PHÍ 3 NGÀY'), findsOneWidget);
      expect(find.text('Mở khóa toàn bộ phim'), findsOneWidget);
      expect(find.text('Không quảng cáo'), findsOneWidget);
      expect(find.text('Trọn vẹn đặc quyền VIP'), findsOneWidget);
      expect(find.text('139.000 ₫ / tuần'), findsOneWidget);
      expect(find.text('0 ₫ hôm nay'), findsOneWidget);
      expect(find.text('Dùng thử VIP miễn phí'), findsOneWidget);

      // Close button & "Để sau" must be hidden before 4s
      final closeBtn = find.byKey(const ValueKey('vip_gift_close_button'));
      final closeOpacityFinder = find.ancestor(
        of: closeBtn,
        matching: find.byType(AnimatedOpacity),
      );
      expect(tester.widget<AnimatedOpacity>(closeOpacityFinder).opacity, 0.0);

      await tester.pump(const Duration(seconds: 3));
      expect(tester.widget<AnimatedOpacity>(closeOpacityFinder).opacity, 0.0);

      // After 4s total -> close button appears
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(milliseconds: 320));
      expect(tester.widget<AnimatedOpacity>(closeOpacityFinder).opacity, 1.0);

      // Tap CTA -> purchases com.lovereels.weekly.sale with preferFreeTrial=true
      await tester.tap(find.byKey(const ValueKey('vip_gift_cta_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(spyAccount.lastPurchasedProductId, IapCatalog.weeklySaleProductId);
      expect(spyAccount.lastPreferFreeTrial, isTrue);
      expect(flowResult, isTrue);
      expect(find.byType(VipGiftOfferScreen), findsNothing);
      expect(
        eventTracker.tracked.any(
          (e) =>
              e.event == 'iap_purchase' &&
              e.sourceScreen == 'home_popup_gift_offer' &&
              e.props?['product_id'] == IapCatalog.weeklySaleProductId,
        ),
        isTrue,
      );

      // Drain AppToast auto-dismiss timer cleanly before teardown.
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets(
    'VipGiftOfferScreen renders without overflow on compact 360x640 screens and closes cleanly after 4s',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      bool? giftResult;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountProvider.overrideWith(_SpyAccountNotifier.new),
          ],
          child: ScreenUtilInit(
            designSize: AppScreenUtils.designSize,
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (context, child) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Builder(
                  builder: (btnCtx) => ElevatedButton(
                    onPressed: () async {
                      giftResult = await VipGiftOfferScreen.show(btnCtx);
                    },
                    child: const Text('Show Gift'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Show Gift'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.byType(VipGiftOfferScreen), findsOneWidget);

      // Wait 4s for close button to reveal and close
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.tap(find.byKey(const ValueKey('vip_gift_close_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(VipGiftOfferScreen), findsNothing);
      expect(giftResult, isFalse);
    },
  );

  testWidgets(
    'VipGiftOfferScreen still opens on dismiss even if caller context unmounts while PremiumUpgradeDialog is open',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final showCallerNotifier = ValueNotifier<bool>(true);
      addTearDown(showCallerNotifier.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            accountProvider.overrideWith(_SpyAccountNotifier.new),
          ],
          child: ScreenUtilInit(
            designSize: AppScreenUtils.designSize,
            minTextAdapt: true,
            splitScreenMode: true,
            builder: (context, child) => MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: ValueListenableBuilder<bool>(
                  valueListenable: showCallerNotifier,
                  builder: (_, showCaller, _) {
                    if (!showCaller) return const SizedBox.shrink();
                    return Builder(
                      builder: (callerCtx) => ElevatedButton(
                        onPressed: () {
                          unawaited(
                            PremiumUpgradeDialog.show(
                              callerCtx,
                              closeDelaySeconds: 0,
                              giftCloseDelaySeconds: 0,
                            ),
                          );
                        },
                        child: const Text('Launch Dialog'),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Launch Dialog'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(PremiumUpgradeDialog), findsOneWidget);

      // Unmount the caller widget while PremiumUpgradeDialog is open
      showCallerNotifier.value = false;
      await tester.pump();

      // Dismiss PremiumUpgradeDialog -> VipGiftOfferScreen must STILL open
      await tester.tap(
        find.byKey(const ValueKey('premium_upgrade_close_button')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(VipGiftOfferScreen), findsOneWidget);
    },
  );

  testWidgets(
    'HomeCollapsibleAd preserves body State when collapsing native_collap',
    (WidgetTester tester) async {
      var initStateCount = 0;

      await tester.pumpWidget(
        ProviderScope(
          child: ScreenUtilInit(
            designSize: AppScreenUtils.designSize,
            builder: (_, _) => MaterialApp(
              home: Scaffold(
                body: HomeCollapsibleAd(
                  debugForcePreview: true,
                  body: _InitCountProbe(onInit: () => initStateCount++),
                  navigationBar: const SizedBox(height: 58),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(initStateCount, 1);

      await tester.tap(
        find.byKey(const Key('home_native_collap_close_button')),
      );
      await tester.pumpAndSettle();

      // Child body must NEVER be unmounted/re-initialized when native_collap collapses
      expect(initStateCount, 1);
    },
  );
}

class _InitCountProbe extends StatefulWidget {
  final VoidCallback onInit;

  const _InitCountProbe({required this.onInit});

  @override
  State<_InitCountProbe> createState() => _InitCountProbeState();
}

class _InitCountProbeState extends State<_InitCountProbe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
