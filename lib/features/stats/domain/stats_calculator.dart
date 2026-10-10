import '../../emom/domain/models/workout_log.dart';
import 'models/goal.dart';

/// A half-open date range [start, end).
class DateRange {
  const DateRange(this.start, this.end);
  final DateTime start;
  final DateTime end;

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
}

/// Pure functions that turn the raw [WorkoutLog] history into the numbers the
/// stats screen, goals and streak flames need.
///
/// Rep accounting mirrors how the timer actually drives a session:
/// * In an *alternating* EMOM each completed interval performs exactly one
///   movement, cycling through the list, so a movement's reps are multiplied
///   by how many intervals landed on it.
/// * In a *straight* EMOM every completed interval performs the whole list,
///   so each movement's reps are multiplied by the number of completed rounds.
class StatsCalculator {
  const StatsCalculator._();

  static DateTime _dayStart(DateTime t) => DateTime(t.year, t.month, t.day);

  static bool _matches(String movementName, String target) =>
      movementName.trim().toLowerCase() == target.trim().toLowerCase();

  static int repsForMovementInLog(WorkoutLog log, String movementName) {
    var total = 0;
    for (final round in log.effectiveRounds.where((round) => round.completed)) {
      for (final item in round.movements) {
        if (_matches(item.name, movementName)) {
          total += item.reps;
        }
      }
    }
    return total;
  }

  static int totalRepsInLog(WorkoutLog log) => log.totalReps;

  static int activeSecondsInLog(WorkoutLog log) =>
      log.activeDurationMilliseconds ~/ 1000;

  static bool isCompletedWorkout(WorkoutLog log) => log.completedRounds > 0;

  /// The contribution of a single log towards [goal].
  static int valueForGoal(WorkoutLog log, Goal goal) {
    switch (goal.metric) {
      case GoalMetric.workouts:
        return isCompletedWorkout(log) ? 1 : 0;
      case GoalMetric.reps:
        final movement = goal.movementName;
        if (movement == null) {
          return totalRepsInLog(log);
        }
        return repsForMovementInLog(log, movement);
    }
  }

  static DateRange periodRange(GoalPeriod period, DateTime now) {
    switch (period) {
      case GoalPeriod.daily:
        final start = _dayStart(now);
        return DateRange(start, start.add(const Duration(days: 1)));
      case GoalPeriod.weekly:
        // ISO-style week, Monday as the first day.
        final start = _dayStart(now).subtract(
          Duration(days: (now.weekday - DateTime.monday)),
        );
        return DateRange(start, start.add(const Duration(days: 7)));
      case GoalPeriod.monthly:
        final start = DateTime(now.year, now.month);
        final end = DateTime(now.year, now.month + 1);
        return DateRange(start, end);
    }
  }

  /// Progress towards [goal] within the period that contains [now].
  static int periodProgress(List<WorkoutLog> logs, Goal goal, DateTime now) {
    final range = periodRange(goal.period, now);
    var sum = 0;
    for (final log in logs) {
      if (range.contains(log.timestamp)) {
        sum += valueForGoal(log, goal);
      }
    }
    return sum;
  }

  /// The canonical start of the period (day-start / Monday / 1st of month)
  /// that contains [t].
  static DateTime _periodStart(GoalPeriod period, DateTime t) =>
      periodRange(period, t).start;

  /// The start of the period immediately before the one starting at [start].
  static DateTime _previousPeriodStart(GoalPeriod period, DateTime start) {
    switch (period) {
      case GoalPeriod.daily:
        return start.subtract(const Duration(days: 1));
      case GoalPeriod.weekly:
        return start.subtract(const Duration(days: 7));
      case GoalPeriod.monthly:
        return DateTime(start.year, start.month - 1);
    }
  }

  /// Totals for [goal] bucketed by the start of each period.
  static Map<DateTime, int> _periodTotals(List<WorkoutLog> logs, Goal goal) {
    final map = <DateTime, int>{};
    for (final log in logs) {
      final value = valueForGoal(log, goal);
      if (value <= 0) {
        continue;
      }
      final key = _periodStart(goal.period, log.timestamp);
      map[key] = (map[key] ?? 0) + value;
    }
    return map;
  }

  /// Current streak of consecutive periods that hit [goal]'s target — days for
  /// a daily goal, Monday-anchored weeks for weekly, calendar months for
  /// monthly.
  ///
  /// The current period is given grace: if it is not met yet the streak is
  /// measured up to the previous period, so an in-progress day/week/month never
  /// "burns" the flame.
  static int currentStreak(List<WorkoutLog> logs, Goal goal, DateTime now) {
    final totals = _periodTotals(logs, goal);
    var period = _periodStart(goal.period, now);
    if ((totals[period] ?? 0) < goal.target) {
      period = _previousPeriodStart(goal.period, period);
    }
    var streak = 0;
    while ((totals[period] ?? 0) >= goal.target) {
      streak++;
      period = _previousPeriodStart(goal.period, period);
    }
    return streak;
  }

  /// Longest streak ever achieved for [goal] (for a "best" badge).
  static int bestStreak(List<WorkoutLog> logs, Goal goal) {
    final totals = _periodTotals(logs, goal)
      ..removeWhere((_, value) => value < goal.target);
    if (totals.isEmpty) {
      return 0;
    }
    final keys = totals.keys.toList()..sort();
    var best = 1;
    var run = 1;
    for (var i = 1; i < keys.length; i++) {
      if (_previousPeriodStart(goal.period, keys[i]) == keys[i - 1]) {
        run++;
        if (run > best) {
          best = run;
        }
      } else {
        run = 1;
      }
    }
    return best;
  }

  static bool isMetThisPeriod(List<WorkoutLog> logs, Goal goal, DateTime now) {
    return periodProgress(logs, goal, now) >= goal.target;
  }

  // --- App-wide aggregates -------------------------------------------------

  /// Consecutive calendar days (ending today, with grace for today) that have
  /// at least one completed workout. The hero flame of the stats screen.
  static int activeDayStreak(List<WorkoutLog> logs, DateTime now) {
    final activeDays = <DateTime>{};
    for (final log in logs) {
      if (isCompletedWorkout(log)) {
        activeDays.add(_dayStart(log.timestamp));
      }
    }
    if (activeDays.isEmpty) {
      return 0;
    }
    var day = _dayStart(now);
    if (!activeDays.contains(day)) {
      day = day.subtract(const Duration(days: 1));
    }
    var streak = 0;
    while (activeDays.contains(day)) {
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  static bool didWorkoutToday(List<WorkoutLog> logs, DateTime now) {
    final today = _dayStart(now);
    return logs.any(
        (log) => isCompletedWorkout(log) && _dayStart(log.timestamp) == today);
  }

  static int totalWorkouts(List<WorkoutLog> logs) =>
      logs.where(isCompletedWorkout).length;

  static int totalReps(List<WorkoutLog> logs) =>
      logs.fold(0, (sum, log) => sum + totalRepsInLog(log));

  static int totalActiveSeconds(List<WorkoutLog> logs) =>
      logs.fold(0, (sum, log) => sum + activeSecondsInLog(log));

  /// Reps per movement across [logs], highest first.
  static List<MapEntry<String, int>> repsByMovement(List<WorkoutLog> logs) {
    final map = <String, int>{};
    for (final log in logs) {
      for (final round
          in log.effectiveRounds.where((round) => round.completed)) {
        for (final item in round.movements) {
          map[item.name] = (map[item.name] ?? 0) + item.reps;
        }
      }
    }
    final entries = map.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }

  /// Reps for each of the last [days] calendar days, oldest first.
  static List<DailyBar> lastDaysReps(
    List<WorkoutLog> logs,
    DateTime now, {
    int days = 7,
  }) {
    final today = _dayStart(now);
    final buckets = <DateTime, int>{};
    for (final log in logs) {
      final day = _dayStart(log.timestamp);
      buckets[day] = (buckets[day] ?? 0) + totalRepsInLog(log);
    }
    final result = <DailyBar>[];
    for (var i = days - 1; i >= 0; i--) {
      final day = today.subtract(Duration(days: i));
      result.add(DailyBar(day, buckets[day] ?? 0));
    }
    return result;
  }
}

class DailyBar {
  const DailyBar(this.day, this.value);
  final DateTime day;
  final int value;
}
