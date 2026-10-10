import 'dart:convert';

import 'emom_movement.dart';
import 'workout_round.dart';

class WorkoutLog {
  WorkoutLog({
    required this.timestamp,
    required this.totalRounds,
    required this.roundDurationSeconds,
    required this.movementItems,
    required this.completedRounds,
    required this.alternating,
    List<WorkoutRound>? roundDetails,
  }) : roundDetails =
            roundDetails == null ? null : List.unmodifiable(roundDetails);

  final DateTime timestamp;
  final int totalRounds;
  final int roundDurationSeconds;
  final List<EmomMovement> movementItems;
  final int completedRounds;
  final bool alternating;
  final List<WorkoutRound>? roundDetails;
  bool get hasDetailedRounds => roundDetails != null;

  /// Old records remain untouched. Their round view uses the historical recipe.
  List<WorkoutRound> get effectiveRounds =>
      roundDetails ??
      List.generate(
        completedRounds,
        (index) => WorkoutRound(
          number: index + 1,
          durationSeconds: roundDurationSeconds,
          elapsedMilliseconds: roundDurationSeconds * 1000,
          completed: true,
          movements: alternating && movementItems.length > 1
              ? [movementItems[index % movementItems.length]]
              : movementItems,
        ),
      );

  int get activeDurationMilliseconds =>
      effectiveRounds.fold(0, (sum, round) => sum + round.elapsedMilliseconds);
  int get totalReps =>
      effectiveRounds.fold(0, (sum, round) => sum + round.totalReps);
  bool get isComplete => completedRounds >= totalRounds;

  List<WorkoutRoundBlock> get roundBlocks {
    final groups = <List<WorkoutRound>>[];
    for (final round in effectiveRounds) {
      if (groups.isNotEmpty &&
          groups.last.last.number + 1 == round.number &&
          groups.last.last.hasSamePrescription(round)) {
        groups.last.add(round);
      } else {
        groups.add([round]);
      }
    }
    return groups.map(WorkoutRoundBlock.new).toList();
  }

  List<String> get movements => movementItems.map((m) => m.name).toList();

  String get movementSummary {
    if (movementItems.isEmpty) {
      return '-';
    }
    return movementItems.map((m) => '${m.name} x${m.reps}').join(' • ');
  }

  String get protocolLabel => alternating ? 'Alternating' : 'Straight';

  int get totalDurationMinutes => (totalRounds * roundDurationSeconds) ~/ 60;

  String get title {
    final safeMovements = movementItems
        .map((m) => m.name)
        .where((m) => m.trim().isNotEmpty)
        .toList();
    final names = safeMovements.isEmpty ? 'Workout' : safeMovements.join('/');
    return 'EMOM $totalRounds: $names';
  }

  Map<String, dynamic> toMap() {
    return {
      'timestamp': timestamp.toIso8601String(),
      'totalRounds': totalRounds,
      'roundDurationSeconds': roundDurationSeconds,
      'movementItems': movementItems.map((m) => m.toMap()).toList(),
      'completedRounds': completedRounds,
      'alternating': alternating,
      if (roundDetails != null)
        'roundDetails': roundDetails!.map((round) => round.toMap()).toList(),
      if (roundDetails != null) 'schemaVersion': 2,
    };
  }

  factory WorkoutLog.fromMap(Map<String, dynamic> map) {
    final itemMaps = map['movementItems'] as List?;
    final oldMovementNames = (map['movements'] as List?)?.cast<String>() ?? [];

    final parsedItems = itemMaps == null
        ? oldMovementNames
            .map((name) => EmomMovement(name: name, reps: 10))
            .toList()
        : itemMaps
            .map((item) =>
                EmomMovement.fromMap((item as Map).cast<String, dynamic>()))
            .toList();

    return WorkoutLog(
      timestamp: DateTime.parse(map['timestamp'] as String),
      totalRounds: map['totalRounds'] as int,
      roundDurationSeconds: map['roundDurationSeconds'] as int,
      movementItems: parsedItems,
      completedRounds: map['completedRounds'] as int,
      alternating: map['alternating'] as bool? ?? true,
      roundDetails: (map['roundDetails'] as List?)
          ?.map((item) =>
              WorkoutRound.fromMap((item as Map).cast<String, dynamic>()))
          .toList(),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory WorkoutLog.fromJson(String source) =>
      WorkoutLog.fromMap(jsonDecode(source) as Map<String, dynamic>);
}
