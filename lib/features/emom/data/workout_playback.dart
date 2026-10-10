import 'package:flutter/services.dart';

/// Native playback owns the cue timeline, including while the screen is locked.
class WorkoutPlayback {
  static const channel = MethodChannel('com.harlan.emom/workout');

  Future<void> start({
    required int rounds,
    required int roundSeconds,
    required int elapsedMilliseconds,
    int currentRound = 1,
    int? currentRoundSeconds,
    int roundElapsedMilliseconds = 0,
    required bool soundsEnabled,
    required bool keepScreenOn,
  }) =>
      channel.invokeMethod<void>('start', {
        'rounds': rounds,
        'roundSeconds': roundSeconds,
        'elapsedMilliseconds': elapsedMilliseconds,
        'currentRound': currentRound,
        'currentRoundSeconds': currentRoundSeconds ?? roundSeconds,
        'roundElapsedMilliseconds': roundElapsedMilliseconds,
        'soundsEnabled': soundsEnabled,
        'keepScreenOn': keepScreenOn,
      });

  Future<void> updateTimeline({
    required int rounds,
    required int roundSeconds,
    required int currentRound,
    required int currentRoundSeconds,
    required int elapsedMilliseconds,
    required int roundElapsedMilliseconds,
  }) =>
      channel.invokeMethod<void>('timeline', {
        'rounds': rounds,
        'roundSeconds': roundSeconds,
        'currentRound': currentRound,
        'currentRoundSeconds': currentRoundSeconds,
        'elapsedMilliseconds': elapsedMilliseconds,
        'roundElapsedMilliseconds': roundElapsedMilliseconds,
      });

  Future<void> setOptions({
    required bool soundsEnabled,
    required bool keepScreenOn,
  }) =>
      channel.invokeMethod<void>('options', {
        'soundsEnabled': soundsEnabled,
        'keepScreenOn': keepScreenOn,
      });

  Future<void> stop({bool completed = false}) =>
      channel.invokeMethod<void>(completed ? 'complete' : 'stop');
}
