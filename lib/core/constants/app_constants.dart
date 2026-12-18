import 'dart:io' show Platform;
import 'package:easy_ads_flutter/easy_ads_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

abstract class Environment {
  static const String dev = 'dev';
  static const String prod = 'prod';
  static const String test = 'test';
}

class AppConstants {
  AppConstants._();

  static bool get isFlutterTest =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  static bool get isMobilePlatform =>
      !kIsWeb && !isFlutterTest && (Platform.isAndroid || Platform.isIOS);

  static String packageName = '';
  static String version = '';
  static String buildNumber = '';

  static Future<void> loadPackageInfo() async {
    try {
      final info = await PackageInfo.fromPlatform();
      packageName = info.packageName;
      version = info.version;
      buildNumber = info.buildNumber;
    } catch (e) {
      debugPrint('Error fetching PackageInfo: $e');
    }
  }

  static const String defaultPackageId =
      'com.shortdrama.shortreel.lovereels';

  static String get resolvedPackageId {
    final pkg = packageName.trim();
    return pkg.isNotEmpty ? pkg : defaultPackageId;
  }

  // GSM & Adjust Constants (replace with project-specific tokens in production)
  static const String gsmAppId = '6b163d156bdfd4127cc43195';
  static const String adjustToken = 'hhm7qyj6rls0';
  static const String adjustIapToken = 'lkdjum';
  static const String privacyPolicyUrl = 'https://tritondepth.netlify.app/privacy';
  static const String termsOfServiceUrl = 'https://tritondepth.netlify.app/terms';

  static final ValueNotifier<bool> isPremiumUser = ValueNotifier<bool>(false)
    ..addListener(_syncEasyAdsDisabledState);

  static final ValueNotifier<bool> serverAdsEnabled = ValueNotifier<bool>(true)
    ..addListener(_syncEasyAdsDisabledState);

  static bool get areAdsDisabled =>
      isPremiumUser.value || !serverAdsEnabled.value;

  static void _syncEasyAdsDisabledState() {
    if (!isMobilePlatform) return;
    final disabled = areAdsDisabled;
    EasyAds.instance.setPremiumUser(disabled);
    if (disabled) {
      EasyAds.instance.appLifecycleReactor?.setAllowAppOpenAd(false);
    }
  }

  static bool appInBackground = false;
  static int intervalInterAd = 35;
  static int adImpressionCount = 0;
  static String selectedLanguageCode = 'vi';
  static String gsmAccessToken = '';

  /// Controls reopen navigation flow from 2nd launch onward:
  /// - `true`: 2nd+ launch -> Splash -> MainShellScreen directly
  /// - `false`: Every launch -> Splash -> Language -> Onboard -> MainShellScreen
  static bool skipLangOnboardOnReopen = true;
}
