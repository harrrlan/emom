import 'package:emom/features/emom/data/workout_history_repository.dart';
import 'package:emom/features/emom/domain/models/emom_movement.dart';
import 'package:emom/features/emom/domain/models/workout_log.dart';
import 'package:emom/features/emom/domain/models/workout_round.dart';
import 'package:emom/features/stats/domain/stats_calculator.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> legacyBase() => {
      'timestamp': '2026-04-01T10:00:00.000',
      'totalRounds': 10,
      'roundDurationSeconds': 60,
      'completedRounds': 3,
    };

WorkoutLog mixedLog() => WorkoutLog(
      timestamp: DateTime(2026, 10, 5, 12),
      totalRounds: 20,
      roundDurationSeconds: 60,
      movementItems: [EmomMovement(name: 'Pull-ups', reps: 10)],
      completedRounds: 20,
      alternating: true,
      roundDetails: List.generate(
          20,
          (index) => WorkoutRound(
                  number: index + 1,
                  durationSeconds: index < 10 ? 60 : 45,
                  elapsedMilliseconds: (index < 10 ? 60 : 45) * 1000,
                  completed: true,
                  movements: [
                    EmomMovement(name: 'Pull-ups', reps: index < 10 ? 10 : 8)
                  ])),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('oldest movement-name format still loads with historical default reps',
      () {
    final log = WorkoutLog.fromMap({
      ...legacyBase(),
      'movements': ['Pull-ups', 'Push-ups']
    });
    expect(log.hasDetailedRounds, false);
    expect(log.effectiveRounds, hasLength(3));
    expect(StatsCalculator.totalRepsInLog(log), 30);
    expect(StatsCalculator.repsForMovementInLog(log, 'Pull-ups'), 20);
    expect(StatsCalculator.activeSecondsInLog(log), 180);
  });

  test(
      'old movementItems format keeps alternating and straight totals unchanged',
      () {
    final map = {
      ...legacyBase(),
      'movementItems': [
        {'name': 'Pull-ups', 'reps': 8},
        {'name': 'Push-ups', 'reps': 12}
      ]
    };
    final alternating = WorkoutLog.fromMap(map);
    final straight = WorkoutLog.fromMap({...map, 'alternating': false});
    expect(StatsCalculator.totalRepsInLog(alternating), 28);
    expect(StatsCalculator.totalRepsInLog(straight), 60);
    expect(
        StatsCalculator.repsByMovement([alternating, straight])
            .firstWhere((item) => item.key == 'Pull-ups')
            .value,
        40);
    expect(WorkoutLog.fromJson(alternating.toJson()).completedRounds, 3);
    expect(alternating.toMap().containsKey('roundDetails'), false);
  });

  test(
      'mixed round serialization preserves exact reps, times, grouping and stats',
      () {
    final restored = WorkoutLog.fromJson(mixedLog().toJson());
    expect(restored.hasDetailedRounds, true);
    expect(restored.roundBlocks, hasLength(2));
    expect(restored.roundBlocks.first.rounds, hasLength(10));
    expect(restored.roundBlocks.last.rounds, hasLength(10));
    expect(restored.roundBlocks.last.first.number, 11);
    expect(restored.roundBlocks.last.last.number, 20);
    expect(restored.roundBlocks.last.first.durationSeconds, 45);
    expect(StatsCalculator.totalRepsInLog(restored), 180);
    expect(StatsCalculator.activeSecondsInLog(restored), 1050);
    expect(() => restored.roundDetails!.clear(), throwsUnsupportedError);
    expect(() => restored.roundDetails!.first.movements.clear(),
        throwsUnsupportedError);
  });

  test('saving a new detailed log retains the original legacy JSON verbatim',
      () async {
    const oldJson =
        '{"timestamp":"2026-04-01T10:00:00.000","totalRounds":10,"roundDurationSeconds":60,"completedRounds":3,"movements":["Pull-ups"]}';
    SharedPreferences.setMockInitialValues({
      'workout_history': <String>[oldJson]
    });
    final repository = WorkoutHistoryRepository();
    await repository.saveWorkout(mixedLog());
    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getStringList('workout_history')!.last, oldJson);
    final logs = await repository.loadHistory();
    expect(logs, hasLength(2));
    expect(logs.last.hasDetailedRounds, false);
    expect(StatsCalculator.totalReps(logs), 210);
  });
}
