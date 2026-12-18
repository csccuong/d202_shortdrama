import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ads/placement/show_placement_ad.dart';
import '../core/constants/app_constants.dart';
import '../core/utils/screen_utils.dart';
import '../core/utils/vip_package_helper.dart';
import '../providers/app_providers.dart';
import 'iap_subscription_footer.dart';

/// Compact centered Exclusive VIP Gift popup (`com.lovereels.weekly.sale` — 3 days free trial)
/// presented when the user dismisses the main VIP plan popup without subscribing.
class VipGiftOfferScreen extends ConsumerStatefulWidget {
  static const int defaultCloseDelaySeconds = 4;

  final int closeDelaySeconds;
  final String sourceScreen;

  const VipGiftOfferScreen({
    super.key,
    this.closeDelaySeconds = defaultCloseDelaySeconds,
    this.sourceScreen = 'home_popup_gift_offer',
  });

  static Future<bool> show(
    BuildContext context, {
    int closeDelaySeconds = defaultCloseDelaySeconds,
    String sourceScreen = 'home_popup_gift_offer',
  }) {
    return showWithNavigator(
      Navigator.of(context, rootNavigator: true),
      closeDelaySeconds: closeDelaySeconds,
      sourceScreen: sourceScreen,
    );
  }

  static Future<bool> showWithNavigator(
    NavigatorState navigator, {
    int closeDelaySeconds = defaultCloseDelaySeconds,
    String sourceScreen = 'home_popup_gift_offer',
  }) async {
    if (!navigator.mounted) return false;
    final result = await navigator.push<bool>(
      PageRouteBuilder<bool>(
        opaque: false,
        barrierDismissible: false,
        barrierLabel: 'VipGiftOffer',
        barrierColor: AppColors.overlayHeavy,
        transitionDuration: const Duration(milliseconds: 250),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (_, _, _) => VipGiftOfferScreen(
          closeDelaySeconds: closeDelaySeconds.clamp(0, 15),
          sourceScreen: sourceScreen,
        ),
        transitionsBuilder: (_, animation, _, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
    return result ?? false;
  }

  @override
  ConsumerState<VipGiftOfferScreen> createState() => _VipGiftOfferScreenState();
}

class _VipGiftOfferScreenState extends ConsumerState<VipGiftOfferScreen>
    with TickerProviderStateMixin {
  late final AnimationController _giftMotionCtrl;
  late final AnimationController _shimmerCtrl;
  Timer? _closeRevealTimer;
  VoidCallback? _releaseOpenAdSuppression;
  bool _canClose = false;
  bool _didClose = false;

  @override
  void initState() {
    super.initState();
    _releaseOpenAdSuppression = suppressAppOpenAdsOnResume();

    _giftMotionCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();

    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    if (widget.closeDelaySeconds <= 0) {
      _canClose = true;
    } else {
      _closeRevealTimer = Timer(
        Duration(seconds: widget.closeDelaySeconds),
        () {
          if (mounted) {
            setState(() => _canClose = true);
          }
        },
      );
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final accState = ref.read(accountProvider);
      if ((accState.iapCatalog == null || accState.storeProducts.isEmpty) &&
          !accState.isLoadingCatalog) {
        unawaited(
          ref
              .read(accountProvider.notifier)
              .fetchIapCatalog(lang: ref.read(localeProvider).appLanguage),
        );
      }
    });
  }

  @override
  void dispose() {
    _closeRevealTimer?.cancel();
    _closeRevealTimer = null;
    _giftMotionCtrl.dispose();
    _shimmerCtrl.dispose();
    _releaseOpenAdSuppression?.call();
    _releaseOpenAdSuppression = null;
    super.dispose();
  }

  void _closeScreen(bool purchased) {
    if (_didClose || !mounted) return;
    _didClose = true;
    if (!purchased && ref.read(accountProvider).isPurchasing) {
      ref.read(accountProvider.notifier).cancelPendingPurchase();
    }
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop(purchased);
    } else {
      final rootNav = Navigator.of(context, rootNavigator: true);
      if (rootNav.canPop()) {
        rootNav.pop(purchased);
      }
    }
  }

  Future<void> _onClaimOffer(
    WeeklySaleOfferDisplay offer,
    LocaleState locale,
  ) async {
    final purchased = await VipPackageHelper.purchaseSubscription(
      context: context,
      ref: ref,
      package: offer.package,
      locale: locale,
      sourceScreen: widget.sourceScreen,
      preferFreeTrial: true,
    );
    if (!mounted) return;
    final becameVip = purchased ||
        ref.read(userWalletProvider).isVip ||
        ref.read(walletProvider).isVip ||
        AppConstants.isPremiumUser.value;
    if (becameVip) {
      _closeScreen(true);
    }
  }

  String _buildRenewalDisclosure(
    WeeklySaleOfferDisplay offer,
    LocaleState locale,
  ) {
    final key = AppScreenUtils.isIOS
        ? 'vip_gift_renewal_ios'
        : 'vip_gift_renewal_android';
    return locale
        .tr(key)
        .replaceAll('{price}', offer.recurringPrice)
        .replaceAll('{period}', offer.package.periodLabel);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      userWalletProvider.select((s) => s.isVip),
      (prev, isVip) {
        if (isVip && prev != true) {
          _closeScreen(true);
        }
      },
    );
    ref.listen<bool>(
      walletProvider.select((s) => s.isVip),
      (prev, isVip) {
        if (isVip && prev != true) {
          _closeScreen(true);
        }
      },
    );

    final locale = ref.watch(localeProvider);
    final accountState = ref.watch(accountProvider);
    final offer = VipPackageHelper.resolveWeeklySaleOffer(
      catalog: accountState.iapCatalog,
      storeProducts: accountState.storeProducts,
      locale: locale,
    );

    return PopScope(
      canPop: _canClose,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop && result != true && ref.read(accountProvider).isPurchasing) {
          ref.read(accountProvider.notifier).cancelPendingPurchase();
        }
      },
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              physics: AppScreenUtils.adaptiveScrollPhysics,
              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 20.h),
              child: Material(
                color: Colors.transparent,
                child: Container(
                  key: const ValueKey('vip_gift_popup_card'),
                  width: double.infinity,
                  constraints: BoxConstraints(maxWidth: 368.w),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24.r),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.36, 1.0],
                      colors: [
                        Color(0xFF0A2414),
                        Color(0xFF07170E),
                        Color(0xFF050F09),
                      ],
                    ),
                    border: Border.all(
                      color: const Color(0xFF33DF6D).withValues(alpha: 0.72),
                      width: 1.25,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryBright.withValues(alpha: 0.18),
                        blurRadius: 28,
                        spreadRadius: 1,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.55),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    children: [
                      // Soft ambient emerald halo behind the gift box
                      Positioned(
                        top: -28.h,
                        left: 0,
                        right: 0,
                        height: 210.h,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: const Alignment(0, 0.12),
                                radius: 0.78,
                                colors: [
                                  const Color(0xFF28D860)
                                      .withValues(alpha: 0.24),
                                  const Color(0xFF157A36)
                                      .withValues(alpha: 0.08),
                                  Colors.transparent,
                                ],
                                stops: const [0.0, 0.52, 1.0],
                              ),
                            ),
                          ),
                        ),
                      ),

                      // Main compact popup content
                      Padding(
                        padding: EdgeInsets.fromLTRB(18.w, 18.h, 18.w, 18.h),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // Animated Gift Box + Filmstrip + Clapperboard + VIP Card Hero
                            _AnimatedVipGiftHero(
                              motionListenable: _giftMotionCtrl,
                              shimmerListenable: _shimmerCtrl,
                            ),

                            SizedBox(height: 6.h),

                            // Headline: Enjoy VIP / FREE FOR 3 DAYS (italic lime-emerald)
                            Text(
                              locale.tr('vip_gift_title_line1'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 22.sp.clamp(19.0, 26.0),
                                fontWeight: FontWeight.w800,
                                height: 1.15,
                                letterSpacing: -0.2,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            ShaderMask(
                              shaderCallback: (bounds) => const LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xFFBDFD7B),
                                  Color(0xFF72F56B),
                                ],
                              ).createShader(bounds),
                              child: Text(
                                locale.tr('vip_gift_title_line2'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 25.sp.clamp(22.0, 29.0),
                                  fontWeight: FontWeight.w900,
                                  fontStyle: FontStyle.italic,
                                  height: 1.18,
                                  letterSpacing: 0.3,
                                  shadows: [
                                    Shadow(
                                      color: AppColors.primary
                                          .withValues(alpha: 0.32),
                                      blurRadius: 14,
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            SizedBox(height: 8.h),

                            // Subtitle
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6.w),
                              child: Text(
                                locale.tr('vip_gift_subtitle'),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textPrimary
                                      .withValues(alpha: 0.80),
                                  fontSize: 12.sp.clamp(11.0, 14.0),
                                  fontWeight: FontWeight.w400,
                                  height: 1.35,
                                ),
                              ),
                            ),

                            SizedBox(height: 16.h),

                            // 3 Feature Cards
                            IntrinsicHeight(
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: _GiftFeatureCard(
                                      icon: const _EmeraldClapperIcon(),
                                      label: locale.tr('vip_gift_feat_unlock'),
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: _GiftFeatureCard(
                                      icon: const _EmeraldNoAdsIcon(),
                                      label: locale.tr('vip_gift_feat_no_ads'),
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: _GiftFeatureCard(
                                      icon: const _EmeraldCrownIcon(),
                                      label: locale.tr('vip_gift_feat_vip'),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            SizedBox(height: 16.h),

                            // Price Comparison Line: ~~139.000 ₫ / tuần~~ 0 ₫ hôm nay
                            Wrap(
                              alignment: WrapAlignment.center,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 10.w,
                              runSpacing: 4.h,
                              children: [
                                Text(
                                  '${offer.recurringPrice} ${offer.package.periodLabel}',
                                  style: TextStyle(
                                    color: AppColors.textPrimary
                                        .withValues(alpha: 0.72),
                                    fontSize: 13.sp.clamp(12.0, 15.0),
                                    fontWeight: FontWeight.w500,
                                    decoration: TextDecoration.lineThrough,
                                    decorationColor: AppColors.textPrimary
                                        .withValues(alpha: 0.72),
                                    decorationThickness: 1.3,
                                  ),
                                ),
                                Text(
                                  '${offer.zeroPrice} ${locale.tr('vip_gift_today')}',
                                  style: TextStyle(
                                    color: const Color(0xFF4CF77E),
                                    fontSize: 16.sp.clamp(15.0, 19.0),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),

                            SizedBox(height: 12.h),

                            // Primary Shimmer CTA Button with Crown + Label + Chevron
                            _ShimmerCtaButton(
                              key: const ValueKey('vip_gift_cta_button'),
                              label: locale.tr('vip_gift_cta'),
                              isLoading: accountState.isPurchasing,
                              shimmerListenable: _shimmerCtrl,
                              onTap: accountState.isPurchasing
                                  ? null
                                  : () => unawaited(
                                        _onClaimOffer(offer, locale),
                                      ),
                            ),

                            SizedBox(height: 11.h),

                            // Auto-renewal disclosure
                            Padding(
                              padding: EdgeInsets.symmetric(horizontal: 4.w),
                              child: Text(
                                _buildRenewalDisclosure(offer, locale),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.textPrimary
                                      .withValues(alpha: 0.76),
                                  fontSize: 11.sp.clamp(10.0, 12.5),
                                  height: 1.38,
                                ),
                              ),
                            ),

                            SizedBox(height: 12.h),

                            // Restore + Legal Links Footer
                            _GiftLegalFooter(
                              locale: locale,
                              isPurchasing: accountState.isPurchasing,
                              onRestore: () => unawaited(() async {
                                final restored = await VipPackageHelper
                                    .restorePurchasesWithFeedback(
                                  context: context,
                                  ref: ref,
                                  locale: locale,
                                );
                                if (restored && mounted) {
                                  _closeScreen(true);
                                }
                              }()),
                            ),
                          ],
                        ),
                      ),

                      // Top-right circular Close X button (appears after 4s)
                      Positioned(
                        top: 12.h,
                        right: 12.w,
                        child: IgnorePointer(
                          ignoring: !_canClose,
                          child: ExcludeSemantics(
                            excluding: !_canClose,
                            child: AnimatedOpacity(
                              opacity: _canClose ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOut,
                              child: AnimatedScale(
                                scale: _canClose ? 1.0 : 0.80,
                                duration: const Duration(milliseconds: 280),
                                curve: Curves.easeOutCubic,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: const Color(0xCC173624),
                                    border: Border.all(
                                      color: const Color(0xFF47F27E)
                                          .withValues(alpha: 0.35),
                                      width: 1.0,
                                    ),
                                  ),
                                  child: Material(
                                    color: AppColors.transparent,
                                    shape: const CircleBorder(),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      key: const ValueKey(
                                        'vip_gift_close_button',
                                      ),
                                      onTap: () => _closeScreen(false),
                                      customBorder: const CircleBorder(),
                                      child: SizedBox(
                                        width: 34.r.clamp(32.0, 40.0),
                                        height: 34.r.clamp(32.0, 40.0),
                                        child: Icon(
                                          Icons.close_rounded,
                                          color: AppColors.textPrimary,
                                          size: 18.sp.clamp(16.0, 21.0),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GiftFeatureCard extends StatelessWidget {
  final Widget icon;
  final String label;

  const _GiftFeatureCard({
    required this.icon,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: const Color(0xFF0A1E13),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: const Color(0xFF286C42),
          width: 0.95,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          icon,
          SizedBox(height: 8.h),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.textPrimary.withValues(alpha: 0.94),
              fontSize: 11.sp.clamp(10.0, 12.5),
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmeraldClapperIcon extends StatelessWidget {
  const _EmeraldClapperIcon();

  @override
  Widget build(BuildContext context) {
    final s = 23.sp.clamp(21.0, 27.0);
    return Icon(
      Icons.movie_creation_outlined,
      color: const Color(0xFF5CF682),
      size: s,
    );
  }
}

class _EmeraldNoAdsIcon extends StatelessWidget {
  const _EmeraldNoAdsIcon();

  @override
  Widget build(BuildContext context) {
    final s = 23.sp.clamp(21.0, 27.0);
    return SizedBox(
      width: s,
      height: s,
      child: CustomPaint(
        painter: _NoAdsCirclePainter(color: const Color(0xFF5CF682)),
      ),
    );
  }
}

class _NoAdsCirclePainter extends CustomPainter {
  final Color color;

  const _NoAdsCirclePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.44;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(c, r, stroke);

    final adPainter = TextPainter(
      text: TextSpan(
        text: 'AD',
        style: TextStyle(
          color: color,
          fontSize: size.width * 0.36,
          fontWeight: FontWeight.w800,
          height: 1.0,
          letterSpacing: -0.3,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    adPainter.paint(
      canvas,
      Offset(c.dx - adPainter.width / 2, c.dy - adPainter.height / 2),
    );

    final slashOffset = r * 0.68;
    canvas.drawLine(
      Offset(c.dx - slashOffset, c.dy - slashOffset),
      Offset(c.dx + slashOffset, c.dy + slashOffset),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _NoAdsCirclePainter oldDelegate) =>
      oldDelegate.color != color;
}

class _EmeraldCrownIcon extends StatelessWidget {
  const _EmeraldCrownIcon();

  @override
  Widget build(BuildContext context) {
    final s = 23.sp.clamp(21.0, 27.0);
    return SizedBox(
      width: s,
      height: s,
      child: CustomPaint(
        painter: _OutlinedCrownPainter(color: const Color(0xFF5CF682)),
      ),
    );
  }
}

class _OutlinedCrownPainter extends CustomPainter {
  final Color color;

  const _OutlinedCrownPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(w * 0.14, h * 0.72)
      ..lineTo(w * 0.10, h * 0.28)
      ..lineTo(w * 0.34, h * 0.50)
      ..lineTo(w * 0.50, h * 0.22)
      ..lineTo(w * 0.66, h * 0.50)
      ..lineTo(w * 0.90, h * 0.28)
      ..lineTo(w * 0.86, h * 0.72)
      ..close();
    canvas.drawPath(path, stroke);

    canvas.drawLine(
      Offset(w * 0.18, h * 0.84),
      Offset(w * 0.82, h * 0.84),
      stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _OutlinedCrownPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _FilledCrownIcon extends StatelessWidget {
  final Color color;
  final double size;

  const _FilledCrownIcon({
    required this.color,
    required this.size,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _FilledCrownPainter(color: color),
      ),
    );
  }
}

class _FilledCrownPainter extends CustomPainter {
  final Color color;

  const _FilledCrownPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final path = Path()
      ..moveTo(w * 0.14, h * 0.74)
      ..lineTo(w * 0.08, h * 0.26)
      ..lineTo(w * 0.34, h * 0.50)
      ..lineTo(w * 0.50, h * 0.18)
      ..lineTo(w * 0.66, h * 0.50)
      ..lineTo(w * 0.92, h * 0.26)
      ..lineTo(w * 0.86, h * 0.74)
      ..close();
    canvas.drawPath(path, fill);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.16, h * 0.80, w * 0.68, h * 0.12),
        Radius.circular(h * 0.06),
      ),
      fill,
    );
  }

  @override
  bool shouldRepaint(covariant _FilledCrownPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ShimmerCtaButton extends StatelessWidget {
  final String label;
  final bool isLoading;
  final Animation<double> shimmerListenable;
  final VoidCallback? onTap;

  const _ShimmerCtaButton({
    super.key,
    required this.label,
    required this.isLoading,
    required this.shimmerListenable,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final height = 48.h.clamp(46.0, 54.0);
    final radius = BorderRadius.circular(26.r);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF34E86A).withValues(alpha: 0.38),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Material(
          color: AppColors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: radius,
            splashColor: AppColors.onPrimary.withValues(alpha: 0.12),
            highlightColor: AppColors.onPrimary.withValues(alpha: 0.06),
            child: Ink(
              height: height,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.0, 0.45, 1.0],
                  colors: [
                    Color(0xFF69FA84),
                    Color(0xFF33E363),
                    Color(0xFF1FC649),
                  ],
                ),
                borderRadius: radius,
                border: Border.all(
                  color: const Color(0xFFB5FFC2).withValues(alpha: 0.55),
                  width: 0.9,
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Subtle top glossy highlight
                  Positioned(
                    top: 0,
                    left: 16.w,
                    right: 16.w,
                    height: height * 0.42,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(26.r),
                          ),
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.24),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Subtle sweeping shimmer band
                  if (!isLoading)
                    AnimatedBuilder(
                      animation: shimmerListenable,
                      builder: (context, _) {
                        final raw = shimmerListenable.value;
                        if (raw > 0.46) return const SizedBox.shrink();
                        final t = Curves.easeInOut.transform(raw / 0.46);
                        final slide = -1.35 + (t * 2.7);
                        return FractionalTranslation(
                          translation: Offset(slide, 0),
                          child: Container(
                            width: double.infinity,
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment(-0.5, -1.0),
                                end: Alignment(0.5, 1.0),
                                stops: [0.0, 0.36, 0.50, 0.64, 1.0],
                                colors: [
                                  Colors.transparent,
                                  Color(0x16FFFFFF),
                                  Color(0x52FFFFFF),
                                  Color(0x16FFFFFF),
                                  Colors.transparent,
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                  Center(
                    child: isLoading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: AppColors.onPrimary,
                            ),
                          )
                        : Padding(
                            padding: EdgeInsets.symmetric(horizontal: 14.w),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _FilledCrownIcon(
                                  color: AppColors.onPrimary,
                                  size: 18.sp.clamp(16.0, 21.0),
                                ),
                                SizedBox(width: 8.w),
                                Flexible(
                                  child: Text(
                                    label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.onPrimary,
                                      fontSize: 15.sp.clamp(14.0, 17.0),
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                ),
                                SizedBox(width: 4.w),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.onPrimary,
                                  size: 20.sp.clamp(18.0, 23.0),
                                ),
                              ],
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GiftLegalFooter extends StatelessWidget {
  final LocaleState locale;
  final bool isPurchasing;
  final VoidCallback onRestore;

  const _GiftLegalFooter({
    required this.locale,
    required this.isPurchasing,
    required this.onRestore,
  });

  @override
  Widget build(BuildContext context) {
    final linkStyle = TextStyle(
      color: AppColors.textPrimary.withValues(alpha: 0.72),
      fontSize: 11.sp.clamp(10.0, 12.5),
      fontWeight: FontWeight.w400,
    );
    final dotStyle = TextStyle(
      color: AppColors.textWhite38,
      fontSize: 11.sp.clamp(10.0, 12.5),
    );

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8.w,
      runSpacing: 4.h,
      children: [
        GestureDetector(
          onTap: isPurchasing ? null : onRestore,
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 3.h, horizontal: 2.w),
            child: Text(locale.tr('iap_restore_purchases'), style: linkStyle),
          ),
        ),
        Text('•', style: dotStyle),
        GestureDetector(
          onTap: () => unawaited(
            IapSubscriptionFooter.openLegalDocument(
              context,
              url: AppConstants.termsOfServiceUrl,
              title: locale.tr('menu_terms'),
              fallbackContent: locale.tr('terms_content'),
            ),
          ),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 3.h, horizontal: 2.w),
            child: Text(locale.tr('menu_terms'), style: linkStyle),
          ),
        ),
        Text('•', style: dotStyle),
        GestureDetector(
          onTap: () => unawaited(
            IapSubscriptionFooter.openLegalDocument(
              context,
              url: AppConstants.privacyPolicyUrl,
              title: locale.tr('menu_privacy'),
              fallbackContent: locale.tr('privacy_content'),
            ),
          ),
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 3.h, horizontal: 2.w),
            child: Text(locale.tr('menu_privacy'), style: linkStyle),
          ),
        ),
      ],
    );
  }
}

/// Animated emerald 3D gift box + golden bow + glowing energy ring + cinema
/// clapperboard & filmstrip + overlapping gold-rimmed VIP card + twinkling stars.
class _AnimatedVipGiftHero extends StatelessWidget {
  final Animation<double> motionListenable;
  final Animation<double> shimmerListenable;

  const _AnimatedVipGiftHero({
    required this.motionListenable,
    required this.shimmerListenable,
  });

  @override
  Widget build(BuildContext context) {
    final width = 248.w.clamp(210.0, 276.0);
    final height = 148.h.clamp(124.0, 168.0);

    return SizedBox(
      width: width,
      height: height,
      child: AnimatedBuilder(
        animation: Listenable.merge([motionListenable, shimmerListenable]),
        builder: (context, _) {
          return CustomPaint(
            painter: _VipGiftHeroPainter(
              motionPhase: motionListenable.value,
              shimmerPhase: shimmerListenable.value,
            ),
          );
        },
      ),
    );
  }
}

class _VipGiftHeroPainter extends CustomPainter {
  final double motionPhase;
  final double shimmerPhase;

  const _VipGiftHeroPainter({
    required this.motionPhase,
    required this.shimmerPhase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final twoPi = math.pi * 2;
    final wave = math.sin(motionPhase * twoPi);
    final pulse = 0.5 + 0.5 * math.sin(motionPhase * twoPi - math.pi / 2);

    // 1. Breathing radial emerald aura behind the gift box
    final glowCenter = Offset(w * 0.50, h * 0.52);
    final glowRadius = w * (0.44 + 0.04 * pulse);
    canvas.drawCircle(
      glowCenter,
      glowRadius,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF35E86B).withValues(alpha: 0.34 + 0.14 * pulse),
            const Color(0xFF1DB84C).withValues(alpha: 0.14 + 0.06 * pulse),
            Colors.transparent,
          ],
          stops: const [0.0, 0.52, 1.0],
        ).createShader(Rect.fromCircle(center: glowCenter, radius: glowRadius)),
    );

    // 2. Neon emerald energy ring beneath the gift box
    final ringRect = Rect.fromCenter(
      center: Offset(w * 0.50, h * 0.80),
      width: w * (0.76 + 0.025 * pulse),
      height: h * 0.25,
    );
    canvas.drawOval(
      ringRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0
        ..color = const Color(0xFF35E86B).withValues(alpha: 0.26 + 0.14 * pulse)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawOval(
      ringRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            const Color(0xFF47F27E).withValues(alpha: 0.35),
            const Color(0xFFB5FFC6).withValues(alpha: 0.92),
            const Color(0xFF35E86B).withValues(alpha: 0.55),
            const Color(0xFF8CFFAF).withValues(alpha: 0.88),
            const Color(0xFF47F27E).withValues(alpha: 0.35),
          ],
        ).createShader(ringRect),
    );

    // 3. Cinema filmstrip curving behind the right side of the gift box
    _drawFilmstripAccent(canvas, w, h, wave);

    // 4. Mini glowing clapperboard accent on the left side
    _drawClapperAccent(canvas, w, h, wave);

    // 5. Twinkling 4-point star sparkles around the gift box
    final stars = <({double x, double y, double r, double offset})>[
      (x: 0.21, y: 0.38, r: 9.0, offset: 0.0),
      (x: 0.28, y: 0.22, r: 5.5, offset: 0.28),
      (x: 0.72, y: 0.20, r: 7.0, offset: 0.55),
      (x: 0.80, y: 0.33, r: 4.5, offset: 0.78),
      (x: 0.16, y: 0.68, r: 4.5, offset: 0.42),
    ];
    for (final st in stars) {
      final localWave = math.sin((motionPhase + st.offset) * twoPi);
      final localPulse = 0.5 + 0.5 * localWave;
      final sx = w * st.x;
      final sy = h * st.y + localWave * 3.0;
      final sr = (st.r * (w / 248.0)) * (0.68 + 0.40 * localPulse);
      _drawFourPointStar(
        canvas,
        Offset(sx, sy),
        sr,
        Color.lerp(
          const Color(0xFF54F585),
          const Color(0xFFE7FFE9),
          localPulse,
        )!.withValues(alpha: 0.45 + 0.55 * localPulse),
      );
    }

    // Floating transform shared by gift box
    final floatDy = wave * 4.2;
    final lidBounce = math.max(0.0, math.sin(motionPhase * twoPi)) * 2.2;
    final boxCenter = Offset(w * 0.48, h * 0.56 + floatDy);

    // 6. 3D-Shaded Emerald Gift Box + Sculpted Gold Ribbon & Bow
    canvas.save();
    canvas.translate(boxCenter.dx, boxCenter.dy);

    final boxW = w * 0.36;
    final boxH = h * 0.44;
    final lidW = boxW * 1.12;
    final lidH = boxH * 0.30;
    final ribbonW = boxW * 0.19;

    final bodyRect = Rect.fromCenter(
      center: Offset(0, lidH * 0.34),
      width: boxW,
      height: boxH,
    );
    final bodyRRect = RRect.fromRectAndRadius(
      bodyRect,
      Radius.circular(boxW * 0.11),
    );

    // Box drop shadow
    canvas.drawRRect(
      bodyRRect.shift(const Offset(0, 6)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );

    // Box body with subtle 3D left/right face shading
    canvas.drawRRect(
      bodyRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          stops: [0.0, 0.32, 0.36, 1.0],
          colors: [
            Color(0xFF1F9A49),
            Color(0xFF28B557),
            Color(0xFF16833B),
            Color(0xFF0E612B),
          ],
        ).createShader(bodyRect),
    );

    canvas.save();
    canvas.clipRRect(bodyRRect);
    // Top shadow right below the lid
    canvas.drawRect(
      Rect.fromLTWH(bodyRect.left, bodyRect.top, bodyRect.width, lidH * 0.42),
      Paint()..color = const Color(0xFF062912).withValues(alpha: 0.35),
    );
    // Vertical gold ribbon on box body
    final bodyRibbonLeft = Rect.fromLTWH(
      bodyRect.left + boxW * 0.16,
      bodyRect.top,
      ribbonW * 0.72,
      bodyRect.height,
    );
    canvas.drawRect(
      bodyRibbonLeft,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFE7B652),
            Color(0xFFC48B2D),
          ],
        ).createShader(bodyRibbonLeft),
    );
    final bodyRibbonRight = Rect.fromCenter(
      center: Offset(boxW * 0.14, bodyRect.center.dy),
      width: ribbonW,
      height: bodyRect.height + 2,
    );
    canvas.drawRect(
      bodyRibbonRight,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Color(0xFFC48B2D),
            Color(0xFFFDE396),
            Color(0xFFDA9E3A),
          ],
        ).createShader(bodyRibbonRight),
    );
    canvas.restore();

    // Box rim highlight
    canvas.drawRRect(
      bodyRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF72FA9B).withValues(alpha: 0.48),
    );

    // Lid + Bow (with subtle anticipation lift)
    canvas.save();
    canvas.translate(0, -lidBounce);

    final lidRect = Rect.fromCenter(
      center: Offset(0, bodyRect.top + lidH * 0.06),
      width: lidW,
      height: lidH,
    );
    final lidRRect = RRect.fromRectAndRadius(
      lidRect,
      Radius.circular(lidH * 0.34),
    );

    // Sculpted Gold Bow Loops on top of lid
    final bowBase = Offset(0, lidRect.top + 1);
    final bowStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ribbonW * 0.56
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFF0BD),
          Color(0xFFEAB751),
          Color(0xFFC18527),
        ],
      ).createShader(
        Rect.fromCenter(
          center: Offset(0, bowBase.dy - lidH * 0.85),
          width: boxW * 0.96,
          height: lidH * 2.2,
        ),
      );

    final leftLoop = Path()
      ..moveTo(bowBase.dx - ribbonW * 0.14, bowBase.dy)
      ..cubicTo(
        -boxW * 0.40,
        bowBase.dy + lidH * 0.04,
        -boxW * 0.46,
        bowBase.dy - lidH * 1.26,
        -boxW * 0.16,
        bowBase.dy - lidH * 1.12,
      )
      ..cubicTo(
        -boxW * 0.04,
        bowBase.dy - lidH * 1.04,
        -boxW * 0.02,
        bowBase.dy - lidH * 0.35,
        bowBase.dx,
        bowBase.dy,
      );
    canvas.drawPath(leftLoop, bowStroke);

    final rightLoop = Path()
      ..moveTo(bowBase.dx + ribbonW * 0.14, bowBase.dy)
      ..cubicTo(
        boxW * 0.40,
        bowBase.dy + lidH * 0.04,
        boxW * 0.46,
        bowBase.dy - lidH * 1.26,
        boxW * 0.16,
        bowBase.dy - lidH * 1.12,
      )
      ..cubicTo(
        boxW * 0.04,
        bowBase.dy - lidH * 1.04,
        boxW * 0.02,
        bowBase.dy - lidH * 0.35,
        bowBase.dx,
        bowBase.dy,
      );
    canvas.drawPath(rightLoop, bowStroke);

    // Bow center knot
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, bowBase.dy - 1),
          width: ribbonW * 0.95,
          height: lidH * 0.56,
        ),
        Radius.circular(lidH * 0.22),
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFECB0), Color(0xFFD69B38)],
        ).createShader(
          Rect.fromCenter(
            center: Offset(0, bowBase.dy - 1),
            width: ribbonW,
            height: lidH * 0.6,
          ),
        ),
    );

    // Lid fill
    canvas.drawRRect(
      lidRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF4CF083),
            Color(0xFF21B052),
          ],
        ).createShader(lidRect),
    );

    // Gold ribbons on lid
    canvas.save();
    canvas.clipRRect(lidRRect);
    canvas.drawRect(
      Rect.fromLTWH(
        bodyRect.left + boxW * 0.16,
        lidRect.top,
        ribbonW * 0.72,
        lidRect.height,
      ),
      Paint()..color = const Color(0xFFE7B652),
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(boxW * 0.14, lidRect.center.dy),
        width: ribbonW,
        height: lidRect.height + 2,
      ),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFD09838), Color(0xFFFFE79F), Color(0xFFE1AC48)],
        ).createShader(lidRect),
    );
    canvas.restore();

    canvas.drawRRect(
      lidRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = const Color(0xFF9CFFB8).withValues(alpha: 0.70),
    );

    canvas.restore(); // end lidBounce
    canvas.restore(); // end gift box

    // 7. Overlapping Dark-Obsidian & Gold VIP Card on front-right
    final cardCenter = Offset(w * 0.60, h * 0.61 + floatDy * 0.82);
    final cardTilt = 0.16 - 0.020 * math.sin(motionPhase * twoPi + 0.8);
    final cardW = w * 0.28;
    final cardH = cardW * 0.68;

    canvas.save();
    canvas.translate(cardCenter.dx, cardCenter.dy);
    canvas.rotate(cardTilt);

    final cardRect = Rect.fromCenter(
      center: Offset.zero,
      width: cardW,
      height: cardH,
    );
    final cardRRect = RRect.fromRectAndRadius(
      cardRect,
      Radius.circular(cardH * 0.18),
    );

    canvas.drawRRect(
      cardRRect.shift(const Offset(-2, 5)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawRRect(
      cardRRect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF17261C), Color(0xFF070E09)],
        ).createShader(cardRect),
    );

    // Metallic sheen sweeping across VIP card
    if (shimmerPhase <= 0.52) {
      final st = Curves.easeInOut.transform(shimmerPhase / 0.52);
      final sx = cardRect.left - cardW * 0.4 + st * (cardW * 1.8);
      canvas.save();
      canvas.clipRRect(cardRRect);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(sx, 0),
          width: cardW * 0.42,
          height: cardH * 1.6,
        ),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment(-0.6, -1.0),
            end: Alignment(0.6, 1.0),
            colors: [
              Colors.transparent,
              Color(0x36FCE6A4),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCenter(
              center: Offset(sx, 0),
              width: cardW * 0.42,
              height: cardH * 1.6,
            ),
          ),
      );
      canvas.restore();
    }

    canvas.drawRRect(
      cardRRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFEEB8), Color(0xFFE2B152), Color(0xFFC1882C)],
        ).createShader(cardRect),
    );

    // Gold Crown inside VIP card
    final crownW = cardW * 0.40;
    final crownH = cardH * 0.27;
    final crownTop = -cardH * 0.31;
    final crownPath = Path()
      ..moveTo(-crownW * 0.44, crownTop + crownH)
      ..lineTo(-crownW * 0.50, crownTop + crownH * 0.18)
      ..lineTo(-crownW * 0.16, crownTop + crownH * 0.58)
      ..lineTo(0, crownTop)
      ..lineTo(crownW * 0.16, crownTop + crownH * 0.58)
      ..lineTo(crownW * 0.50, crownTop + crownH * 0.18)
      ..lineTo(crownW * 0.44, crownTop + crownH)
      ..close();
    canvas.drawPath(
      crownPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFECB0), Color(0xFFDAA542)],
        ).createShader(
          Rect.fromLTWH(-crownW / 2, crownTop, crownW, crownH),
        ),
    );

    final vipPainter = TextPainter(
      text: TextSpan(
        text: 'VIP',
        style: TextStyle(
          color: const Color(0xFFFFEFC2),
          fontSize: cardH * 0.35,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.4,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    vipPainter.paint(
      canvas,
      Offset(-vipPainter.width / 2, cardH * 0.04),
    );

    canvas.restore();
  }

  void _drawClapperAccent(Canvas canvas, double w, double h, double wave) {
    canvas.save();
    canvas.translate(w * 0.27, h * 0.61 + wave * 3.0);
    canvas.rotate(-0.22);
    final cw = w * 0.13;
    final ch = cw * 0.84;
    final rect = Rect.fromCenter(center: Offset.zero, width: cw, height: ch);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(cw * 0.14));

    canvas.drawRRect(
      rrect,
      Paint()..color = const Color(0xFF0E2B19).withValues(alpha: 0.85),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF60F68C).withValues(alpha: 0.72),
    );
    // Top bar line
    canvas.drawLine(
      Offset(rect.left, rect.top + ch * 0.28),
      Offset(rect.right, rect.top + ch * 0.28),
      Paint()
        ..color = const Color(0xFF60F68C).withValues(alpha: 0.72)
        ..strokeWidth = 1.1,
    );
    // Tiny play triangle inside clapperboard
    final tri = Path()
      ..moveTo(-cw * 0.09, ch * 0.01)
      ..lineTo(cw * 0.14, ch * 0.14)
      ..lineTo(-cw * 0.09, ch * 0.27)
      ..close();
    canvas.drawPath(
      tri,
      Paint()..color = const Color(0xFF7BFF9F).withValues(alpha: 0.85),
    );
    canvas.restore();
  }

  void _drawFilmstripAccent(Canvas canvas, double w, double h, double wave) {
    canvas.save();
    canvas.translate(w * 0.71, h * 0.50 + wave * 2.5);
    canvas.rotate(0.24);
    final fw = w * 0.19;
    final fh = h * 0.28;
    final rect = Rect.fromCenter(center: Offset.zero, width: fw, height: fh);
    final rrect = RRect.fromRectAndRadius(rect, Radius.circular(6));

    canvas.drawRRect(
      rrect,
      Paint()..color = const Color(0xFF144225).withValues(alpha: 0.52),
    );
    canvas.drawRRect(
      rrect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF4FF280).withValues(alpha: 0.58),
    );
    // Film sprocket holes top & bottom
    final holePaint = Paint()
      ..color = const Color(0xFF69F894).withValues(alpha: 0.60);
    for (var i = 0; i < 4; i++) {
      final hx = rect.left + fw * (0.16 + i * 0.22);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(hx, rect.top + fh * 0.16),
          width: fw * 0.11,
          height: fh * 0.12,
        ),
        holePaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(hx, rect.bottom - fh * 0.16),
          width: fw * 0.11,
          height: fh * 0.12,
        ),
        holePaint,
      );
    }
    canvas.restore();
  }

  void _drawFourPointStar(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
  ) {
    final inner = radius * 0.26;
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(
        center.dx + inner * 0.4,
        center.dy - inner * 0.4,
        center.dx + radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx + inner * 0.4,
        center.dy + inner * 0.4,
        center.dx,
        center.dy + radius,
      )
      ..quadraticBezierTo(
        center.dx - inner * 0.4,
        center.dy + inner * 0.4,
        center.dx - radius,
        center.dy,
      )
      ..quadraticBezierTo(
        center.dx - inner * 0.4,
        center.dy - inner * 0.4,
        center.dx,
        center.dy - radius,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _VipGiftHeroPainter oldDelegate) =>
      oldDelegate.motionPhase != motionPhase ||
      oldDelegate.shimmerPhase != shimmerPhase;
}
