import 'dart:convert';

import '../core/l10n/app_l10n.dart';

/// All retention local notification scenarios managed by the app.
enum LocalNotificationScenario {
  /// 1. User exited mid-drama -> remind after 3 hours (clamped outside quiet hours).
  continueWatchingQuick(id: 2001, key: 'continue_watching_quick'),

  /// 2. User still hasn't finished their drama -> remind next evening at 20:30.
  continueWatchingNextEvening(id: 2002, key: 'continue_watching_next_evening'),

  /// 3. Morning commute / fresh-day short drama hook at 08:15 local time.
  morningFreshStart(id: 2003, key: 'morning_fresh_start'),

  /// 4. Midday lunch break relaxation hook at 12:15 local time.
  lunchBreakReel(id: 2004, key: 'lunch_break_reel'),

  /// 5. Prime-time evening relaxation hook at 20:30 local time.
  eveningRelaxPrime(id: 2005, key: 'evening_relax_prime'),

  /// 6. Next-morning 09:00 reminder that daily free ad-unlock quota refreshed (non-VIP).
  dailyFreeUnlockReset(id: 2006, key: 'daily_free_unlock_reset'),

  /// 7. User has saved dramas in Watchlist -> remind after 2 days at 19:30.
  watchlistSavedReminder(id: 2007, key: 'watchlist_saved_reminder'),

  /// 8. 3-day inactivity comeback reminder at 19:45 local time.
  inactive3DaysComeback(id: 2008, key: 'inactive_3_days_comeback'),

  /// 9. 7-day inactivity win-back reminder at 20:00 local time.
  inactive7DaysWinback(id: 2009, key: 'inactive_7_days_winback');

  final int id;
  final String key;

  const LocalNotificationScenario({
    required this.id,
    required this.key,
  });

  static LocalNotificationScenario? fromKey(String? key) {
    if (key == null || key.isEmpty) return null;
    for (final s in values) {
      if (s.key == key) return s;
    }
    return null;
  }
}

/// Persisted snapshot of the user's latest unfinished drama for personalized reminders.
class UnfinishedDramaSnapshot {
  final String dramaId;
  final String title;
  final int episodeNo;
  final int totalEpisodes;
  final int positionSec;
  final String coverUrl;

  const UnfinishedDramaSnapshot({
    required this.dramaId,
    required this.title,
    required this.episodeNo,
    this.totalEpisodes = 0,
    this.positionSec = 0,
    this.coverUrl = '',
  });

  bool get isValid => dramaId.trim().isNotEmpty && title.trim().isNotEmpty;

  bool get isUnfinished =>
      isValid && (totalEpisodes <= 0 || episodeNo < totalEpisodes);

  int get nextEpisodeNo =>
      (totalEpisodes > 0 && episodeNo < totalEpisodes)
          ? episodeNo + 1
          : (episodeNo > 0 ? episodeNo : 1);

  Map<String, dynamic> toJson() => {
        'drama_id': dramaId,
        'title': title,
        'episode_no': episodeNo,
        'total_episodes': totalEpisodes,
        'position_sec': positionSec,
        'cover_url': coverUrl,
      };

  static UnfinishedDramaSnapshot? fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return null;
      final snap = UnfinishedDramaSnapshot(
        dramaId: map['drama_id']?.toString().trim() ?? '',
        title: map['title']?.toString().trim() ?? '',
        episodeNo: (map['episode_no'] as num?)?.toInt() ?? 1,
        totalEpisodes: (map['total_episodes'] as num?)?.toInt() ?? 0,
        positionSec: (map['position_sec'] as num?)?.toInt() ?? 0,
        coverUrl: map['cover_url']?.toString().trim() ?? '',
      );
      return snap.isValid ? snap : null;
    } catch (_) {
      return null;
    }
  }
}

/// Persisted snapshot of the user's saved Watchlist for 2-day reminders.
class SavedDramaSnapshot {
  final String dramaId;
  final String title;
  final int count;

  const SavedDramaSnapshot({
    required this.dramaId,
    required this.title,
    required this.count,
  });

  bool get isValid => count > 0 && title.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'drama_id': dramaId,
        'title': title,
        'count': count,
      };

  static SavedDramaSnapshot? fromJsonString(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final map = jsonDecode(raw);
      if (map is! Map<String, dynamic>) return null;
      final snap = SavedDramaSnapshot(
        dramaId: map['drama_id']?.toString().trim() ?? '',
        title: map['title']?.toString().trim() ?? '',
        count: (map['count'] as num?)?.toInt() ?? 0,
      );
      return snap.isValid ? snap : null;
    } catch (_) {
      return null;
    }
  }
}

/// Context inputs used to personalize and localize scheduled local notifications.
class LocalNotificationContext {
  final String languageCode;
  final bool isVip;
  final int rewardDailyLimit;
  final UnfinishedDramaSnapshot? unfinishedDrama;
  final SavedDramaSnapshot? savedDrama;

  const LocalNotificationContext({
    required this.languageCode,
    this.isVip = false,
    this.rewardDailyLimit = 3,
    this.unfinishedDrama,
    this.savedDrama,
  });
}

/// Parsed deep-link payload when a user taps a local notification.
class LocalNotificationPayload {
  final String scenarioKey;
  final String action; // 'open_drama' | 'open_watchlist' | 'open_home'
  final String? dramaId;
  final String? title;
  final int? episodeNo;
  final int? positionSec;
  final String? coverUrl;

  const LocalNotificationPayload({
    required this.scenarioKey,
    required this.action,
    this.dramaId,
    this.title,
    this.episodeNo,
    this.positionSec,
    this.coverUrl,
  });

  String encode() => jsonEncode({
        'scenario': scenarioKey,
        'action': action,
        if (dramaId != null && dramaId!.isNotEmpty) 'drama_id': dramaId,
        if (title != null && title!.isNotEmpty) 'title': title,
        if (episodeNo != null && episodeNo! > 0) 'episode_no': episodeNo,
        if (positionSec != null && positionSec! > 0) 'position_sec': positionSec,
        if (coverUrl != null && coverUrl!.isNotEmpty) 'cover_url': coverUrl,
      });

  static LocalNotificationPayload? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      final scenario = decoded['scenario']?.toString().trim() ?? '';
      final action = decoded['action']?.toString().trim() ?? 'open_home';
      if (scenario.isEmpty) return null;
      return LocalNotificationPayload(
        scenarioKey: scenario,
        action: action,
        dramaId: decoded['drama_id']?.toString().trim(),
        title: decoded['title']?.toString().trim(),
        episodeNo: (decoded['episode_no'] as num?)?.toInt(),
        positionSec: (decoded['position_sec'] as num?)?.toInt(),
        coverUrl: decoded['cover_url']?.toString().trim(),
      );
    } catch (_) {
      return null;
    }
  }
}

/// A single concrete local notification scheduled in device local time.
class PlannedLocalNotification {
  final LocalNotificationScenario scenario;
  final DateTime scheduledAt;
  final String title;
  final String body;
  final LocalNotificationPayload payload;

  const PlannedLocalNotification({
    required this.scenario,
    required this.scheduledAt,
    required this.title,
    required this.body,
    required this.payload,
  });

  int get id => scenario.id;
}

/// Pure, deterministic scheduler for all 9 local push notification scenarios.
///
/// Key UX safeguards:
/// - All timestamps are computed in the user's **local device wall-clock time**.
/// - **Quiet hours (`22:30 – 07:30`)**: relative-delay reminders are shifted to
///   `08:15` local time so users are never woken up at night.
/// - **Anti-spam spacing (`>= 90 min`)**: lower-priority generic reminders
///   automatically yield/shift when a personalized reminder already occupies
///   the same time window.
class LocalNotificationPlanner {
  LocalNotificationPlanner._();

  static const int quietHoursStartMinutes = 22 * 60 + 30; // 22:30
  static const int quietHoursEndMinutes = 7 * 60 + 30; // 07:30
  static const Duration minNotificationGap = Duration(minutes: 90);
  static const Duration continueQuickDelay = Duration(hours: 3);

  /// Shifts any timestamp inside quiet hours (`22:30 – 07:30`) to `08:15` local.
  static DateTime clampOutsideQuietHours(DateTime candidate) {
    final mins = candidate.hour * 60 + candidate.minute;
    if (mins >= quietHoursStartMinutes) {
      final nextDay = candidate.add(const Duration(days: 1));
      return DateTime(nextDay.year, nextDay.month, nextDay.day, 8, 15);
    }
    if (mins < quietHoursEndMinutes) {
      return DateTime(candidate.year, candidate.month, candidate.day, 8, 15);
    }
    return candidate;
  }

  /// Next occurrence of `[hour]:[minute]` local time at least [minLead] after [now].
  static DateTime nextSlot(
    DateTime now, {
    required int hour,
    required int minute,
    Duration minLead = const Duration(hours: 2),
  }) {
    var slot = DateTime(now.year, now.month, now.day, hour, minute);
    if (slot.isBefore(now.add(minLead))) {
      slot = slot.add(const Duration(days: 1));
    }
    return slot;
  }

  /// Exact `[hour]:[minute]` local time [daysAhead] calendar days from [now].
  static DateTime slotDaysFrom(
    DateTime now, {
    required int daysAhead,
    required int hour,
    required int minute,
  }) {
    final targetDay = now.add(Duration(days: daysAhead));
    return DateTime(targetDay.year, targetDay.month, targetDay.day, hour, minute);
  }

  static bool _hasConflict(DateTime candidate, List<DateTime> occupied) {
    for (final existing in occupied) {
      if (candidate.difference(existing).abs() < minNotificationGap) {
        return true;
      }
    }
    return false;
  }

  /// Builds the full personalized, localized schedule for [now] (device local time).
  static List<PlannedLocalNotification> buildPlan({
    required DateTime now,
    required LocalNotificationContext context,
  }) {
    final lang = context.languageCode;
    String tr(String key) => AppStrings.tr(lang, key);

    final plan = <PlannedLocalNotification>[];
    final occupiedTimes = <DateTime>[];

    void addItem(PlannedLocalNotification item) {
      plan.add(item);
      occupiedTimes.add(item.scheduledAt);
    }

    final unfinished = context.unfinishedDrama;
    final hasUnfinished = unfinished != null && unfinished.isUnfinished;

    // -------------------------------------------------------------------------
    // 1. Continue Watching (Quick): +3h after exiting mid-drama (quiet-hour safe)
    // -------------------------------------------------------------------------
    if (hasUnfinished) {
      final quickAt = clampOutsideQuietHours(now.add(continueQuickDelay));
      addItem(
        PlannedLocalNotification(
          scenario: LocalNotificationScenario.continueWatchingQuick,
          scheduledAt: quickAt,
          title: tr('notif_continue_quick_title'),
          body: tr('notif_continue_quick_body')
              .replaceAll('{title}', unfinished.title)
              .replaceAll('{ep}', '${unfinished.episodeNo}'),
          payload: LocalNotificationPayload(
            scenarioKey: LocalNotificationScenario.continueWatchingQuick.key,
            action: 'open_drama',
            dramaId: unfinished.dramaId,
            title: unfinished.title,
            episodeNo: unfinished.episodeNo,
            positionSec: unfinished.positionSec,
            coverUrl: unfinished.coverUrl,
          ),
        ),
      );

      // -----------------------------------------------------------------------
      // 2. Continue Watching (Next Evening Prime): next day 20:30 local time
      // -----------------------------------------------------------------------
      var eveningContinueAt = slotDaysFrom(now, daysAhead: 1, hour: 20, minute: 30);
      if (_hasConflict(eveningContinueAt, occupiedTimes)) {
        eveningContinueAt = slotDaysFrom(now, daysAhead: 2, hour: 20, minute: 30);
      }
      addItem(
        PlannedLocalNotification(
          scenario: LocalNotificationScenario.continueWatchingNextEvening,
          scheduledAt: eveningContinueAt,
          title: tr('notif_continue_evening_title')
              .replaceAll('{title}', unfinished.title)
              .replaceAll('{next_ep}', '${unfinished.nextEpisodeNo}'),
          body: tr('notif_continue_evening_body'),
          payload: LocalNotificationPayload(
            scenarioKey:
                LocalNotificationScenario.continueWatchingNextEvening.key,
            action: 'open_drama',
            dramaId: unfinished.dramaId,
            title: unfinished.title,
            episodeNo: unfinished.episodeNo,
            positionSec: unfinished.positionSec,
            coverUrl: unfinished.coverUrl,
          ),
        ),
      );
    }

    // -------------------------------------------------------------------------
    // 7. Watchlist Saved Drama Reminder: +2 days at 19:30 local time
    // -------------------------------------------------------------------------
    final saved = context.savedDrama;
    if (saved != null && saved.isValid) {
      final watchlistAt = slotDaysFrom(now, daysAhead: 2, hour: 19, minute: 30);
      addItem(
        PlannedLocalNotification(
          scenario: LocalNotificationScenario.watchlistSavedReminder,
          scheduledAt: watchlistAt,
          title: tr('notif_watchlist_title'),
          body: tr('notif_watchlist_body').replaceAll('{title}', saved.title),
          payload: LocalNotificationPayload(
            scenarioKey: LocalNotificationScenario.watchlistSavedReminder.key,
            action: 'open_watchlist',
            dramaId: saved.dramaId,
            title: saved.title,
          ),
        ),
      );
    }

    // -------------------------------------------------------------------------
    // 8. 3-Day Inactivity Comeback: +3 days at 19:45 local time
    // -------------------------------------------------------------------------
    addItem(
      PlannedLocalNotification(
        scenario: LocalNotificationScenario.inactive3DaysComeback,
        scheduledAt: slotDaysFrom(now, daysAhead: 3, hour: 19, minute: 45),
        title: tr('notif_inactive_3d_title'),
        body: tr('notif_inactive_3d_body'),
        payload: LocalNotificationPayload(
          scenarioKey: LocalNotificationScenario.inactive3DaysComeback.key,
          action: 'open_home',
        ),
      ),
    );

    // -------------------------------------------------------------------------
    // 9. 7-Day Inactivity Win-Back: +7 days at 20:00 local time
    // -------------------------------------------------------------------------
    addItem(
      PlannedLocalNotification(
        scenario: LocalNotificationScenario.inactive7DaysWinback,
        scheduledAt: slotDaysFrom(now, daysAhead: 7, hour: 20, minute: 0),
        title: tr('notif_inactive_7d_title'),
        body: tr('notif_inactive_7d_body'),
        payload: LocalNotificationPayload(
          scenarioKey: LocalNotificationScenario.inactive7DaysWinback.key,
          action: 'open_home',
        ),
      ),
    );

    // -------------------------------------------------------------------------
    // 3. Morning Fresh Start: upcoming 08:15 (shifts +1 day if slot occupied)
    // -------------------------------------------------------------------------
    var morningAt = nextSlot(
      now,
      hour: 8,
      minute: 15,
      minLead: const Duration(hours: 4),
    );
    if (_hasConflict(morningAt, occupiedTimes)) {
      morningAt = morningAt.add(const Duration(days: 1));
    }
    if (!_hasConflict(morningAt, occupiedTimes)) {
      addItem(
        PlannedLocalNotification(
          scenario: LocalNotificationScenario.morningFreshStart,
          scheduledAt: morningAt,
          title: tr('notif_morning_title'),
          body: tr('notif_morning_body'),
          payload: LocalNotificationPayload(
            scenarioKey: LocalNotificationScenario.morningFreshStart.key,
            action: 'open_home',
          ),
        ),
      );
    }

    // -------------------------------------------------------------------------
    // 4. Lunch Break Reel: upcoming 12:15 (at least 3h from now)
    // -------------------------------------------------------------------------
    var lunchAt = nextSlot(
      now,
      hour: 12,
      minute: 15,
      minLead: const Duration(hours: 3),
    );
    if (_hasConflict(lunchAt, occupiedTimes)) {
      lunchAt = lunchAt.add(const Duration(days: 1));
    }
    if (!_hasConflict(lunchAt, occupiedTimes)) {
      addItem(
        PlannedLocalNotification(
          scenario: LocalNotificationScenario.lunchBreakReel,
          scheduledAt: lunchAt,
          title: tr('notif_lunch_title'),
          body: tr('notif_lunch_body'),
          payload: LocalNotificationPayload(
            scenarioKey: LocalNotificationScenario.lunchBreakReel.key,
            action: 'open_home',
          ),
        ),
      );
    }

    // -------------------------------------------------------------------------
    // 5. Evening Prime Relaxation: upcoming 20:30 (shifts if personalized evening exists)
    // -------------------------------------------------------------------------
    var eveningAt = nextSlot(
      now,
      hour: 20,
      minute: 30,
      minLead: const Duration(hours: 3),
    );
    if (_hasConflict(eveningAt, occupiedTimes)) {
      eveningAt = eveningAt.add(const Duration(days: 1));
    }
    if (!_hasConflict(eveningAt, occupiedTimes)) {
      addItem(
        PlannedLocalNotification(
          scenario: LocalNotificationScenario.eveningRelaxPrime,
          scheduledAt: eveningAt,
          title: tr('notif_evening_title'),
          body: tr('notif_evening_body'),
          payload: LocalNotificationPayload(
            scenarioKey: LocalNotificationScenario.eveningRelaxPrime.key,
            action: 'open_home',
          ),
        ),
      );
    }

    // -------------------------------------------------------------------------
    // 6. Daily Free Unlocks Reset: next morning 09:00 (non-VIP with reward_number > 0)
    // -------------------------------------------------------------------------
    if (!context.isVip && context.rewardDailyLimit > 0) {
      var freeUnlockAt = slotDaysFrom(now, daysAhead: 1, hour: 9, minute: 0);
      if (_hasConflict(freeUnlockAt, occupiedTimes)) {
        freeUnlockAt = slotDaysFrom(now, daysAhead: 2, hour: 9, minute: 0);
      }
      if (!_hasConflict(freeUnlockAt, occupiedTimes)) {
        addItem(
          PlannedLocalNotification(
            scenario: LocalNotificationScenario.dailyFreeUnlockReset,
            scheduledAt: freeUnlockAt,
            title: tr('notif_free_unlock_title'),
            body: tr('notif_free_unlock_body')
                .replaceAll('{limit}', '${context.rewardDailyLimit}'),
            payload: hasUnfinished
                ? LocalNotificationPayload(
                    scenarioKey:
                        LocalNotificationScenario.dailyFreeUnlockReset.key,
                    action: 'open_drama',
                    dramaId: unfinished.dramaId,
                    title: unfinished.title,
                    episodeNo: unfinished.episodeNo,
                    positionSec: unfinished.positionSec,
                    coverUrl: unfinished.coverUrl,
                  )
                : LocalNotificationPayload(
                    scenarioKey:
                        LocalNotificationScenario.dailyFreeUnlockReset.key,
                    action: 'open_home',
                  ),
          ),
        );
      }
    }

    plan.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return plan;
  }
}
