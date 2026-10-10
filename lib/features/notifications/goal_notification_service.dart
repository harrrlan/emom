import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../app/localization/app_localizations.dart';
import '../emom/domain/models/workout_log.dart';
import '../stats/domain/models/goal.dart';
import '../stats/domain/stats_calculator.dart';

/// Schedules local "goal at risk" reminders shortly before a goal's period
/// ends, so the user gets a nudge before losing a streak.
///
/// Reminder timing per period:
/// * daily   -> 6 hours before the day ends
/// * weekly  -> 1 day before the (Monday-anchored) week ends
/// * monthly -> 5 days before the calendar month ends
class GoalNotificationService {
  GoalNotificationService._();

  static final GoalNotificationService instance = GoalNotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> init() async {
    if (_ready) {
      return;
    }
    tz_data.initializeTimeZones();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();
    try {
      await _plugin.initialize(
        const InitializationSettings(
          android: androidSettings,
          iOS: iosSettings,
        ),
      );
      _ready = true;
    } catch (_) {
      // No notification platform available (e.g. tests, desktop) - reminders
      // are simply skipped.
    }
  }

  Future<void> requestPermissions() async {
    if (!_ready) {
      return;
    }
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  /// Cancels any pending reminders and schedules fresh ones for every goal
  /// that is still short of its target for the current period.
  Future<void> scheduleGoalReminders(
    AppLocalizations l10n,
    List<Goal> goals,
    List<WorkoutLog> logs,
  ) async {
    if (!_ready) {
      return;
    }
    await _plugin.cancelAll();

    final now = DateTime.now();
    for (final goal in goals) {
      final remaining =
          goal.target - StatsCalculator.periodProgress(logs, goal, now);
      if (remaining <= 0) {
        continue;
      }

      final end = StatsCalculator.periodRange(goal.period, now).end;
      final warnAt = switch (goal.period) {
        GoalPeriod.daily => end.subtract(const Duration(hours: 6)),
        GoalPeriod.weekly => end.subtract(const Duration(days: 1)),
        GoalPeriod.monthly => end.subtract(const Duration(days: 5)),
      };
      if (!warnAt.isAfter(now)) {
        continue;
      }

      final unit =
          goal.metric == GoalMetric.workouts ? l10n.metricWorkouts : l10n.reps;
      await _plugin.zonedSchedule(
        _notificationId(goal),
        l10n.goalAtRiskTitle,
        l10n.goalAtRiskBody(remaining, unit, _goalLabel(l10n, goal)),
        tz.TZDateTime.from(warnAt, tz.local),
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'goal_reminders',
            'Goal reminders',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
    }
  }

  String _goalLabel(AppLocalizations l10n, Goal goal) {
    final base = goal.metric == GoalMetric.workouts
        ? l10n.metricWorkouts
        : (goal.movementName == null
            ? l10n.anyMovement
            : l10n.movementDisplayName(goal.movementName!));
    final period = switch (goal.period) {
      GoalPeriod.daily => l10n.daily,
      GoalPeriod.weekly => l10n.weekly,
      GoalPeriod.monthly => l10n.monthly,
    };
    return '$base ($period)';
  }

  int _notificationId(Goal goal) => goal.id.hashCode & 0x7FFFFFFF;
}
