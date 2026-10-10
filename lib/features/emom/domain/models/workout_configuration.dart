import 'dart:convert';

import 'emom_movement.dart';

class WorkoutConfiguration {
  WorkoutConfiguration({
    required this.totalRounds,
    required this.roundDurationSeconds,
    required this.alternating,
    required this.movements,
    this.soundsEnabled = true,
    this.keepScreenOn = true,
  });

  final int totalRounds;
  final int roundDurationSeconds;
  final bool alternating;
  final List<EmomMovement> movements;
  final bool soundsEnabled;
  final bool keepScreenOn;

  Map<String, dynamic> toMap() {
    return {
      'totalRounds': totalRounds,
      'roundDurationSeconds': roundDurationSeconds,
      'alternating': alternating,
      'soundsEnabled': soundsEnabled,
      'keepScreenOn': keepScreenOn,
      'movements': movements.map((m) => m.toMap()).toList(),
    };
  }

  factory WorkoutConfiguration.fromMap(Map<String, dynamic> map) {
    return WorkoutConfiguration(
      totalRounds: (map['totalRounds'] as num?)?.toInt() ?? 20,
      roundDurationSeconds:
          (map['roundDurationSeconds'] as num?)?.toInt() ?? 60,
      alternating: map['alternating'] as bool? ?? true,
      soundsEnabled: map['soundsEnabled'] as bool? ?? true,
      keepScreenOn: map['keepScreenOn'] as bool? ?? true,
      movements: ((map['movements'] as List?)
              ?.cast<Map<String, dynamic>>()
              .map(EmomMovement.fromMap)
              .toList()) ??
          [
            EmomMovement(name: 'Pull-ups', reps: 8),
            EmomMovement(name: 'Push-ups', reps: 12),
          ],
    );
  }

  String toJson() => jsonEncode(toMap());

  factory WorkoutConfiguration.fromJson(String source) =>
      WorkoutConfiguration.fromMap(jsonDecode(source) as Map<String, dynamic>);
}
