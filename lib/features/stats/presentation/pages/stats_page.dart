import 'package:flutter/material.dart';

import '../../../../app/localization/app_localizations.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../emom/data/workout_history_repository.dart';
import '../../../emom/domain/models/workout_log.dart';
import '../../../notifications/goal_notification_service.dart';
import '../../domain/models/goal.dart';
import '../../domain/stats_calculator.dart';
import '../widgets/animated_counter.dart';
import '../widgets/flame_widget.dart';
import '../widgets/progress_ring.dart';

class StatsTab extends StatefulWidget {
  const StatsTab({super.key, required this.repository});

  final WorkoutHistoryRepository repository;

  @override
  State<StatsTab> createState() => StatsTabState();
}

enum StatsRange { total, week, month }

class StatsTabState extends State<StatsTab> {
  List<WorkoutLog> _logs = const [];
  List<Goal> _goals = const [];
  List<String> _movementLibrary = const [];
  bool _loading = true;
  StatsRange _range = StatsRange.total;

  @override
  void initState() {
    super.initState();
    reload();
  }

  /// Re-reads history + goals. Called by the host when this tab becomes
  /// visible or after a workout finishes.
  Future<void> reload() async {
    final results = await Future.wait([
      widget.repository.loadHistory(),
      widget.repository.loadGoals(),
      widget.repository.loadMovementLibrary(),
    ]);
    if (!mounted) {
      return;
    }
    setState(() {
      _logs = results[0] as List<WorkoutLog>;
      _goals = results[1] as List<Goal>;
      _movementLibrary = results[2] as List<String>;
      _loading = false;
    });
  }

  Future<void> _persistGoals() async {
    await widget.repository.saveGoals(_goals);
    if (!mounted) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    await GoalNotificationService.instance
        .scheduleGoalReminders(l10n, _goals, _logs);
  }

  Future<void> _openGoalEditor({Goal? existing}) async {
    final result = await showModalBottomSheet<_GoalEditResult>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _GoalEditorSheet(
        existing: existing,
        movementLibrary: _movementLibrary,
      ),
    );
    if (result == null) {
      return;
    }

    setState(() {
      if (result.delete && existing != null) {
        _goals = _goals.where((g) => g.id != existing.id).toList();
      } else if (result.goal != null) {
        final goal = result.goal!;
        final index = _goals.indexWhere((g) => g.id == goal.id);
        if (index >= 0) {
          final next = List<Goal>.from(_goals);
          next[index] = goal;
          _goals = next;
        } else {
          _goals = [..._goals, goal];
        }
      }
    });
    await _persistGoals();
  }

  DateRange? _rangeFor(StatsRange range, DateTime now) {
    switch (range) {
      case StatsRange.total:
        return null;
      case StatsRange.week:
        return StatsCalculator.periodRange(GoalPeriod.weekly, now);
      case StatsRange.month:
        return StatsCalculator.periodRange(GoalPeriod.monthly, now);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final now = DateTime.now();
    final range = _rangeFor(_range, now);
    final scopedLogs = range == null
        ? _logs
        : _logs.where((log) => range.contains(log.timestamp)).toList();

    return RefreshIndicator(
      color: AppTheme.atomicOrange,
      backgroundColor: AppTheme.surfaceContainerHigh,
      onRefresh: reload,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: [
          _SectionHeader(
            title: l10n.goals,
            trailing: _AddButton(onTap: () => _openGoalEditor()),
          ),
          const SizedBox(height: 10),
          if (_goals.isEmpty)
            _EmptyGoals(onTap: () => _openGoalEditor())
          else
            ..._goals.map(
              (goal) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _GoalCard(
                  goal: goal,
                  logs: _logs,
                  now: now,
                  onTap: () => _openGoalEditor(existing: goal),
                ),
              ),
            ),
          const SizedBox(height: 22),
          _SectionHeader(title: l10n.overview),
          const SizedBox(height: 10),
          _RangeSelector(
            value: _range,
            onChanged: (value) => setState(() => _range = value),
          ),
          const SizedBox(height: 12),
          _LifetimeStats(logs: scopedLogs),
          const SizedBox(height: 16),
          _MovementBreakdown(logs: scopedLogs),
          const SizedBox(height: 24),
          _SectionHeader(title: l10n.last7Days),
          const SizedBox(height: 10),
          _WeeklyChart(logs: _logs, now: now),
        ],
      ),
    );
  }
}

String _formatDuration(int totalSeconds) {
  final minutes = totalSeconds ~/ 60;
  if (minutes >= 60) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    return m == 0 ? '${h}h' : '${h}h ${m}m';
  }
  return '${minutes}m';
}

String _periodSuffix(AppLocalizations l10n, GoalPeriod period) {
  switch (period) {
    case GoalPeriod.daily:
      return l10n.goalPerDay;
    case GoalPeriod.weekly:
      return l10n.goalPerWeek;
    case GoalPeriod.monthly:
      return l10n.goalPerMonth;
  }
}

String _periodName(AppLocalizations l10n, GoalPeriod period) {
  switch (period) {
    case GoalPeriod.daily:
      return l10n.daily;
    case GoalPeriod.weekly:
      return l10n.weekly;
    case GoalPeriod.monthly:
      return l10n.monthly;
  }
}

String _goalTitle(AppLocalizations l10n, Goal goal) {
  if (goal.metric == GoalMetric.workouts) {
    return l10n.metricWorkouts;
  }
  final movement = goal.movementName;
  if (movement == null) {
    return l10n.anyMovement;
  }
  return l10n.movementDisplayName(movement);
}

/// Streak length with the unit that matches the goal's period.
String _streakText(AppLocalizations l10n, int n, GoalPeriod period) {
  switch (period) {
    case GoalPeriod.daily:
      return l10n.streakDays(n);
    case GoalPeriod.weekly:
      return l10n.streakWeeks(n);
    case GoalPeriod.monthly:
      return l10n.streakMonths(n);
  }
}

// --- Goal card -------------------------------------------------------------

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.logs,
    required this.now,
    required this.onTap,
  });

  final Goal goal;
  final List<WorkoutLog> logs;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final progress = StatsCalculator.periodProgress(logs, goal, now);
    final ratio = goal.target == 0 ? 0.0 : progress / goal.target;
    final complete = progress >= goal.target;
    final streak = StatsCalculator.currentStreak(logs, goal, now);
    final best = StatsCalculator.bestStreak(logs, goal);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: complete
                ? const Color(0xFF4ADE80).withOpacity(0.4)
                : Colors.white.withOpacity(0.06),
          ),
        ),
        child: Row(
          children: [
            ProgressRing(
              progress: ratio,
              size: 64,
              strokeWidth: 6,
              complete: complete,
              child: complete
                  ? const Icon(Icons.check_rounded,
                      color: Color(0xFF4ADE80), size: 26)
                  : Text(
                      '${(ratio.clamp(0.0, 1.0) * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _goalTitle(l10n, goal),
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          _periodName(l10n, goal.period),
                          style: const TextStyle(
                            color: AppTheme.onSurfaceVariant,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$progress',
                          style: const TextStyle(
                            color: AppTheme.atomicOrange,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        TextSpan(
                          text: ' / ${goal.target}  ',
                          style: const TextStyle(
                            color: AppTheme.onSurface,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text: _periodSuffix(l10n, goal.period),
                          style: const TextStyle(
                            color: AppTheme.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      FlameWidget(
                        size: 20,
                        active: streak > 0,
                        intensity: (streak / 14).clamp(0.15, 1.0),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _streakText(l10n, streak, goal.period),
                        style: const TextStyle(
                          color: AppTheme.onSurface,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (best > streak) ...[
                        const SizedBox(width: 10),
                        Text(
                          '${l10n.bestLabel} ${_streakText(l10n, best, goal.period)}',
                          style: const TextStyle(
                            color: AppTheme.onSurfaceVariant,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyGoals extends StatelessWidget {
  const _EmptyGoals({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 18),
        decoration: BoxDecoration(
          color: AppTheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppTheme.atomicOrange.withOpacity(0.25),
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          children: [
            const Icon(Icons.flag_outlined,
                color: AppTheme.atomicOrange, size: 30),
            const SizedBox(height: 10),
            Text(
              l10n.noGoals,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.noGoalsHint,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppTheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Lifetime stats --------------------------------------------------------

class _LifetimeStats extends StatelessWidget {
  const _LifetimeStats({required this.logs});

  final List<WorkoutLog> logs;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final workouts = StatsCalculator.totalWorkouts(logs);
    final reps = StatsCalculator.totalReps(logs);
    final seconds = StatsCalculator.totalActiveSeconds(logs);

    return Row(
      children: [
        Expanded(
          child: _StatTile(
            icon: Icons.fitness_center,
            value: workouts,
            label: l10n.totalWorkoutsLabel,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile(
            icon: Icons.repeat,
            value: reps,
            label: l10n.totalRepsLabel,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatTile.text(
            icon: Icons.timer_outlined,
            text: _formatDuration(seconds),
            label: l10n.totalTimeLabel,
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.icon,
    required this.value,
    required this.label,
  }) : text = null;

  const _StatTile.text({
    required this.icon,
    required this.text,
    required this.label,
  }) : value = 0;

  final IconData icon;
  final int value;
  final String? text;
  final String label;

  @override
  Widget build(BuildContext context) {
    const numberStyle = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w900,
      color: AppTheme.onSurface,
    );
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Column(
        children: [
          Icon(icon, color: AppTheme.atomicOrange, size: 20),
          const SizedBox(height: 8),
          text != null
              ? Text(text!, style: numberStyle)
              : AnimatedCounter(value: value, style: numberStyle),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppTheme.onSurfaceVariant,
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}

// --- Weekly chart ----------------------------------------------------------

class _WeeklyChart extends StatelessWidget {
  const _WeeklyChart({required this.logs, required this.now});

  final List<WorkoutLog> logs;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final bars = StatsCalculator.lastDaysReps(logs, now, days: 7);
    final maxValue = bars.fold<int>(0, (m, b) => b.value > m ? b.value : m);

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 16, 14, 12),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: SizedBox(
        height: 130,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final bar in bars)
              Expanded(
                child: _ChartBar(
                  value: bar.value,
                  maxValue: maxValue,
                  isToday: bar.day.day == now.day &&
                      bar.day.month == now.month &&
                      bar.day.year == now.year,
                  dayLabel: bar.day.day.toString(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChartBar extends StatelessWidget {
  const _ChartBar({
    required this.value,
    required this.maxValue,
    required this.isToday,
    required this.dayLabel,
  });

  final int value;
  final int maxValue;
  final bool isToday;
  final String dayLabel;

  @override
  Widget build(BuildContext context) {
    final ratio = maxValue == 0 ? 0.0 : value / maxValue;
    const trackHeight = 92.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (value > 0)
            Text(
              '$value',
              style: const TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                color: AppTheme.onSurfaceVariant,
              ),
            ),
          const SizedBox(height: 4),
          SizedBox(
            height: trackHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 700),
                  curve: Curves.easeOutCubic,
                  builder: (context, animated, _) {
                    return Container(
                      height: 4 + animated * (trackHeight - 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: value == 0
                              ? [
                                  AppTheme.surfaceContainerHighest,
                                  AppTheme.surfaceContainerHighest,
                                ]
                              : [
                                  AppTheme.atomicOrange,
                                  const Color(0xFFFFB35C),
                                ],
                        ),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(
            dayLabel,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isToday ? FontWeight.w900 : FontWeight.w600,
              color:
                  isToday ? AppTheme.atomicOrange : AppTheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

// --- Movement breakdown (scoped to the selected range) ---------------------

class _MovementBreakdown extends StatelessWidget {
  const _MovementBreakdown({required this.logs});

  final List<WorkoutLog> logs;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final entries = StatsCalculator.repsByMovement(logs);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(title: l10n.repsPerMovement),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white.withOpacity(0.06)),
          ),
          child: entries.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    l10n.noActivityRange,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: AppTheme.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                )
              : Column(
                  children: [
                    for (var i = 0; i < entries.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      _MovementBar(
                        name: l10n.movementDisplayName(entries[i].key),
                        value: entries[i].value,
                        ratio: entries.first.value == 0
                            ? 0
                            : entries[i].value / entries.first.value,
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _RangeSelector extends StatelessWidget {
  const _RangeSelector({required this.value, required this.onChanged});

  final StatsRange value;
  final ValueChanged<StatsRange> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return _SegmentRow<StatsRange>(
      value: value,
      options: {
        StatsRange.total: l10n.rangeTotal,
        StatsRange.week: l10n.rangeWeek,
        StatsRange.month: l10n.rangeMonth,
      },
      onChanged: onChanged,
    );
  }
}

class _MovementBar extends StatelessWidget {
  const _MovementBar({
    required this.name,
    required this.value,
    required this.ratio,
  });

  final String name;
  final int value;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                style:
                    const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              '$value',
              style: const TextStyle(
                color: AppTheme.atomicOrange,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: ratio.clamp(0.0, 1.0)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (context, animated, _) {
              return LinearProgressIndicator(
                value: animated,
                minHeight: 7,
                backgroundColor: AppTheme.surfaceContainerHighest,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(AppTheme.atomicOrange),
              );
            },
          ),
        ),
      ],
    );
  }
}

// --- Shared small widgets --------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            title,
            style: const TextStyle(
              color: AppTheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.4,
              fontSize: 11,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: AppTheme.atomicOrange.withOpacity(0.12),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.add, color: AppTheme.atomicOrange, size: 16),
            const SizedBox(width: 4),
            Text(
              l10n.addGoal,
              style: const TextStyle(
                color: AppTheme.atomicOrange,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Goal editor sheet -----------------------------------------------------

class _GoalEditResult {
  const _GoalEditResult({this.goal, this.delete = false});
  final Goal? goal;
  final bool delete;
}

class _GoalEditorSheet extends StatefulWidget {
  const _GoalEditorSheet({
    required this.existing,
    required this.movementLibrary,
  });

  final Goal? existing;
  final List<String> movementLibrary;

  @override
  State<_GoalEditorSheet> createState() => _GoalEditorSheetState();
}

class _GoalEditorSheetState extends State<_GoalEditorSheet> {
  late GoalMetric _metric;
  late GoalPeriod _period;
  late String? _movement; // null = all movements
  late final TextEditingController _targetController;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _metric = existing?.metric ?? GoalMetric.reps;
    _period = existing?.period ?? GoalPeriod.weekly;
    _movement = existing?.movementName;
    _targetController =
        TextEditingController(text: (existing?.target ?? 100).toString());
  }

  @override
  void dispose() {
    _targetController.dispose();
    super.dispose();
  }

  void _adjustTarget(int delta) {
    final current = int.tryParse(_targetController.text) ?? 0;
    final step = current >= 200 ? 50 : (current >= 50 ? 10 : 5);
    final next = (current + delta * step).clamp(1, 1000000);
    _targetController.text = next.toString();
  }

  void _save() {
    final target = int.tryParse(_targetController.text.trim()) ?? 0;
    if (target <= 0) {
      return;
    }
    final existing = widget.existing;
    final goal = Goal(
      id: existing?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
      metric: _metric,
      movementName: _metric == GoalMetric.workouts ? null : _movement,
      period: _period,
      target: target.clamp(1, 1000000),
      createdAt: existing?.createdAt ?? DateTime.now(),
    );
    Navigator.of(context).pop(_GoalEditResult(goal: goal));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final movements = widget.movementLibrary.toSet().toList()
      ..sort((a, b) => l10n
          .movementDisplayName(a)
          .toLowerCase()
          .compareTo(l10n.movementDisplayName(b).toLowerCase()));

    return SafeArea(
      child: Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.9),
          decoration: const BoxDecoration(
            color: AppTheme.surfaceContainerLow,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: AppTheme.onSurfaceVariant.withOpacity(0.4),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            widget.existing == null
                                ? l10n.newGoal
                                : l10n.editGoal,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (widget.existing != null)
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(
                              const _GoalEditResult(delete: true),
                            ),
                            icon: const Icon(Icons.delete_outline),
                            color: AppTheme.onSurfaceVariant,
                            tooltip: l10n.deleteGoal,
                          ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _FieldLabel(l10n.goalType),
                    const SizedBox(height: 8),
                    _SegmentRow<GoalMetric>(
                      value: _metric,
                      options: {
                        GoalMetric.reps: l10n.metricReps,
                        GoalMetric.workouts: l10n.metricWorkouts,
                      },
                      onChanged: (value) => setState(() => _metric = value),
                    ),
                    if (_metric == GoalMetric.reps) ...[
                      const SizedBox(height: 18),
                      _FieldLabel(l10n.forMovement),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _ChoiceChip(
                            label: l10n.anyMovement,
                            selected: _movement == null,
                            onTap: () => setState(() => _movement = null),
                          ),
                          for (final name in movements)
                            _ChoiceChip(
                              label: l10n.movementDisplayName(name),
                              selected: _movement == name,
                              onTap: () => setState(() => _movement = name),
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 18),
                    _FieldLabel(l10n.period),
                    const SizedBox(height: 8),
                    _SegmentRow<GoalPeriod>(
                      value: _period,
                      options: {
                        GoalPeriod.daily: l10n.daily,
                        GoalPeriod.weekly: l10n.weekly,
                        GoalPeriod.monthly: l10n.monthly,
                      },
                      onChanged: (value) => setState(() => _period = value),
                    ),
                    const SizedBox(height: 18),
                    _FieldLabel(l10n.target),
                    const SizedBox(height: 8),
                    _TargetField(
                      controller: _targetController,
                      onIncrement: () => _adjustTarget(1),
                      onDecrement: () => _adjustTarget(-1),
                    ),
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.check),
                      label: Text(l10n.saveGoal),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.atomicOrange,
                        foregroundColor: Colors.black,
                        minimumSize: const Size.fromHeight(54),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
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
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        color: AppTheme.onSurfaceVariant,
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
      ),
    );
  }
}

class _SegmentRow<T> extends StatelessWidget {
  const _SegmentRow({
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        children: [
          for (final entry in options.entries)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(entry.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 11),
                  decoration: BoxDecoration(
                    color: entry.key == value
                        ? AppTheme.atomicOrange
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    entry.value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: entry.key == value
                          ? Colors.black
                          : AppTheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? AppTheme.atomicOrange.withOpacity(0.16)
              : AppTheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppTheme.atomicOrange
                : Colors.white.withOpacity(0.06),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? AppTheme.atomicOrange : AppTheme.onSurface,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _TargetField extends StatelessWidget {
  const _TargetField({
    required this.controller,
    required this.onIncrement,
    required this.onDecrement,
  });

  final TextEditingController controller;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onDecrement,
            icon: const Icon(Icons.remove),
            color: AppTheme.onSurfaceVariant,
          ),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: AppTheme.atomicOrange,
              ),
              decoration: const InputDecoration(border: InputBorder.none),
            ),
          ),
          IconButton(
            onPressed: onIncrement,
            icon: const Icon(Icons.add),
            color: AppTheme.atomicOrange,
          ),
        ],
      ),
    );
  }
}
