import 'package:d202_shortdrama/core/l10n/app_l10n.dart';
import 'package:d202_shortdrama/services/local_notification_planner.dart';
import 'package:d202_shortdrama/services/local_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  test('All 13 language packs define complete notif_* localization strings and placeholders', () {
    const requiredKeys = [
      'notif_channel_name',
      'notif_channel_desc',
      'notif_continue_quick_title',
      'notif_continue_quick_body',
      'notif_continue_evening_title',
      'notif_continue_evening_body',
      'notif_morning_title',
      'notif_morning_body',
      'notif_lunch_title',
      'notif_lunch_body',
      'notif_evening_title',
      'notif_evening_body',
      'notif_free_unlock_title',
      'notif_free_unlock_body',
      'notif_watchlist_title',
      'notif_watchlist_body',
      'notif_inactive_3d_title',
      'notif_inactive_3d_body',
      'notif_inactive_7d_title',
      'notif_inactive_7d_body',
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
      expect(pack.ui['notif_continue_quick_body'], contains('{title}'));
      expect(pack.ui['notif_continue_quick_body'], contains('{ep}'));
      expect(pack.ui['notif_continue_evening_title'], contains('{title}'));
      expect(pack.ui['notif_continue_evening_title'], contains('{next_ep}'));
      expect(pack.ui['notif_free_unlock_body'], contains('{limit}'));
      expect(pack.ui['notif_watchlist_body'], contains('{title}'));
    }
  });

  test('Full non-VIP user with unfinished drama & watchlist gets all 9 scenarios with >= 90m anti-spam gap', () {
    final now = DateTime(2026, 12, 9, 14, 0); // 14:00 local device time
    final plan = LocalNotificationPlanner.buildPlan(
      now: now,
      context: const LocalNotificationContext(
        languageCode: 'vi',
        isVip: false,
        rewardDailyLimit: 3,
        unfinishedDrama: UnfinishedDramaSnapshot(
          dramaId: 'd_secret',
          title: 'Vương Quốc Bí Mật',
          episodeNo: 5,
          totalEpisodes: 58,
          positionSec: 42,
        ),
        savedDrama: SavedDramaSnapshot(
          dramaId: 'd_revenge',
          title: 'Sự Đòi Hỏi Của Emma',
          count: 2,
        ),
      ),
    );

    expect(plan.length, 9);
    expect(
      plan.map((e) => e.scenario).toSet(),
      equals(LocalNotificationScenario.values.toSet()),
    );

    // Every notification is strictly in the future and outside quiet hours (22:30 - 07:30)
    for (final item in plan) {
      expect(item.scheduledAt.isAfter(now), isTrue);
      final mins = item.scheduledAt.hour * 60 + item.scheduledAt.minute;
      expect(mins, greaterThanOrEqualTo(7 * 60 + 30));
      expect(mins, lessThan(22 * 60 + 30));
    }

    // No two notifications land within 90 minutes of each other
    for (var i = 1; i < plan.length; i++) {
      final gap = plan[i].scheduledAt.difference(plan[i - 1].scheduledAt);
      expect(
        gap,
        greaterThanOrEqualTo(LocalNotificationPlanner.minNotificationGap),
        reason:
            'Collision between ${plan[i - 1].scenario.key} (${plan[i - 1].scheduledAt}) '
            'and ${plan[i].scenario.key} (${plan[i].scheduledAt})',
      );
    }

    final quick = plan.firstWhere(
      (e) => e.scenario == LocalNotificationScenario.continueWatchingQuick,
    );
    expect(quick.scheduledAt, DateTime(2026, 12, 9, 17, 0));
    expect(quick.body, contains('Vương Quốc Bí Mật'));
    expect(quick.body, contains('5'));
    expect(quick.payload.action, 'open_drama');
    expect(quick.payload.dramaId, 'd_secret');
    expect(quick.payload.episodeNo, 5);
    expect(quick.payload.positionSec, 42);

    final nextEvening = plan.firstWhere(
      (e) => e.scenario == LocalNotificationScenario.continueWatchingNextEvening,
    );
    expect(nextEvening.scheduledAt, DateTime(2026, 12, 10, 20, 30));
    expect(nextEvening.title, contains('6'));
    expect(nextEvening.title, contains('Vương Quốc Bí Mật'));

    final inactive3d = plan.firstWhere(
      (e) => e.scenario == LocalNotificationScenario.inactive3DaysComeback,
    );
    expect(inactive3d.scheduledAt, DateTime(2026, 12, 12, 19, 45));

    final inactive7d = plan.firstWhere(
      (e) => e.scenario == LocalNotificationScenario.inactive7DaysWinback,
    );
    expect(inactive7d.scheduledAt, DateTime(2026, 12, 16, 20, 0));

    final freeUnlock = plan.firstWhere(
      (e) => e.scenario == LocalNotificationScenario.dailyFreeUnlockReset,
    );
    expect(freeUnlock.body, contains('3'));
  });

  test('Quiet hours (22:30 - 07:30) automatically shift late-night continue reminder to 08:15 next morning', () {
    // Exited at 21:00 -> +3h would be 00:00 (midnight) -> must clamp to 08:15 next morning
    final lateNight = DateTime(2026, 12, 9, 21, 0);
    final plan = LocalNotificationPlanner.buildPlan(
      now: lateNight,
      context: const LocalNotificationContext(
        languageCode: 'en',
        unfinishedDrama: UnfinishedDramaSnapshot(
          dramaId: 'd_1',
          title: 'Billionaire Secret',
          episodeNo: 3,
          totalEpisodes: 40,
        ),
      ),
    );

    final quick = plan.firstWhere(
      (e) => e.scenario == LocalNotificationScenario.continueWatchingQuick,
    );
    expect(quick.scheduledAt, DateTime(2026, 12, 10, 8, 15));
    expect(quick.body, contains('Billionaire Secret'));
    expect(quick.body, contains('3'));

    // Early morning 02:30 -> +3h = 05:30 -> clamps to 08:15 same morning
    expect(
      LocalNotificationPlanner.clampOutsideQuietHours(
        DateTime(2026, 12, 10, 5, 30),
      ),
      DateTime(2026, 12, 10, 8, 15),
    );
  });

  test('VIP users skip daily_free_unlock_reset and completed dramas skip continue-watching reminders', () {
    final now = DateTime(2026, 12, 9, 15, 0);
    final plan = LocalNotificationPlanner.buildPlan(
      now: now,
      context: const LocalNotificationContext(
        languageCode: 'ja',
        isVip: true,
        rewardDailyLimit: 3,
        unfinishedDrama: UnfinishedDramaSnapshot(
          dramaId: 'd_done',
          title: 'Finished Drama',
          episodeNo: 50,
          totalEpisodes: 50,
        ),
      ),
    );

    final scenarios = plan.map((e) => e.scenario).toSet();
    expect(scenarios, isNot(contains(LocalNotificationScenario.dailyFreeUnlockReset)));
    expect(scenarios, isNot(contains(LocalNotificationScenario.continueWatchingQuick)));
    expect(scenarios, isNot(contains(LocalNotificationScenario.continueWatchingNextEvening)));
    expect(scenarios, contains(LocalNotificationScenario.morningFreshStart));
    expect(scenarios, contains(LocalNotificationScenario.lunchBreakReel));
    expect(scenarios, contains(LocalNotificationScenario.eveningRelaxPrime));
    expect(scenarios, contains(LocalNotificationScenario.inactive3DaysComeback));
    expect(scenarios, contains(LocalNotificationScenario.inactive7DaysWinback));
    // Verify Japanese localization applied
    expect(
      plan.firstWhere((e) => e.scenario == LocalNotificationScenario.inactive3DaysComeback).title,
      contains('3日'),
    );
  });

  test('LocalNotificationPayload encodes and parses deep-link fields accurately', () {
    const payload = LocalNotificationPayload(
      scenarioKey: 'continue_watching_quick',
      action: 'open_drama',
      dramaId: 'drama_42',
      title: 'My CEO',
      episodeNo: 7,
      positionSec: 55,
      coverUrl: 'https://cdn.example.com/42.jpg',
    );
    final decoded = LocalNotificationPayload.tryParse(payload.encode());
    expect(decoded, isNotNull);
    expect(decoded!.scenarioKey, 'continue_watching_quick');
    expect(decoded.action, 'open_drama');
    expect(decoded.dramaId, 'drama_42');
    expect(decoded.title, 'My CEO');
    expect(decoded.episodeNo, 7);
    expect(decoded.positionSec, 55);
    expect(decoded.coverUrl, 'https://cdn.example.com/42.jpg');
  });

  test('buildDeviceLocation maps local wall-clock TZDateTime accurately to UTC', () {
    final vnLocation = LocalNotificationService.buildDeviceLocation(
      offset: const Duration(hours: 7),
      abbreviation: 'ICT',
    );
    expect(vnLocation.name, 'UTC+07:00');
    final vnEvening = tz.TZDateTime(vnLocation, 2026, 12, 9, 20, 30);
    expect(vnEvening.toUtc(), DateTime.utc(2026, 12, 9, 13, 30));

    final usEastLocation = LocalNotificationService.buildDeviceLocation(
      offset: const Duration(hours: -5),
      abbreviation: 'EST',
    );
    expect(usEastLocation.name, 'UTC-05:00');
    final usEvening = tz.TZDateTime(usEastLocation, 2026, 12, 9, 20, 30);
    expect(usEvening.toUtc(), DateTime.utc(2026, 12, 10, 1, 30));

    final indiaLocation = LocalNotificationService.buildDeviceLocation(
      offset: const Duration(hours: 5, minutes: 30),
      abbreviation: 'IST',
    );
    expect(indiaLocation.name, 'UTC+05:30');
    expect(LocalNotificationService.formatFixedOffsetZoneId(Duration.zero), 'UTC');
  });
}
