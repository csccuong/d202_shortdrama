import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPreferenceService {
  SharedPreferenceService._();

  static SharedPreferences? _prefs;

  static const String keyIsNoFirstOpenApp = 'is_no_first_open_app';
  static const String keySelectedLanguageCode = 'selected_language_code';
  static const String keySelectedLanguageVariant = 'selected_language_variant';
  static const String keyIsPremiumUser = 'IS_PREMIUM_USER';
  static const String keyFirstAppOpenTime = 'FIRST_APP_OPEN_TIME_MS';
  static const String keyDailyRewardUnlockDate = 'DAILY_REWARD_UNLOCK_DATE';
  static const String keyDailyRewardUnlockCount = 'DAILY_REWARD_UNLOCK_COUNT';
  static const String keyDidRequestNotifPermission = 'DID_REQUEST_NOTIF_PERMISSION';
  static const String keyNotifUnfinishedDrama = 'NOTIF_UNFINISHED_DRAMA_JSON';
  static const String keyNotifSavedDrama = 'NOTIF_SAVED_DRAMA_JSON';

  static String formatLocalDateKey([DateTime? now]) {
    final dt = now ?? DateTime.now();
    final month = dt.month.toString().padLeft(2, '0');
    final day = dt.day.toString().padLeft(2, '0');
    return '${dt.year}-$month-$day';
  }

  static Future<SharedPreferences> getInstance() async {
    _prefs ??= await SharedPreferences.getInstance();
    return _prefs!;
  }

  @visibleForTesting
  static void resetForTesting() {
    _prefs = null;
  }

  static Future<bool> getIsNoFirstOpenApp() async {
    try {
      return (await getInstance()).getBool(keyIsNoFirstOpenApp) ?? false;
    } catch (e) {
      debugPrint('SharedPreferenceService getIsNoFirstOpenApp error: $e');
      return false;
    }
  }

  static Future<bool> setIsNoFirstOpenApp(bool value) async {
    try {
      return await (await getInstance()).setBool(keyIsNoFirstOpenApp, value);
    } catch (e) {
      debugPrint('SharedPreferenceService setIsNoFirstOpenApp error: $e');
      return false;
    }
  }

  static Future<String?> getSavedLanguageCodeOrNull() async {
    try {
      final raw = (await getInstance()).getString(keySelectedLanguageCode);
      if (raw == null || raw.trim().isEmpty) return null;
      return raw.trim();
    } catch (e) {
      debugPrint('SharedPreferenceService getSavedLanguageCodeOrNull error: $e');
      return null;
    }
  }

  static Future<String> getSelectedLanguageCode({String fallback = 'vi'}) async {
    return (await getSavedLanguageCodeOrNull()) ?? fallback;
  }

  static Future<bool> setSelectedLanguageCode(String code) async {
    try {
      return await (await getInstance())
          .setString(keySelectedLanguageCode, code);
    } catch (e) {
      debugPrint('SharedPreferenceService setSelectedLanguageCode error: $e');
      return false;
    }
  }

  static Future<String?> getSavedLanguageVariantOrNull() async {
    try {
      final raw = (await getInstance()).getString(keySelectedLanguageVariant);
      if (raw == null || raw.trim().isEmpty) return null;
      return raw.trim();
    } catch (e) {
      debugPrint(

        'SharedPreferenceService getSavedLanguageVariantOrNull error: $e',
      );
      return null;
    }
  }

  static Future<bool> setSelectedLanguageVariant(String variantId) async {
    try {
      return await (await getInstance())
          .setString(keySelectedLanguageVariant, variantId);
    } catch (e) {
      debugPrint(
        'SharedPreferenceService setSelectedLanguageVariant error: $e',
      );
      return false;
    }
  }

  static Future<bool> getIsPremiumUser() async {
    try {
      return (await getInstance()).getBool(keyIsPremiumUser) ?? false;
    } catch (e) {
      debugPrint('SharedPreferenceService getIsPremiumUser error: $e');
      return false;
    }
  }

  static Future<bool> setIsPremiumUser(bool value) async {
    try {
      return await (await getInstance()).setBool(keyIsPremiumUser, value);
    } catch (e) {
      debugPrint('SharedPreferenceService setIsPremiumUser error: $e');
      return false;
    }
  }

  static Future<int> initFirstAppOpenTimeIfNeeded() async {
    try {
      final prefs = await getInstance();
      int? time = prefs.getInt(keyFirstAppOpenTime);
      if (time == null) {
        time = DateTime.now().millisecondsSinceEpoch;
        await prefs.setInt(keyFirstAppOpenTime, time);
      }
      return time;
    } catch (e) {
      debugPrint(
        'SharedPreferenceService initFirstAppOpenTimeIfNeeded error: $e',
      );
      return DateTime.now().millisecondsSinceEpoch;
    }
  }

  static Future<int> getDailyRewardUnlockCount({DateTime? now}) async {
    try {
      final prefs = await getInstance();
      final today = formatLocalDateKey(now);
      final savedDate = prefs.getString(keyDailyRewardUnlockDate);
      if (savedDate != today) return 0;
      return (prefs.getInt(keyDailyRewardUnlockCount) ?? 0).clamp(0, 999);
    } catch (e) {
      debugPrint('SharedPreferenceService getDailyRewardUnlockCount error: $e');
      return 0;
    }
  }

  static Future<int> incrementDailyRewardUnlockCount({DateTime? now}) async {
    try {
      final prefs = await getInstance();
      final today = formatLocalDateKey(now);
      final savedDate = prefs.getString(keyDailyRewardUnlockDate);
      final current = savedDate == today
          ? (prefs.getInt(keyDailyRewardUnlockCount) ?? 0)
          : 0;
      final next = (current + 1).clamp(0, 999);
      await prefs.setString(keyDailyRewardUnlockDate, today);
      await prefs.setInt(keyDailyRewardUnlockCount, next);
      return next;
    } catch (e) {
      debugPrint(
        'SharedPreferenceService incrementDailyRewardUnlockCount error: $e',
      );
      return 0;
    }
  }

  static Future<bool> getDidRequestNotifPermission() async {
    try {
      return (await getInstance()).getBool(keyDidRequestNotifPermission) ??
          false;
    } catch (e) {
      debugPrint('SharedPreferenceService getDidRequestNotifPermission error: $e');
      return false;
    }
  }

  static Future<bool> setDidRequestNotifPermission(bool value) async {
    try {
      return await (await getInstance())
          .setBool(keyDidRequestNotifPermission, value);
    } catch (e) {
      debugPrint('SharedPreferenceService setDidRequestNotifPermission error: $e');
      return false;
    }
  }

  static Future<String?> getStringOrNull(String key) async {
    try {
      final raw = (await getInstance()).getString(key);
      if (raw == null || raw.trim().isEmpty) return null;
      return raw;
    } catch (e) {
      debugPrint('SharedPreferenceService getStringOrNull($key) error: $e');
      return null;
    }
  }

  static Future<bool> setStringValue(String key, String? value) async {
    try {
      final prefs = await getInstance();
      if (value == null || value.isEmpty) {
        return await prefs.remove(key);
      }
      return await prefs.setString(key, value);
    } catch (e) {
      debugPrint('SharedPreferenceService setStringValue($key) error: $e');
      return false;
    }
  }
}

typedef SharedPreferenceUtils = SharedPreferenceService;
