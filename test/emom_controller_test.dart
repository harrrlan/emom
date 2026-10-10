import 'package:emom/features/emom/data/workout_history_repository.dart';
import 'package:emom/features/emom/data/workout_playback.dart';
import 'package:emom/features/emom/domain/models/workout_configuration.dart';
import 'package:emom/features/emom/domain/models/emom_movement.dart';
import 'package:emom/features/stats/domain/stats_calculator.dart';
import 'package:emom/features/emom/presentation/controllers/emom_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakePlayback extends WorkoutPlayback {
  final starts = <int>[];
  final stops = <bool>[];
  final options = <(bool, bool)>[];
  final timelines = <({
    int total,
    int current,
    int nextSeconds,
    int activeSeconds,
    int offset
  })>[];
  bool fail = false;

  @override
  Future<void> start(
      {required int rounds,
      required int roundSeconds,
      required int elapsedMilliseconds,
      int currentRound = 1,
      int? currentRoundSeconds,
      int roundElapsedMilliseconds = 0,
      required bool soundsEnabled,
      required bool keepScreenOn}) async {
    if (fail) throw StateError('Audio unavailable');
    starts.add(elapsedMilliseconds);
    options.add((soundsEnabled, keepScreenOn));
  }

  @override
  Future<void> updateTimeline(
      {required int rounds,
      required int roundSeconds,
      required int currentRound,
      required int currentRoundSeconds,
      required int elapsedMilliseconds,
      required int roundElapsedMilliseconds}) async {
    timelines.add((
      total: rounds,
      current: currentRound,
      nextSeconds: roundSeconds,
      activeSeconds: currentRoundSeconds,
      offset: roundElapsedMilliseconds
    ));
  }

  @override
  Future<void> stop({bool completed = false}) async => stops.add(completed);

  @override
  Future<void> setOptions(
          {required bool soundsEnabled, required bool keepScreenOn}) async =>
      options.add((soundsEnabled, keepScreenOn));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late WorkoutHistoryRepository repository;
  late FakePlayback playback;
  late EmomController controller;
  late Duration clock;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    clock = Duration.zero;
    repository = WorkoutHistoryRepository();
    playback = FakePlayback();
    controller = EmomController(
        repository: repository,
        playback: playback,
        clock: () => clock,
        wallClock: () => DateTime(2026, 10, 5, 12).add(clock));
    await controller.initialize();
    controller.setTotalRounds(2);
    controller.setRoundDuration(10);
  });

  tearDown(() => controller.dispose());

  test(
      '10 second preparation precedes first full round and catches up after lock',
      () async {
    await controller.start();
    expect(controller.countdownSeconds, 10);
    expect(controller.currentRound, 1);
    clock = const Duration(seconds: 7);
    controller.synchronize();
    expect(controller.countdownSeconds, 3);
    expect(controller.remainingSeconds, 10);
    clock = const Duration(seconds: 10);
    controller.synchronize();
    expect(controller.isCountingDown, false);
    expect(controller.remainingSeconds, 10);
    // No timer ticks while the UI is suspended: synchronize against elapsed time.
    clock = const Duration(seconds: 23);
    controller.synchronize();
    expect(controller.currentRound, 2);
    expect(controller.remainingSeconds, 7);
  });

  test(
      'pause preserves fractional preparation time; resume adds no new countdown',
      () async {
    await controller.start();
    clock = const Duration(milliseconds: 7250);
    controller.pause();
    expect(controller.countdownSeconds, 3);
    clock = const Duration(seconds: 100);
    await controller.start();
    expect(playback.starts, [0, 7250]);
    clock += const Duration(milliseconds: 2750);
    controller.synchronize();
    expect(controller.isCountingDown, false);
    expect(controller.remainingSeconds, 10);
    clock += const Duration(milliseconds: 1500);
    controller.pause();
    clock += const Duration(seconds: 40);
    await controller.start();
    expect(controller.isCountingDown, false);
    expect(playback.starts.last, 11500);
  });

  test('aborting preparation saves no workout and next start prepares again',
      () async {
    await controller.start();
    clock = const Duration(seconds: 9);
    await controller.endSession();
    expect(await repository.loadHistory(), isEmpty);
    expect(controller.hasStartedSession, false);
    expect(controller.consumeCelebration(), false);
    expect(playback.stops.last, false);
    await controller.start();
    expect(controller.countdownSeconds, 10);
    expect(playback.starts.last, 0);
  });

  test('natural finish saves all rounds once and releases screen/audio',
      () async {
    await controller.start();
    clock = const Duration(seconds: 30);
    controller.synchronize();
    controller.synchronize();
    await Future<void>.delayed(Duration.zero);
    final history = await repository.loadHistory();
    expect(history, hasLength(1));
    expect(history.single.completedRounds, 2);
    expect(controller.isRunning, false);
    expect(controller.hasStartedSession, false);
    expect(playback.stops.where((completed) => completed), hasLength(1));
    expect(controller.consumeCelebration(), true);
    expect(controller.consumeCelebration(), false);
  });

  test('manual stop logs actual partial time without claiming its target reps',
      () async {
    await controller.start();
    clock = const Duration(seconds: 25);
    await controller.endSession();
    final log = (await repository.loadHistory()).single;
    expect(log.completedRounds, 1);
    expect(log.roundDetails, hasLength(2));
    expect(log.roundDetails!.last.completed, false);
    expect(log.roundDetails!.last.elapsedMilliseconds, 5000);
    expect(StatsCalculator.activeSecondsInLog(log), 15);
    expect(StatsCalculator.totalRepsInLog(log), 8);
    expect(playback.stops.last, false);
    expect(controller.consumeCelebration(), false);
  });

  test('options can change during workout and are persisted', () async {
    await controller.start();
    controller.setSoundsEnabled(false);
    controller.setKeepScreenOn(false);
    await Future<void>.delayed(Duration.zero);
    expect(playback.options.last, (false, false));
    final saved = await repository.loadConfiguration();
    expect(saved!.soundsEnabled, false);
    expect(saved.keepScreenOn, false);
    controller.setSoundsEnabled(true);
    controller.setKeepScreenOn(true);
    expect(playback.options.last, (true, true));
  });

  test('existing configuration defaults to enabled sounds and awake screen',
      () {
    final config = WorkoutConfiguration.fromMap({});
    expect(config.soundsEnabled, true);
    expect(config.keepScreenOn, true);
  });

  test('live round count updates native timeline; interval changes next round',
      () async {
    await controller.start();
    controller.setTotalRounds(30);
    controller.setRoundDuration(60);
    expect(controller.totalRounds, 30);
    // A preparation-time change already applies to round one.
    clock = const Duration(seconds: 10);
    controller.synchronize();
    expect(controller.currentRoundDurationSeconds, 60);
    clock += const Duration(seconds: 5);
    controller.setRoundDuration(20);
    expect(controller.currentRoundDurationSeconds, 60);
    expect(controller.remainingSeconds, 55);
    expect(playback.timelines.last.activeSeconds, 60);
    expect(playback.timelines.last.nextSeconds, 20);
    controller.pause();
    controller.setRoundDuration(30);
    expect(controller.currentRoundDurationSeconds, 60);
    expect(controller.roundDurationSeconds, 30);
    await controller.start();
    clock += const Duration(seconds: 55);
    controller.synchronize();
    expect(controller.currentRound, 2);
    expect(controller.currentRoundDurationSeconds, 30);
  });

  test(
      '10 rounds of 10 then 10 rounds of 8 remain distinct in history and stats',
      () async {
    controller.movements = [EmomMovement(name: 'Pull-ups', reps: 10)];
    controller.setTotalRounds(10);
    await controller.start();
    clock = const Duration(seconds: 109);
    controller.setTotalRounds(20);
    expect(playback.timelines.last.total, 20);
    expect(controller.currentRound, 10);
    clock = const Duration(seconds: 110);
    controller.updateMovementReps(0, 8);
    expect(controller.currentRound, 11);
    clock = const Duration(seconds: 210);
    controller.synchronize();
    await Future<void>.delayed(Duration.zero);
    final log = (await repository.loadHistory()).single;
    expect(log.roundDetails, hasLength(20));
    expect(
        log.roundDetails!.take(10).map((round) => round.movements.single.reps),
        everyElement(10));
    expect(
        log.roundDetails!.skip(10).map((round) => round.movements.single.reps),
        everyElement(8));
    expect(log.roundBlocks, hasLength(2));
    expect(log.roundBlocks.first.last.number, 10);
    expect(log.roundBlocks.last.first.number, 11);
    expect(StatsCalculator.totalRepsInLog(log), 180);
    expect(StatsCalculator.repsForMovementInLog(log, 'pull-ups'), 180);
    expect(StatsCalculator.repsByMovement([log]).single.value, 180);
    expect(StatsCalculator.activeSecondsInLog(log), 200);
    expect(log.isComplete, true);
  });

  test('editing during a round preserves earlier reps and each actual interval',
      () async {
    controller.movements = [EmomMovement(name: 'Pull-ups', reps: 10)];
    controller.setTotalRounds(3);
    await controller.start();
    clock = const Duration(seconds: 25);
    controller.updateMovementReps(0, 8);
    controller.setRoundDuration(20);
    expect(controller.remainingSeconds, 5);
    clock = const Duration(seconds: 50);
    controller.synchronize();
    await Future<void>.delayed(Duration.zero);
    final log = (await repository.loadHistory()).single;
    expect(
        log.roundDetails!.map((round) => round.durationSeconds), [10, 10, 20]);
    expect(log.roundDetails!.map((round) => round.movements.single.reps),
        [10, 8, 8]);
    expect(StatsCalculator.totalRepsInLog(log), 26);
    expect(StatsCalculator.activeSecondsInLog(log), 40);
  });

  test('lowering round target cannot delete completed or active rounds',
      () async {
    controller.setTotalRounds(10);
    await controller.start();
    clock = const Duration(seconds: 35);
    controller.setTotalRounds(1);
    expect(controller.currentRound, 3);
    expect(controller.totalRounds, 3);
    clock = const Duration(seconds: 40);
    controller.synchronize();
    await Future<void>.delayed(Duration.zero);
    final log = (await repository.loadHistory()).single;
    expect(log.completedRounds, 3);
    expect(log.roundDetails, hasLength(3));
  });

  test('late UI resume preserves the actual finish timestamp', () async {
    await controller.start();
    clock = const Duration(minutes: 10);
    controller.synchronize();
    await Future<void>.delayed(Duration.zero);
    expect((await repository.loadHistory()).single.timestamp,
        DateTime(2026, 10, 5, 12, 0, 30));
  });

  test('actual finish timestamp includes pauses and changed interval lengths',
      () async {
    await controller.start();
    clock = const Duration(seconds: 15);
    controller.pause();
    controller.setRoundDuration(20);
    clock = const Duration(seconds: 100);
    await controller.start();
    clock = const Duration(minutes: 10);
    controller.synchronize();
    await Future<void>.delayed(Duration.zero);
    // 5 s remaining in the paused interval + the new 20 s interval.
    expect((await repository.loadHistory()).single.timestamp,
        DateTime(2026, 10, 5, 12, 2, 5));
  });

  test('native failure is visible while the visual timer remains usable',
      () async {
    playback.fail = true;
    await controller.start();
    expect(controller.playbackFailed, true);
    clock = const Duration(seconds: 10);
    controller.synchronize();
    expect(controller.isCountingDown, false);
    expect(controller.isRunning, true);
  });
}
