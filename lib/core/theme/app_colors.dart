import 'package:flutter/material.dart';

/// Centralized Color Palette & Gradients for D202 Love Drama: Short Reels.
class AppColors {
  AppColors._();

  // ===========================================================================
  // 1. BACKGROUNDS & SURFACES
  // ===========================================================================
  static const Color black = Colors.black;
  static const Color transparent = Colors.transparent;
  static const Color background = Color(0xFF080F0C);
  static const Color scaffoldDark = Color(0xFF080F0C);
  static const Color surface = Color(0xFF111C16);
  static const Color surfaceCard = Color(0xFF111C16);
  static const Color surfaceLockedCard = Color(0xFF111C16);
  static const Color surfacePopularPack = Color(0xFF1A2920);
  static const Color secondaryBackground = Color(0xFF1A2920);
  static const Color surfaceBannerFallback = Color(0xFF111C16);
  static const Color surfaceSheet = Color(0xFF111C16);
  static const Color searchBarBg = Color(0xFF111C16);
  static const Color bottomBarBg = Color(0xFF111C16);
  static const Color profileTileBg = Color(0xFF111C16);
  static const Color adLoadingBg = Color(0xFF080F0C);
  static const Color languageLoadingScrim = Color(0xCC080F0C);
  static const Color languageCardBg = Color(0xFF111C16);
  static const Color languageCardBorder = Color(0xFF263B2E);
  static const Color languageRadioUnselected = Color(0xFF9BAAA0);
  static const Color languageGroupCircleBg = Color(0xFF1A2920);
  static const Color languageBubbleBlue = Color(0xFF2878FF);
  static const Color languageBubbleDarkText = Color(0xFF080F0C);
  static const Color languageTreeLine = Color(0xFF9BAAA0);
  static const Color languageHandFill = Color(0xFFFFFFFF);
  static const Color languageHandStroke = Color(0xFF080F0C);
  static const Color languageHandRipple = Color(0x52B8FFC9);
  static const Color onboardDotInactive = Color(0xFF1A2920);
  static const Color splashGlassBase = Color(0x8C111C16);
  static const Color splashGlassRim = Color(0x47B8FFC9);
  static const Color splashGlassInnerSheenFill = Color(0x26B8FFC9);
  static const Color splashGlassDropShadow = Color(0xB8000000);
  static const Color splashCrimsonGlowShadow = Color(0x6B35E86B);
  static const Color splashRubyTriangleGlow = Color(0x8F35E86B);
  static const Color splashRubyCoralTop = Color(0xFFB8FFC9);
  static const Color splashRubyMid = Color(0xFF50F878);
  static const Color splashRubyDeep = Color(0xFF35E86B);
  static const Color splashRubyRimLight = Color(0x99B8FFC9);
  static const Color splashRubyUpperFacet = Color(0x42B8FFC9);
  static const Color splashProgressTrack = Color(0x2BFFFFFF);
  static const Color splashSparkCore = Color(0xFFB8FFC9);
  static const Color splashSparkMidGlow = Color(0xFF50F878);
  static const Color splashSparkOuterGlow = Color(0xCC35E86B);
  static const Color splashPosterTileBorder = Color(0x33263B2E);
  static const Color floatingAdCardBg = Color(0xFF111C16);
  static const Color floatingAdCardBorder = Color(0xFF263B2E);
  static const Color floatingAdCloseBg = Color(0x8A080F0C);
  static const Color floatingAdDragHandle = Color(0xFF263B2E);
  static const Color floatingAdShadow = Color(0x9E000000);
  static const Color floatingAdHeadlineDark = Color(0xFFFFFFFF);
  static const Color floatingAdPreviewMediaBg = Color(0xFF1A2920);
  static const Color floatingAdDivider = Color(0xFF263B2E);

  // ===========================================================================
  // 2. BRAND & ACCENT COLORS
  // ===========================================================================
  static const Color primary = Color(0xFF35E86B);
  static const Color primaryBright = Color(0xFF50F878);
  static const Color primaryLight = Color(0xFFB8FFC9);
  static const Color primaryDark = Color(0xFF1DB84C);
  static const Color onPrimary = Color(0xFF080F0C);
  static const Color gradientRedStart = Color(0xFF50F878);
  static const Color gradientRedEnd = Color(0xFF35E86B);
  static const Color secondaryOrange = Color(0xFF50F878);
  static const Color gold = Color(0xFF35E86B);
  static const Color cyan = Color(0xFFB8FFC9);
  static const Color success = Color(0xFF00E676);
  static const Color error = Colors.redAccent;

  // ===========================================================================
  // 3. TEXT & ICON COLORS
  // ===========================================================================
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textWhite70 = Colors.white70;
  static const Color textWhite60 = Colors.white60;
  static const Color textWhite54 = Colors.white54;
  static const Color textWhite38 = Colors.white38;
  static const Color textWhite24 = Colors.white24;
  static const Color textSecondary = Color(0xFF9BAAA0);
  static const Color textMuted = Color(0xFF9BAAA0);
  static const Color textHint = Color(0xFF9BAAA0);
  static const Color navInactive = Color(0xFF9BAAA0);
  static const Color profileIdText = Color(0xFF9BAAA0);
  static const Color profileChevron = Color(0xFF9BAAA0);
  static const Color vipGoldTextDark = Color(0xFF080F0C);
  static const Color vipGoldSubtextDark = Color(0xFF1A2920);
  static const Color vipActivateBtnBg = Color(0xFF1A2920);
  static const Color vipActivateBtnText = Color(0xFFB8FFC9);
  static const Color rewardHeroRedTitle = Color(0xFF50F878);
  static const Color rewardPlanCardBg = Color(0xFF111C16);
  static const Color rewardPlanRadioInactive = Color(0xFF9BAAA0);
  static const Color rewardPriceYellow = Color(0xFF50F878);

  // ===========================================================================
  // 4. BORDERS, OVERLAYS & DIVIDERS
  // ===========================================================================
  static const Color borderSubtle = Color(0xFF263B2E);
  static const Color borderLight = Color(0xFF263B2E);
  static const Color borderMedium = Color(0x6635E86B);
  static const Color divider = Color(0xFF263B2E);
  static const Color glassFill = Color(0xFF1A2920);
  static const Color playerGlassCircle = Color(0x4D1A2920);
  static const Color playerGlassButton = Color(0x801A2920);
  static const Color playerProgressPlayed = Color(0xFF50F878);
  static const Color playerProgressTrack = Color(0x4D263B2E);
  static const Color overlayMedium = Color(0x8C080F0C);
  static const Color overlayDark = Color(0xA6080F0C);
  static const Color overlayHeavy = Color(0xD1080F0C);

  // ===========================================================================
  // 5. GRADIENTS
  // ===========================================================================
  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [gradientRedStart, gradientRedEnd],
  );

  static const LinearGradient badgePrimaryGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [gradientRedStart, gradientRedEnd],
  );

  static const LinearGradient exploreCtaGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [gradientRedStart, gradientRedEnd],
  );

  static const RadialGradient emptyArtworkMaskGradient = RadialGradient(
    radius: 0.52,
    stops: [0.0, 0.78, 1.0],
    colors: [
      Colors.white,
      Colors.white,
      Colors.transparent,
    ],
  );

  static const LinearGradient brandIconGradient = LinearGradient(
    colors: [primaryLight, primary],
  );

  static const LinearGradient vipCardGradient = LinearGradient(
    colors: [Color(0xFF1A2920), Color(0xFF111C16)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient profileAvatarGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFF263B2E),
      Color(0xFF9BAAA0),
    ],
  );

  static const LinearGradient profileVipGoldGradient = LinearGradient(
    begin: Alignment(-0.85, 0.95),
    end: Alignment(0.75, -0.95),
    stops: [0.0, 0.42, 0.78, 1.0],
    colors: [
      Color(0xFF35E86B),
      Color(0xFF50F878),
      Color(0xFFB8FFC9),
      Color(0xFF35E86B),
    ],
  );

  static const LinearGradient vipPlanHighlightGradient = LinearGradient(
    colors: [Color(0xFF1A2920), Color(0xFF111C16)],
  );

  static const LinearGradient rewardFeatureIconBoxGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1A2920),
      Color(0xFF111C16),
    ],
  );

  /// Selected VIP package soft symmetric emerald glow overlaid on [rewardPlanCardBg] (#111C16).
  static const RadialGradient rewardSelectedPlanGradient = RadialGradient(
    center: Alignment(0.0, -0.15),
    radius: 1.05,
    stops: [0.0, 0.45, 0.80, 1.0],
    colors: [
      Color(0x0A35E86B),
      Color(0x1C35E86B),
      Color(0x3335E86B),
      Color(0x4735E86B),
    ],
  );

  /// Selected VIP package 1px inner linear gradient border (#B8FFC9 -> #35E86B).
  static const LinearGradient rewardSelectedPlanBorderGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 0.5, 1.0],
    colors: [
      Color(0xFFB8FFC9),
      Color(0xCC50F878),
      Color(0xCC35E86B),
    ],
  );

  static const LinearGradient vipPosterBadgeGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFFB8FFC9),
      Color(0xFF35E86B),
    ],
  );

  static const LinearGradient rewardHeroLeftScrim = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    stops: [0.0, 0.28, 0.62, 1.0],
    colors: [
      Color(0xFF080F0C),
      Color(0xEB080F0C),
      Color(0x59080F0C),
      Colors.transparent,
    ],
  );

  static const LinearGradient rewardHeroBottomScrim = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, 0.45, 0.82, 1.0],
    colors: [
      Color(0x55080F0C),
      Colors.transparent,
      Color(0xCC080F0C),
      Color(0xFF080F0C),
    ],
  );

  static const LinearGradient walletBannerGradient = LinearGradient(
    colors: [Color(0xFF1A2920), Color(0xFF111C16)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static LinearGradient heroBannerGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    stops: const [0.0, 0.48, 0.78, 1.0],
    colors: [
      const Color(0xFF080F0C).withValues(alpha: 0.96),
      const Color(0xFF111C16).withValues(alpha: 0.82),
      const Color(0xFF1A2920).withValues(alpha: 0.35),
      Colors.transparent,
    ],
  );

  static LinearGradient posterBottomGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: const [0.6, 1.0],
    colors: [
      Colors.transparent,
      Colors.black.withValues(alpha: 0.35),
    ],
  );

  static LinearGradient bottomScrimGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Colors.transparent,
      const Color(0xFF080F0C).withValues(alpha: 0.88),
    ],
  );

  static LinearGradient topHeaderScrimGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      const Color(0xFF080F0C).withValues(alpha: 0.62),
      Colors.transparent,
    ],
  );

  static const LinearGradient languageTileBgGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color(0xFF111C16),
      Color(0xFF111C16),
    ],
  );

  static const LinearGradient languageTileSelectedGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [
      Color(0xFF1A2920),
      Color(0xFF111C16),
    ],
  );

  static const LinearGradient splashBackdropGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, 0.45, 1.0],
    colors: [
      Color(0x99080F0C),
      Color(0xD9080F0C),
      Color(0xFF080F0C),
    ],
  );

  static const LinearGradient splashPosterFallbackGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1A2920),
      Color(0xFF111C16),
    ],
  );

  static const LinearGradient splashPosterWallVignette = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, 0.26, 0.54, 0.80, 1.0],
    colors: [
      Color(0xE0080F0C),
      Color(0x94080F0C),
      Color(0x8F080F0C),
      Color(0xD6080F0C),
      Color(0xFA080F0C),
    ],
  );

  static const RadialGradient splashPosterSideVignette = RadialGradient(
    center: Alignment(0.0, -0.06),
    radius: 0.95,
    stops: [0.0, 0.62, 1.0],
    colors: [
      Colors.transparent,
      Color(0x38080F0C),
      Color(0xB8080F0C),
    ],
  );

  static const RadialGradient splashCrimsonCenterGlow = RadialGradient(
    center: Alignment(0.06, -0.08),
    radius: 0.56,
    stops: [0.0, 0.36, 0.72, 1.0],
    colors: [
      Color(0x6B35E86B),
      Color(0x3850F878),
      Color(0x1435E86B),
      Colors.transparent,
    ],
  );

  static const LinearGradient splashGlassSurfaceGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    stops: [0.0, 0.48, 1.0],
    colors: [
      Color(0x3DB8FFC9),
      Color(0x1AFFFFFF),
      Color(0x1435E86B),
    ],
  );

  static const LinearGradient splashShimmerBandGradient = LinearGradient(
    begin: Alignment(-1.0, -0.45),
    end: Alignment(1.0, 0.45),
    stops: [0.0, 0.38, 0.50, 0.62, 1.0],
    colors: [
      Colors.transparent,
      Color(0x08B8FFC9),
      Color(0x47B8FFC9),
      Color(0x08B8FFC9),
      Colors.transparent,
    ],
  );

  static const LinearGradient onboardImageBottomGradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0.0, 0.58, 1.0],
    colors: [
      Colors.transparent,
      Color(0x66080F0C),
      Color(0xFF080F0C),
    ],
  );
}
