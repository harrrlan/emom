import 'package:flutter/material.dart';

import '../../../../app/localization/app_localizations.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../emom/data/workout_history_repository.dart';
import '../../../emom/domain/models/workout_log.dart';
import '../../../emom/domain/models/workout_round.dart';
import '../../../stats/domain/stats_calculator.dart';

String _formatDateWithTime(BuildContext context, DateTime value) {
  final l10n = AppLocalizations.of(context);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(value.year, value.month, value.day);
  final date = target == today
      ? l10n.today
      : target == today.subtract(const Duration(days: 1))
          ? l10n.yesterday
          : '${value.day.toString().padLeft(2, '0')}.${value.month.toString().padLeft(2, '0')}.${value.year}';
  return '$date · ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
}

String _formatDuration(int milliseconds) {
  final duration = Duration(milliseconds: milliseconds);
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  return duration.inHours > 0
      ? '${duration.inHours}:$minutes:$seconds'
      : '$minutes:$seconds';
}

class HistoryTab extends StatefulWidget {
  const HistoryTab(
      {super.key,
      required this.repository,
      this.onLoadConfiguration,
      this.revision = 0});

  final WorkoutHistoryRepository repository;
  final Future<void> Function(WorkoutLog log)? onLoadConfiguration;
  final int revision;

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  late Future<List<WorkoutLog>> _history;

  @override
  void initState() {
    super.initState();
    _history = widget.repository.loadHistory();
  }

  @override
  void didUpdateWidget(covariant HistoryTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision ||
        oldWidget.repository != widget.repository) {
      _history = widget.repository.loadHistory();
    }
  }

  Future<void> _reload() async {
    final next = widget.repository.loadHistory();
    setState(() => _history = next);
    await next;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FutureBuilder<List<WorkoutLog>>(
      future: _history,
      builder: (context, snapshot) {
        if (!snapshot.hasData &&
            snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final logs = snapshot.data ?? [];
        if (logs.isEmpty) {
          return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.history_rounded,
                size: 52, color: AppTheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(l10n.noWorkouts,
                style: const TextStyle(color: AppTheme.onSurfaceVariant)),
          ]));
        }
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            itemCount: logs.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.recentLogs,
                            style: const TextStyle(
                                fontSize: 26, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 16),
                        Row(children: [
                          _HistoryMetric(
                              value: '${logs.length}',
                              label: l10n.training,
                              icon: Icons.fitness_center),
                          _HistoryMetric(
                              value: '${StatsCalculator.totalReps(logs)}',
                              label: l10n.totalRepsShort,
                              icon: Icons.bolt),
                          _HistoryMetric(
                              value: _formatDuration(logs.fold<int>(
                                  0,
                                  (sum, log) =>
                                      sum + log.activeDurationMilliseconds)),
                              label: l10n.totalTimeLabel,
                              icon: Icons.timer_outlined),
                        ]),
                      ],
                    ));
              }
              final log = logs[index - 1];
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child:
                    _WorkoutCard(log: log, onLoad: widget.onLoadConfiguration),
              );
            },
          ),
        );
      },
    );
  }
}

class _HistoryMetric extends StatelessWidget {
  const _HistoryMetric(
      {required this.value, required this.label, required this.icon});
  final String value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Expanded(
          child: Column(children: [
        Icon(icon, size: 18, color: AppTheme.atomicOrange),
        const SizedBox(height: 6),
        FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value,
                style: const TextStyle(
                    fontSize: 22, fontWeight: FontWeight.w800))),
        const SizedBox(height: 2),
        Text(label,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: AppTheme.onSurfaceVariant, fontSize: 11)),
      ]));
}

class _WorkoutCard extends StatelessWidget {
  const _WorkoutCard({required this.log, this.onLoad});
  final WorkoutLog log;
  final Future<void> Function(WorkoutLog log)? onLoad;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final names = log.effectiveRounds
        .expand((round) => round.movements)
        .map((item) => l10n.movementDisplayName(item.name))
        .toSet()
        .join(' · ');
    final blocks = log.roundBlocks;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppTheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: AppTheme.atomicOrange
                .withValues(alpha: log.isComplete ? 0.25 : 0.10)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Container(
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                          color: AppTheme.atomicOrange.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(12)),
                      child: Icon(
                          log.isComplete
                              ? Icons.check_rounded
                              : Icons.stop_rounded,
                          color: AppTheme.atomicOrange,
                          size: 21)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        Text(_formatDateWithTime(context, log.timestamp),
                            style: const TextStyle(
                                color: AppTheme.onSurfaceVariant,
                                fontSize: 12)),
                        const SizedBox(height: 4),
                        Text(
                            log.isComplete
                                ? l10n.workoutComplete
                                : l10n.partialRound,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 17)),
                      ])),
                ]),
                const SizedBox(height: 16),
                Text(names.isEmpty ? 'EMOM' : names,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 18),
                Row(children: [
                  _HistoryMetric(
                      value: '${log.completedRounds}/${log.totalRounds}',
                      label: l10n.roundsUnit,
                      icon: Icons.refresh_rounded),
                  _HistoryMetric(
                      value: '${log.totalReps}',
                      label: l10n.totalRepsShort,
                      icon: Icons.bolt_rounded),
                  _HistoryMetric(
                      value: _formatDuration(log.activeDurationMilliseconds),
                      label: l10n.totalTimeLabel,
                      icon: Icons.timer_outlined),
                ]),
              ],
            )),
        const Divider(height: 1, color: AppTheme.surfaceContainerHighest),
        ExpansionTile(
          key: PageStorageKey('rounds-${log.timestamp.toIso8601String()}'),
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 18),
          childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
          title: Text(l10n.roundBreakdown,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          subtitle: Text(log.alternating ? l10n.alternating : l10n.straight,
              style: const TextStyle(
                  fontSize: 11, color: AppTheme.onSurfaceVariant)),
          children: [
            for (final block in blocks) _RoundBlockView(block: block),
            const SizedBox(height: 8),
            Text(
                log.hasDetailedRounds
                    ? l10n.plannedRepsHint
                    : l10n.legacyHistoryHint,
                style: const TextStyle(
                    fontSize: 11, color: AppTheme.onSurfaceVariant)),
          ],
        ),
        if (onLoad != null)
          Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              child: OutlinedButton.icon(
                onPressed: () => onLoad!(log),
                icon: const Icon(Icons.replay_rounded, size: 18),
                label: Text(l10n.startingSettings),
              )),
      ]),
    );
  }
}

class _RoundBlockView extends StatelessWidget {
  const _RoundBlockView({required this.block});
  final WorkoutRoundBlock block;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final first = block.first;
    final range = first.number == block.last.number
        ? '${first.number}'
        : '${first.number}–${block.last.number}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
          color: AppTheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text('${l10n.round} $range',
                  style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.atomicOrange))),
          Text('${first.durationSeconds}s / ${l10n.roundsUnit}',
              style: const TextStyle(
                  color: AppTheme.onSurfaceVariant, fontSize: 12)),
        ]),
        const SizedBox(height: 7),
        for (final item in first.movements)
          Text('${item.reps} × ${l10n.movementDisplayName(item.name)}',
              style:
                  const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 7),
        Text(
            first.completed
                ? '${block.rounds.length} ${l10n.roundsUnit} · ${block.totalReps} ${l10n.totalRepsShort} · ${_formatDuration(block.elapsedMilliseconds)}'
                : '${l10n.partialRound} · ${(block.elapsedMilliseconds / 1000).toStringAsFixed(1)}s / ${first.durationSeconds}s',
            style: const TextStyle(
                fontSize: 12, color: AppTheme.onSurfaceVariant)),
      ]),
    );
  }
}

class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key, required this.repository});
  final WorkoutHistoryRepository repository;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(AppLocalizations.of(context).recentLogs)),
        body: SafeArea(
          top: false,
          child: HistoryTab(repository: repository),
        ),
      );
}
