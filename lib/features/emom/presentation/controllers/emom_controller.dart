import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/workout_history_repository.dart';
import '../../data/workout_playback.dart';
import '../../domain/models/emom_movement.dart';
import '../../domain/models/workout_configuration.dart';
import '../../domain/models/workout_log.dart';
import '../../domain/models/workout_round.dart';

class EmomController extends ChangeNotifier {
  EmomController({
    required WorkoutHistoryRepository repository,
    WorkoutPlayback? playback,
    Duration Function()? clock,
    DateTime Function()? wallClock,
  })  : _repository = repository,
        _playback = playback ?? WorkoutPlayback(),
        _clock = clock,
        _wallClock = wallClock ?? DateTime.now;

  final WorkoutHistoryRepository _repository;
  final WorkoutPlayback _playback;
  final Duration Function()? _clock;
  final DateTime Function() _wallClock;
  DateTime? _lastResumedAt;
  final Stopwatch _stopwatch = Stopwatch()..start();
  Duration get _now => _clock?.call() ?? _stopwatch.elapsed;
  Duration? _startedAt;
  int _elapsedMilliseconds = 0;
  bool _sessionStarted = false;
  bool _ending = false;
  bool _disposed = false;
  bool isStarting = false;
  bool soundsEnabled = true;
  bool keepScreenOn = true;
  bool playbackFailed = false;
  int countdownSeconds = 0;
  bool get isCountingDown => countdownSeconds > 0;
  final List<WorkoutRound> _recordedRounds = [];
  List<EmomMovement> _activeMovements = [];
  List<EmomMovement> _initialMovements = [];
  int _initialRoundDurationSeconds = 60;
  int _activeRoundDurationSeconds = 60;
  int _roundStartMilliseconds = 10000;
  bool _activeRoundStarted = false;
  bool _allRoundsDone = false;

  int get currentRoundDurationSeconds =>
      _activeRoundStarted ? _activeRoundDurationSeconds : roundDurationSeconds;

  List<EmomMovement> get currentMovements => _activeRoundStarted
      ? List.unmodifiable(_activeMovements)
      : _movementsForRound(currentRound);

  List<EmomMovement> _movementsForRound(int round) =>
      alternating && movements.length > 1
          ? [movements[(round - 1) % movements.length].copyWith()]
          : movements.map((item) => item.copyWith()).toList();

  bool isLoading = true;
  int historyRevision = 0;
  int totalRounds = 20;
  int roundDurationSeconds = 60;
  List<EmomMovement> movements = [
    EmomMovement(name: 'Pull-ups', reps: 8),
    EmomMovement(name: 'Push-ups', reps: 12),
  ];
  List<String> movementLibrary =
      List.from(WorkoutHistoryRepository.defaultMovements);
  bool alternating = true;

  int currentRound = 1;
  int remainingSeconds = 60;
  bool isRunning = false;

  /// Set when a session finishes every round, so the UI can fire a celebration.
  /// Read it via [consumeCelebration]; [lastCompletedLog] carries the details.
  bool _pendingCelebration = false;
  WorkoutLog? lastCompletedLog;

  Timer? _timer;

  bool consumeCelebration() {
    if (_pendingCelebration) {
      _pendingCelebration = false;
      return true;
    }
    return false;
  }

  Future<void> initialize() async {
    final savedConfig = await _repository.loadConfiguration();
    if (savedConfig != null) {
      totalRounds = savedConfig.totalRounds.clamp(1, 999);
      roundDurationSeconds = savedConfig.roundDurationSeconds.clamp(10, 3600);
      alternating = savedConfig.alternating;
      movements = savedConfig.movements;
      soundsEnabled = savedConfig.soundsEnabled;
      keepScreenOn = savedConfig.keepScreenOn;
    }

    if (movements.isEmpty) {
      movements = [EmomMovement(name: 'Movement', reps: 10)];
    }

    movementLibrary = await _repository.loadMovementLibrary();
    for (final item in movements) {
      if (!movementLibrary.contains(item.name)) {
        movementLibrary.add(item.name);
      }
    }

    remainingSeconds = roundDurationSeconds;
    isLoading = false;
    notifyListeners();
  }

  double get progress {
    if (isCountingDown) {
      return 1 - countdownSeconds / 10;
    }
    if (currentRoundDurationSeconds == 0) {
      return 0;
    }
    return 1 - (remainingSeconds / currentRoundDurationSeconds);
  }

  bool get hasStartedSession {
    return _sessionStarted || isStarting;
  }

  String get currentMovement {
    return currentMovements.isEmpty ? 'Movement' : currentMovements.first.name;
  }

  String get currentMovementWithReps {
    return currentMovements
        .map((item) => '${item.name} x${item.reps}')
        .join(' • ');
  }

  void setTotalRounds(int value) {
    synchronize();
    if (isStarting || _ending) return;
    // A live edit can remove future rounds, never erase an active/past round.
    totalRounds = value.clamp(_sessionStarted ? currentRound : 1, 999);
    _updatePlaybackTimeline();
    _persistConfiguration();
    notifyListeners();
  }

  void setRoundDuration(int seconds) {
    synchronize();
    if (isStarting || _ending) return;
    roundDurationSeconds = seconds.clamp(10, 3600);
    // Keep the active interval and its elapsed time intact; change the next one.
    if (!_activeRoundStarted) {
      remainingSeconds = roundDurationSeconds;
    }
    _updatePlaybackTimeline();
    _persistConfiguration();
    notifyListeners();
  }

  void updateMovementName(int index, String value) {
    if (hasStartedSession) return;
    if (index < 0 || index >= movements.length) {
      return;
    }

    final cleaned = value.trim();
    if (cleaned.isEmpty) {
      return;
    }

    movements[index] = movements[index].copyWith(name: cleaned);
    _persistConfiguration();
    notifyListeners();
  }

  Future<void> commitMovementNameToLibrary(int index) async {
    if (index < 0 || index >= movements.length) {
      return;
    }
    await _repository.registerCustomMovement(movements[index].name);
    movementLibrary = await _repository.loadMovementLibrary();
    notifyListeners();
  }

  void updateMovementReps(int index, int reps) {
    synchronize();
    if (isStarting || _ending) return;
    if (index < 0 || index >= movements.length) {
      return;
    }
    movements[index] = movements[index].copyWith(reps: reps.clamp(1, 999));
    if (_activeRoundStarted) {
      _activeMovements = _movementsForRound(currentRound);
      if (currentRound == 1) {
        _initialMovements = movements.map((item) => item.copyWith()).toList();
      }
    }
    _persistConfiguration();
    notifyListeners();
  }

  Future<void> addMovement(String name, {int reps = 10}) async {
    if (hasStartedSession) return;
    final cleaned = name.trim();
    if (cleaned.isEmpty) {
      return;
    }

    movements.add(EmomMovement(name: cleaned, reps: reps.clamp(1, 999)));
    await _repository.registerCustomMovement(cleaned);
    movementLibrary = await _repository.loadMovementLibrary();
    _persistConfiguration();
    notifyListeners();
  }

  void removeMovement(int index) {
    if (hasStartedSession) return;
    if (movements.length <= 1 || index < 0 || index >= movements.length) {
      return;
    }
    movements.removeAt(index);
    _persistConfiguration();
    notifyListeners();
  }

  void reorderMovements(int oldIndex, int newIndex) {
    if (hasStartedSession) return;
    if (oldIndex < 0 || oldIndex >= movements.length) {
      return;
    }

    var targetIndex = newIndex;
    if (targetIndex > oldIndex) {
      targetIndex -= 1;
    }
    if (targetIndex < 0 || targetIndex >= movements.length) {
      return;
    }

    final item = movements.removeAt(oldIndex);
    movements.insert(targetIndex, item);
    _persistConfiguration();
    notifyListeners();
  }

  void toggleProtocol() {
    if (hasStartedSession) return;
    alternating = !alternating;
    _persistConfiguration();
    notifyListeners();
  }

  Future<void> start() async {
    if (isRunning || isStarting || _ending) {
      return;
    }
    isStarting = true;
    playbackFailed = false;
    notifyListeners();
    try {
      await _playback.start(
        rounds: totalRounds,
        roundSeconds: roundDurationSeconds,
        elapsedMilliseconds: _elapsedMilliseconds,
        currentRound: currentRound,
        currentRoundSeconds: currentRoundDurationSeconds,
        roundElapsedMilliseconds: _activeRoundStarted
            ? (_elapsedMilliseconds - _roundStartMilliseconds)
                .clamp(0, currentRoundDurationSeconds * 1000)
            : 0,
        soundsEnabled: soundsEnabled,
        keepScreenOn: keepScreenOn,
      );
    } catch (_) {
      // Keep the visual timer usable, but surface missing audio to the user.
      playbackFailed = true;
    }
    if (_disposed) {
      await _stopPlayback();
      return;
    }
    isStarting = false;
    _sessionStarted = true;
    countdownSeconds = _elapsedMilliseconds < 10000
        ? ((10000 - _elapsedMilliseconds) / 1000).ceil()
        : 0;
    _startedAt = _now;
    _lastResumedAt = _wallClock();
    isRunning = true;
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
    notifyListeners();
  }

  void pause() {
    if (isStarting || _ending) return;
    synchronize();
    if (!isRunning) return;
    _elapsedMilliseconds = _elapsedNow;
    _startedAt = null;
    isRunning = false;
    _timer?.cancel();
    _timer = null;
    unawaited(_stopPlayback());
    notifyListeners();
  }

  Future<void> endSession({bool completed = false}) async {
    if (_ending || isStarting || !_sessionStarted) return;
    _ending = true;
    final elapsed = _elapsedNow;
    completed = completed || _captureElapsed(elapsed);
    isRunning = false;
    _startedAt = null;
    _timer?.cancel();
    _timer = null;
    unawaited(_stopPlayback(completed: completed));

    final rounds = List<WorkoutRound>.from(_recordedRounds);
    if (!completed &&
        _activeRoundStarted &&
        elapsed > _roundStartMilliseconds) {
      rounds.add(_snapshotRound(
          elapsedMilliseconds: (elapsed - _roundStartMilliseconds)
              .clamp(0, _activeRoundDurationSeconds * 1000),
          completed: false));
    }
    // A cancelled preparation has no round records and is never logged.
    if (rounds.isNotEmpty) {
      final log = WorkoutLog(
        // A suspended UI may save after unlocking. Keep the real finish time.
        timestamp: completed && _lastResumedAt != null
            ? _lastResumedAt!.add(Duration(
                milliseconds: _roundStartMilliseconds - _elapsedMilliseconds))
            : _wallClock(),
        totalRounds: totalRounds,
        roundDurationSeconds: _initialRoundDurationSeconds,
        movementItems: _initialMovements.map((e) => e.copyWith()).toList(),
        completedRounds: rounds.where((round) => round.completed).length,
        alternating: alternating,
        roundDetails: rounds,
      );
      try {
        await _repository.saveWorkout(log);
        historyRevision += 1;
      } finally {
        _resetSession();
      }

      if (completed) {
        lastCompletedLog = log;
        _pendingCelebration = true;
      }
    }

    _resetSession();
    if (!_disposed) notifyListeners();
  }

  void _resetSession() {
    _ending = false;
    _sessionStarted = false;
    _elapsedMilliseconds = 0;
    countdownSeconds = 0;
    currentRound = 1;
    remainingSeconds = roundDurationSeconds;
    _recordedRounds.clear();
    _activeMovements = [];
    _initialMovements = [];
    _roundStartMilliseconds = 10000;
    _activeRoundStarted = false;
    _allRoundsDone = false;
    _lastResumedAt = null;
  }

  Future<void> _stopPlayback({bool completed = false}) async {
    try {
      await _playback.stop(completed: completed);
    } catch (_) {
      // Also safe when disposing a controller without a native platform.
    }
  }

  void setSoundsEnabled(bool value) {
    soundsEnabled = value;
    _updatePlaybackOptions();
    unawaited(_persistConfiguration());
    notifyListeners();
  }

  void setKeepScreenOn(bool value) {
    keepScreenOn = value;
    _updatePlaybackOptions();
    unawaited(_persistConfiguration());
    notifyListeners();
  }

  void _updatePlaybackOptions() {
    if (!isRunning) return;
    unawaited(_playback
        .setOptions(
      soundsEnabled: soundsEnabled,
      keepScreenOn: keepScreenOn,
    )
        .catchError((Object error) {
      playbackFailed = true;
      if (!_disposed) notifyListeners();
    }));
  }

  void _updatePlaybackTimeline() {
    if (!isRunning || _ending) return;
    final elapsed = _elapsedNow;
    unawaited(_playback
        .updateTimeline(
      rounds: totalRounds,
      roundSeconds: roundDurationSeconds,
      currentRound: currentRound,
      currentRoundSeconds: currentRoundDurationSeconds,
      elapsedMilliseconds: elapsed,
      roundElapsedMilliseconds: _activeRoundStarted
          ? (elapsed - _roundStartMilliseconds)
              .clamp(0, currentRoundDurationSeconds * 1000)
          : 0,
    )
        .catchError((Object error) {
      playbackFailed = true;
      if (!_disposed) notifyListeners();
    }));
  }

  Future<void> _persistConfiguration() async {
    final config = WorkoutConfiguration(
      totalRounds: totalRounds,
      roundDurationSeconds: roundDurationSeconds,
      alternating: alternating,
      movements: movements.map((e) => e.copyWith()).toList(),
      soundsEnabled: soundsEnabled,
      keepScreenOn: keepScreenOn,
    );
    await _repository.saveConfiguration(config);
  }

  Future<void> loadConfigurationFromLog(WorkoutLog log) async {
    if (hasStartedSession) return;
    pause();
    _resetSession();

    totalRounds = log.totalRounds.clamp(1, 999);
    roundDurationSeconds = log.roundDurationSeconds.clamp(10, 3600);
    alternating = log.alternating;
    movements = log.movementItems.isEmpty
        ? [EmomMovement(name: 'Movement', reps: 10)]
        : log.movementItems.map((item) => item.copyWith()).toList();

    currentRound = 1;
    remainingSeconds = roundDurationSeconds;

    for (final movement in movements) {
      await _repository.registerCustomMovement(movement.name);
    }
    movementLibrary = await _repository.loadMovementLibrary();

    await _persistConfiguration();
    notifyListeners();
  }

  int get _elapsedNow =>
      _elapsedMilliseconds +
      (_startedAt == null ? 0 : (_now - _startedAt!).inMilliseconds);

  void _tick() => synchronize();

  /// Recover the full elapsed time after a suspended UI; never count timer ticks.
  void synchronize() {
    if (!isRunning || _ending || _disposed) return;
    final elapsed = _elapsedNow;
    final previous = (countdownSeconds, currentRound, remainingSeconds);
    if (_captureElapsed(elapsed)) {
      unawaited(endSession(completed: true));
      return;
    }
    if (previous != (countdownSeconds, currentRound, remainingSeconds)) {
      notifyListeners();
    }
  }

  void _beginRound() {
    _activeRoundStarted = true;
    _activeRoundDurationSeconds = roundDurationSeconds;
    _activeMovements = _movementsForRound(currentRound);
    if (currentRound == 1) {
      _initialRoundDurationSeconds = roundDurationSeconds;
      _initialMovements = movements.map((item) => item.copyWith()).toList();
    }
  }

  WorkoutRound _snapshotRound(
          {required int elapsedMilliseconds, required bool completed}) =>
      WorkoutRound(
          number: currentRound,
          durationSeconds: _activeRoundDurationSeconds,
          elapsedMilliseconds: elapsedMilliseconds,
          completed: completed,
          movements: _activeMovements);

  bool _captureElapsed(int elapsed) {
    if (_allRoundsDone) return true;
    if (elapsed < 10000) {
      countdownSeconds = ((10000 - elapsed) / 1000).ceil();
      return false;
    }
    countdownSeconds = 0;
    if (!_activeRoundStarted) _beginRound();
    while (elapsed >=
        _roundStartMilliseconds + _activeRoundDurationSeconds * 1000) {
      _recordedRounds.add(_snapshotRound(
          elapsedMilliseconds: _activeRoundDurationSeconds * 1000,
          completed: true));
      _roundStartMilliseconds += _activeRoundDurationSeconds * 1000;
      if (currentRound >= totalRounds) {
        _allRoundsDone = true;
        return true;
      }
      currentRound += 1;
      _beginRound();
    }
    remainingSeconds = ((_roundStartMilliseconds +
                _activeRoundDurationSeconds * 1000 -
                elapsed) /
            1000)
        .ceil();
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _stopwatch.stop();
    unawaited(_stopPlayback());
    super.dispose();
  }
}
