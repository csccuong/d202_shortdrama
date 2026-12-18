import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../ads/placement/show_placement_ad.dart';
import '../core/constants/app_constants.dart';
import '../core/helper/firebase_helper.dart';
import '../core/l10n/app_l10n.dart';
import '../core/theme/app_colors.dart';
import 'firebase_remote_config_service.dart';
import 'local_notification_planner.dart';
import 'shared_preference_service.dart';

typedef NotificationPayloadCallback = void Function(
  LocalNotificationPayload payload,
);

/// Manages local retention push notifications across Android & iOS using the
/// device's local timezone and the user's selected app language.
class LocalNotificationService {
  LocalNotificationService._();

  static final LocalNotificationService instance = LocalNotificationService._();

  static const String _androidChannelId = 'drama_retention_reminders';
  static const String _androidSmallIcon = '@mipmap/ic_launcher';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _tzDataInitialized = false;
  LocalNotificationPayload? _pendingLaunchPayload;
  NotificationPayloadCallback? _onPayloadTap;
  Future<void>? _inFlightSync;

  bool get _isSupportedPlatform =>
      !kIsWeb &&
      !AppConstants.isFlutterTest &&
      (Platform.isAndroid || Platform.isIOS);

  @visibleForTesting
  static String formatFixedOffsetZoneId(Duration offset) {
    final totalMinutes = offset.inMinutes;
    if (totalMinutes == 0) return 'UTC';
    final sign = totalMinutes < 0 ? '-' : '+';
    final absMinutes = totalMinutes.abs();
    final hours = (absMinutes ~/ 60).toString().padLeft(2, '0');
    final minutes = (absMinutes % 60).toString().padLeft(2, '0');
    return 'UTC$sign$hours:$minutes';
  }

  @visibleForTesting
  static tz.Location buildDeviceLocation({
    required Duration offset,
    required String abbreviation,
  }) {
    return tz.Location(
      formatFixedOffsetZoneId(offset),
      const [],
      const [],
      [
        tz.TimeZone(
          offset,
          isDst: false,
          abbreviation: abbreviation,
        ),
      ],
    );
  }

  void _syncDeviceLocalTimezone() {
    if (!_tzDataInitialized) {
      tz_data.initializeTimeZones();
      _tzDataInitialized = true;
    }
    final now = DateTime.now();
    // Construct an exact local fixed-offset location matching the device clock
    // so every scheduled TZDateTime matches the device's local wall-clock time.
    final deviceLocation = buildDeviceLocation(
      offset: now.timeZoneOffset,
      abbreviation: now.timeZoneName,
    );
    tz.setLocalLocation(deviceLocation);
  }

  /// Initializes the local notification plugin and checks cold-start tap payload.
  Future<void> init() async {
    if (_initialized || !_isSupportedPlatform) return;
    _initialized = true;
    try {
      _syncDeviceLocalTimezone();

      const androidSettings = AndroidInitializationSettings(_androidSmallIcon);
      const darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
      );

      await _plugin.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: _handleNotificationResponse,
      );

      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        final rawPayload = launchDetails?.notificationResponse?.payload;
        final parsed = LocalNotificationPayload.tryParse(rawPayload);
        if (parsed != null) {
          _pendingLaunchPayload = parsed;
        }
      }
    } catch (e) {
      _initialized = false;
      debugPrint('LocalNotificationService.init error: $e');
    }
  }

  /// Registers the UI deep-link handler (called from `MainShellScreen`) and
  /// immediately flushes any cold-start notification payload.
  void registerTapHandler(NotificationPayloadCallback? handler) {
    _onPayloadTap = handler;
    final pending = _pendingLaunchPayload;
    if (handler != null && pending != null) {
      _pendingLaunchPayload = null;
      _trackNotificationOpened(pending);
      handler(pending);
    }
  }

  void _handleNotificationResponse(NotificationResponse response) {
    final parsed = LocalNotificationPayload.tryParse(response.payload);
    if (parsed == null) return;
    _trackNotificationOpened(parsed);
    final handler = _onPayloadTap;
    if (handler != null) {
      handler(parsed);
    } else {
      _pendingLaunchPayload = parsed;
    }
  }

  void _trackNotificationOpened(LocalNotificationPayload payload) {
    unawaited(
      FirebaseHelper.logEvent(
        FirebaseHelper.localPushOpened,
        parameters: {
          'scenario_id': payload.scenarioKey,
          'action': payload.action,
          if (payload.dramaId != null && payload.dramaId!.isNotEmpty)
            'drama_id': payload.dramaId!,
          if (payload.episodeNo != null && payload.episodeNo! > 0)
            'episode_number': payload.episodeNo!,
        },
      ),
    );
  }

  /// Requests OS notification permission once at a gentle UX moment (after Home
  /// loads), suppressing App Open Ads while the OS permission dialog is visible.
  Future<bool> requestPermissionIfNeeded() async {
    if (!_isSupportedPlatform) return false;
    await init();
    if (!_initialized) return false;

    final alreadyAsked =
        await SharedPreferenceService.getDidRequestNotifPermission();
    if (alreadyAsked) return true;

    await SharedPreferenceService.setDidRequestNotifPermission(true);
    final releaseAdGuard = suppressAppOpenAdsOnResume(excludeNextResume: true);
    try {
      bool granted = false;
      if (Platform.isAndroid) {
        final androidImpl = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        granted = (await androidImpl?.requestNotificationsPermission()) ?? true;
      } else if (Platform.isIOS) {
        final iosImpl = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        granted = (await iosImpl?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            )) ??
            false;
      }
      if (granted) {
        unawaited(rescheduleFromPersistedContext());
      }
      return granted;
    } catch (e) {
      debugPrint('LocalNotificationService.requestPermission error: $e');
      return false;
    } finally {
      releaseAdGuard();
    }
  }

  /// Persists the user's latest unfinished drama so exit reminders personalize
  /// with exact title & episode number.
  Future<void> saveUnfinishedDrama({
    required String dramaId,
    required String title,
    required int episodeNo,
    int totalEpisodes = 0,
    int positionSec = 0,
    String coverUrl = '',
  }) async {
    if (dramaId.trim().isEmpty || title.trim().isEmpty) return;
    if (totalEpisodes > 0 && episodeNo >= totalEpisodes) {
      await SharedPreferenceService.setStringValue(
        SharedPreferenceService.keyNotifUnfinishedDrama,
        null,
      );
      return;
    }
    final snapshot = UnfinishedDramaSnapshot(
      dramaId: dramaId.trim(),
      title: title.trim(),
      episodeNo: episodeNo < 1 ? 1 : episodeNo,
      totalEpisodes: totalEpisodes,
      positionSec: positionSec < 0 ? 0 : positionSec,
      coverUrl: coverUrl.trim(),
    );
    await SharedPreferenceService.setStringValue(
      SharedPreferenceService.keyNotifUnfinishedDrama,
      jsonEncode(snapshot.toJson()),
    );
  }

  /// Persists the user's latest saved Watchlist summary for 2-day reminders.
  Future<void> saveWatchlistSummary({
    required String? latestDramaId,
    required String? latestTitle,
    required int totalSavedCount,
  }) async {
    if (totalSavedCount <= 0 ||
        latestTitle == null ||
        latestTitle.trim().isEmpty) {
      await SharedPreferenceService.setStringValue(
        SharedPreferenceService.keyNotifSavedDrama,
        null,
      );
      return;
    }
    final snapshot = SavedDramaSnapshot(
      dramaId: latestDramaId?.trim() ?? '',
      title: latestTitle.trim(),
      count: totalSavedCount,
    );
    await SharedPreferenceService.setStringValue(
      SharedPreferenceService.keyNotifSavedDrama,
      jsonEncode(snapshot.toJson()),
    );
  }

  /// Called when the app returns to foreground: cancels immediate/inactivity
  /// reminders so active users are never interrupted while inside the app.
  Future<void> onAppResumed() async {
    if (!_isSupportedPlatform) return;
    await init();
    if (!_initialized) return;
    try {
      for (final scenario in const [
        LocalNotificationScenario.continueWatchingQuick,
        LocalNotificationScenario.inactive3DaysComeback,
        LocalNotificationScenario.inactive7DaysWinback,
      ]) {
        await _plugin.cancel(id: scenario.id);
      }
    } catch (e) {
      debugPrint('LocalNotificationService.onAppResumed error: $e');
    }
  }

  /// Called when the app goes to background or when language/VIP changes:
  /// rebuilds & schedules all retention notifications in local device time.
  Future<void> rescheduleFromPersistedContext({String? languageOverride}) {
    final active = _inFlightSync;
    if (active != null) return active;
    final future = _runReschedule(languageOverride: languageOverride)
        .whenComplete(() => _inFlightSync = null);
    _inFlightSync = future;
    return future;
  }

  Future<void> _runReschedule({String? languageOverride}) async {
    if (!_isSupportedPlatform) return;
    await init();
    if (!_initialized) return;

    try {
      // Refresh local timezone offset in case the user traveled across time zones.
      _syncDeviceLocalTimezone();

      final lang = (languageOverride != null && languageOverride.trim().isNotEmpty)
          ? languageOverride.trim()
          : (await SharedPreferenceService.getSavedLanguageCodeOrNull() ??
              AppConstants.selectedLanguageCode);

      final unfinishedRaw = await SharedPreferenceService.getStringOrNull(
        SharedPreferenceService.keyNotifUnfinishedDrama,
      );
      final savedRaw = await SharedPreferenceService.getStringOrNull(
        SharedPreferenceService.keyNotifSavedDrama,
      );

      final context = LocalNotificationContext(
        languageCode: lang,
        isVip: AppConstants.isPremiumUser.value,
        rewardDailyLimit: FirebaseRemoteConfigService.rewardNumberLimit,
        unfinishedDrama: UnfinishedDramaSnapshot.fromJsonString(unfinishedRaw),
        savedDrama: SavedDramaSnapshot.fromJsonString(savedRaw),
      );

      final now = DateTime.now();
      final planned = LocalNotificationPlanner.buildPlan(
        now: now,
        context: context,
      );

      // Cancel all managed scenario IDs first to guarantee zero stale notifications.
      for (final scenario in LocalNotificationScenario.values) {
        await _plugin.cancel(id: scenario.id);
      }

      final channelName = AppStrings.tr(lang, 'notif_channel_name');
      final channelDesc = AppStrings.tr(lang, 'notif_channel_desc');
      const darwinDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      for (final item in planned) {
        if (!item.scheduledAt.isAfter(now)) continue;
        // Convert the exact local wall-clock instant to UTC so Android ZoneId.of("UTC")
        // and iOS NSTimeZone("UTC") always accept the timezone identifier safely.
        final tzDate = tz.TZDateTime.from(item.scheduledAt.toUtc(), tz.UTC);
        final itemDetails = NotificationDetails(
          android: AndroidNotificationDetails(
            _androidChannelId,
            channelName,
            channelDescription: channelDesc,
            importance: Importance.high,
            priority: Priority.high,
            icon: _androidSmallIcon,
            color: AppColors.primary,
            styleInformation: BigTextStyleInformation(
              item.body,
              contentTitle: item.title,
            ),
          ),
          iOS: darwinDetails,
        );
        await _plugin.zonedSchedule(
          id: item.id,
          title: item.title,
          body: item.body,
          scheduledDate: tzDate,
          notificationDetails: itemDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: item.payload.encode(),
        );
      }

      debugPrint(
        'LocalNotificationService: scheduled ${planned.length} scenarios (lang=$lang)',
      );
    } catch (e) {
      debugPrint('LocalNotificationService._runReschedule error: $e');
    }
  }
}
