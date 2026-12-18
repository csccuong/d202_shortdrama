import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../core/utils/screen_utils.dart';
import '../models/play_response.dart';
import '../providers/app_providers.dart';
import '../services/firebase_remote_config_service.dart';
import 'drama_network_image.dart';

/// High-CTR paywall / unlock reward overlay shown on locked drama episodes.
class UnlockRewardOverlay extends StatefulWidget {
  final String coverUrl;
  final int episodeNo;
  final String blockReason;
  final UnlockOptions options;
  final int? effectiveRemainingToday;
  final int? effectiveDailyLimit;
  final bool isUnlocking;
  final LocaleState locale;
  final VoidCallback onUnlockWithAd;
  final VoidCallback? onOpenRewardsOrVip;

  const UnlockRewardOverlay({
    super.key,
    required this.coverUrl,
    required this.episodeNo,
    required this.blockReason,
    required this.options,
    this.effectiveRemainingToday,
    this.effectiveDailyLimit,
    required this.isUnlocking,
    required this.locale,
    required this.onUnlockWithAd,
    this.onOpenRewardsOrVip,
  });

  @override
  State<UnlockRewardOverlay> createState() => _UnlockRewardOverlayState();
}

class _UnlockRewardOverlayState extends State<UnlockRewardOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;

  @override
  void initState() {
    super.initState();
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final opts = widget.options;
    final resolvedQuota = opts.resolveEffectiveAdQuota(
      remoteLimit: FirebaseRemoteConfigService.rewardNumberLimit,
    );
    final effectiveRemaining =
        widget.effectiveRemainingToday ?? resolvedQuota.remaining;
    final effectiveLimit = widget.effectiveDailyLimit ?? resolvedQuota.limit;
    final hasAdQuota = opts.allowAdUnlock && effectiveRemaining > 0;
    final isDailyLimitReached = widget.blockReason == 'DAILY_LIMIT_REACHED' ||
        (opts.allowAdUnlock && effectiveLimit > 0 && effectiveRemaining <= 0);
    final locale = widget.locale;

    return Stack(
      fit: StackFit.expand,
      children: [
        DramaNetworkImage(imageUrl: widget.coverUrl, fit: BoxFit.cover),
        ClipRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.15),
                  radius: 1.05,
                  colors: [
                    Color(0x9E111C16),
                    AppColors.overlayHeavy,
                  ],
                ),
              ),
            ),
          ),
        ),
        Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 20.h),
            child: Container(
              width: double.infinity,
              constraints: BoxConstraints(maxWidth: 360.w),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24.r),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0x66B8FFC9),
                    Color(0x4D35E86B),
                    Color(0xFF263B2E),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primaryBright.withValues(alpha: 0.22),
                    blurRadius: 34,
                    spreadRadius: 2,
                    offset: const Offset(0, 12),
                  ),
                  const BoxShadow(
                    color: AppColors.overlayHeavy,
                    blurRadius: 26,
                    offset: Offset(0, 14),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(1.3),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(22.7.r),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.surfaceLockedCard,
                          gradient: RadialGradient(
                            center: const Alignment(0, -0.95),
                            radius: 1.15,
                            colors: [
                              AppColors.primaryBright.withValues(alpha: 0.18),
                              AppColors.gold.withValues(alpha: 0.05),
                              AppColors.surfaceLockedCard,
                            ],
                            stops: const [0.0, 0.42, 0.92],
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(20.w, 22.h, 20.w, 20.h),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _UnlockHeroEmblem(animation: _animCtrl),
                          SizedBox(height: 12.h),
                          Text(
                            '${locale.tr('unlock_ep_title')} ${widget.episodeNo}',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.h2.copyWith(
                              fontSize: 19.sp,
                              letterSpacing: 0.2,
                            ),
                          ),
                          if (isDailyLimitReached) ...[
                            SizedBox(height: 8.h),
                            _DailyLimitPill(
                              key: const ValueKey('unlock_daily_limit_pill'),
                              remaining: effectiveRemaining,
                              limit: effectiveLimit,
                              locale: locale,
                            ),
                            SizedBox(height: 16.h),
                          ] else
                            SizedBox(height: 18.h),
                          if (hasAdQuota) ...[
                            _RewardAdCtaButton(
                              key: const ValueKey('unlock_watch_ad_button'),
                              animation: _animCtrl,
                              isUnlocking: widget.isUnlocking,
                              label: widget.isUnlocking
                                  ? locale.tr('watching_ad')
                                  : locale.tr('watch_ad_free'),
                              quotaText: '$effectiveRemaining/$effectiveLimit',
                              onTap: widget.onUnlockWithAd,
                            ),
                            SizedBox(height: 10.h),
                          ],
                          if (widget.onOpenRewardsOrVip != null)
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                key: const ValueKey('unlock_upgrade_vip_button'),
                                onPressed: widget.isUnlocking
                                    ? null
                                    : widget.onOpenRewardsOrVip,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor:
                                      AppColors.gold.withValues(alpha: 0.08),
                                  foregroundColor: AppColors.gold,
                                  side: BorderSide(
                                    color:
                                        AppColors.gold.withValues(alpha: 0.72),
                                    width: 1.2,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14.r),
                                  ),
                                  padding:
                                      EdgeInsets.symmetric(vertical: 11.h),
                                ),
                                icon: Icon(
                                  Icons.workspace_premium_rounded,
                                  size: 18.sp,
                                ),
                                label: Text(
                                  locale.tr('upgrade_vip_title'),
                                  style: AppTextStyles.buttonMedium.copyWith(
                                    color: AppColors.gold,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DailyLimitPill extends StatelessWidget {
  final int remaining;
  final int limit;
  final LocaleState locale;

  const _DailyLimitPill({
    super.key,
    required this.remaining,
    required this.limit,
    required this.locale,
  });

  @override
  Widget build(BuildContext context) {
    final text = locale
        .tr('daily_ad_limit_reached')
        .replaceAll('{remaining}', '$remaining')
        .replaceAll('{limit}', '$limit');
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: AppColors.glassFill,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(
          color: AppColors.primaryBright.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.hourglass_bottom_rounded,
            size: 14.sp,
            color: AppColors.primaryBright,
          ),
          SizedBox(width: 6.w),
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.textWhite70,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RewardAdCtaButton extends StatelessWidget {
  final Animation<double> animation;
  final bool isUnlocking;
  final String label;
  final String quotaText;
  final VoidCallback onTap;

  const _RewardAdCtaButton({
    super.key,
    required this.animation,
    required this.isUnlocking,
    required this.label,
    required this.quotaText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = animation.value;
        final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
        final shimmerX = -1.3 + t * 2.6;

        return GestureDetector(
          onTap: isUnlocking ? null : onTap,
          child: Container(
            width: double.infinity,
            height: 48.h,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14.r),
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  AppColors.primaryLight,
                  AppColors.primaryBright,
                  AppColors.primary,
                ],
              ),
              border: Border.all(
                color: AppColors.primaryLight.withValues(alpha: 0.65),
              ),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primaryBright.withValues(
                    alpha: isUnlocking ? 0.15 : (0.34 + 0.18 * pulse),
                  ),
                  blurRadius: 18 + 6 * pulse,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(13.r),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Top gloss sheen
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: 22.h,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.white.withValues(alpha: 0.22),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Diagonal light sweep
                  if (!isUnlocking)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: FractionallySizedBox(
                          widthFactor: 0.45,
                          alignment: Alignment(shimmerX, 0),
                          child: Transform.rotate(
                            angle: 0.35,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.white.withValues(alpha: 0.0),
                                    Colors.white.withValues(alpha: 0.20),
                                    Colors.white.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 14.w),
                    child: Row(
                      children: [
                        Container(
                          width: 28.w,
                          height: 28.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.onPrimary.withValues(alpha: 0.14),
                          ),
                          child: isUnlocking
                              ? Padding(
                                  padding: EdgeInsets.all(6.w),
                                  child: const CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.onPrimary,
                                  ),
                                )
                              : Icon(
                                  Icons.play_arrow_rounded,
                                  color: AppColors.onPrimary,
                                  size: 20.sp,
                                ),
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.buttonMedium.copyWith(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 3.h,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.onPrimary.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(10.r),
                            border: Border.all(
                              color: AppColors.divider,
                            ),
                          ),
                          child: Text(
                            quotaText,
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.primaryLight,
                              fontWeight: FontWeight.w700,
                              fontSize: 11.sp,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Custom-drawn animated golden & ruby reward unlock emblem.
class _UnlockHeroEmblem extends StatelessWidget {
  final Animation<double> animation;

  const _UnlockHeroEmblem({required this.animation});

  @override
  Widget build(BuildContext context) {
    final size = 94.w;
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = animation.value;
        final wave = math.sin(t * 2 * math.pi);
        final scale = 1.0 + 0.035 * wave;
        final floatY = -2.5 * wave;
        return Transform.translate(
          offset: Offset(0, floatY),
          child: Transform.scale(
            scale: scale,
            child: SizedBox(
              width: size,
              height: size,
              child: CustomPaint(
                painter: _UnlockRewardPainter(phase: t),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _UnlockRewardPainter extends CustomPainter {
  final double phase;

  _UnlockRewardPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.5;
    final cy = h * 0.54;
    final pulse = 0.5 + 0.5 * math.sin(phase * 2 * math.pi);

    // 1. Ambient gold radial aura
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          AppColors.primaryBright.withValues(alpha: 0.42 + 0.14 * pulse),
          AppColors.primary.withValues(alpha: 0.24 + 0.10 * pulse),
          Colors.transparent,
        ],
        stops: const [0.0, 0.52, 1.0],
      ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: w * 0.52));
    canvas.drawCircle(Offset(cx, cy), w * 0.52, auraPaint);

    // 2. Soft halo ring
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.primaryLight.withValues(alpha: 0.65),
          AppColors.primaryBright.withValues(alpha: 0.35),
          AppColors.primary.withValues(alpha: 0.15),
        ],
      ).createShader(Rect.fromCircle(center: Offset(cx, cy), radius: w * 0.39));
    canvas.drawCircle(Offset(cx, cy), w * 0.39, ringPaint);

    // 3. Open metallic gold shackle (signals ready-to-unlock!)
    final shacklePath = Path()
      ..moveTo(cx - w * 0.16, cy - h * 0.08)
      ..lineTo(cx - w * 0.16, cy - h * 0.23)
      ..cubicTo(
        cx - w * 0.16,
        cy - h * 0.40,
        cx + w * 0.19,
        cy - h * 0.41,
        cx + w * 0.20,
        cy - h * 0.22,
      )
      ..lineTo(cx + w * 0.20, cy - h * 0.17);

    final shackleGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.095
      ..color = AppColors.primaryBright.withValues(alpha: 0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
    canvas.drawPath(shacklePath, shackleGlow);

    final shacklePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.075
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.primaryLight,
          AppColors.primaryBright,
          AppColors.primary,
        ],
      ).createShader(Rect.fromLTWH(cx - w * 0.22, cy - h * 0.42, w * 0.45, h * 0.36));
    canvas.drawPath(shacklePath, shacklePaint);

    // Subtle specular highlight on shackle
    final shackleSpec = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.02
      ..color = Colors.white.withValues(alpha: 0.72);
    final specPath = Path()
      ..moveTo(cx - w * 0.165, cy - h * 0.16)
      ..lineTo(cx - w * 0.165, cy - h * 0.23)
      ..quadraticBezierTo(cx - w * 0.14, cy - h * 0.34, cx - w * 0.02, cy - h * 0.355);
    canvas.drawPath(specPath, shackleSpec);

    // 4. Warm gold & obsidian 3D lock body with golden rim
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(cx, cy + h * 0.06),
        width: w * 0.50,
        height: h * 0.39,
      ),
      Radius.circular(w * 0.13),
    );

    canvas.drawRRect(
      bodyRect.shift(const Offset(0, 4)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );

    final bodyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.primaryBright,
          AppColors.primary,
          AppColors.primaryDark,
        ],
      ).createShader(bodyRect.outerRect);
    canvas.drawRRect(bodyRect, bodyPaint);

    // Glossy top facet inside body
    canvas.save();
    canvas.clipRRect(bodyRect);
    final sheenRect = Rect.fromLTWH(
      bodyRect.left,
      bodyRect.top,
      bodyRect.width,
      bodyRect.height * 0.45,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, bodyRect.top + bodyRect.height * 0.14),
        width: bodyRect.width * 1.15,
        height: bodyRect.height * 0.52,
      ),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.35),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(sheenRect),
    );
    canvas.restore();

    // Metallic gold border around body
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          AppColors.primaryLight,
          AppColors.primaryBright,
          AppColors.primary,
        ],
      ).createShader(bodyRect.outerRect);
    canvas.drawRRect(bodyRect, rimPaint);

    // 5. Center glowing Play Triangle inside obsidian circle
    final playCenter = Offset(cx, cy + h * 0.065);
    canvas.drawCircle(
      playCenter,
      w * 0.115,
      Paint()..color = AppColors.onPrimary.withValues(alpha: 0.85),
    );
    final playSize = w * 0.125;
    final playPath = Path()
      ..moveTo(playCenter.dx - playSize * 0.38, playCenter.dy - playSize * 0.56)
      ..lineTo(playCenter.dx + playSize * 0.62, playCenter.dy)
      ..lineTo(playCenter.dx - playSize * 0.38, playCenter.dy + playSize * 0.56)
      ..close();
    canvas.drawPath(
      playPath,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white,
            AppColors.primaryLight,
          ],
        ).createShader(Rect.fromCircle(center: playCenter, radius: playSize)),
    );

    // 6. Twinkling 4-point sparkles
    _drawSparkle(
      canvas,
      Offset(w * 0.80, h * 0.24),
      w * 0.085 * (0.75 + 0.35 * pulse),
      AppColors.primaryLight,
    );
    _drawSparkle(
      canvas,
      Offset(w * 0.19, h * 0.30),
      w * 0.065 * (0.75 + 0.35 * (1 - pulse)),
      AppColors.primaryBright,
    );
    _drawSparkle(
      canvas,
      Offset(w * 0.83, h * 0.72),
      w * 0.055 * (0.70 + 0.35 * (1 - pulse)),
      AppColors.primary,
    );
  }

  void _drawSparkle(Canvas canvas, Offset center, double radius, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + radius)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - radius, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - radius)
      ..close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.45)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _UnlockRewardPainter oldDelegate) =>
      oldDelegate.phase != phase;
}
