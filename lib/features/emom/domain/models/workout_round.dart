import 'emom_movement.dart';

/// Immutable record of one interval, independent of later configuration edits.
class WorkoutRound {
  WorkoutRound({
    required this.number,
    required this.durationSeconds,
    required this.elapsedMilliseconds,
    required this.completed,
    required List<EmomMovement> movements,
  }) : movements = List.unmodifiable(movements.map((item) => item.copyWith()));

  final int number;
  final int durationSeconds;
  final int elapsedMilliseconds;
  final bool completed;
  final List<EmomMovement> movements;

  int get totalReps =>
      completed ? movements.fold(0, (sum, item) => sum + item.reps) : 0;

  bool hasSamePrescription(WorkoutRound other) {
    if (!completed ||
        !other.completed ||
        durationSeconds != other.durationSeconds ||
        movements.length != other.movements.length) {
      return false;
    }
    for (var i = 0; i < movements.length; i++) {
      if (movements[i].name != other.movements[i].name ||
          movements[i].reps != other.movements[i].reps) {
        return false;
      }
    }
    return true;
  }

  Map<String, dynamic> toMap() => {
        'number': number,
        'durationSeconds': durationSeconds,
        'elapsedMilliseconds': elapsedMilliseconds,
        'completed': completed,
        'movements': movements.map((item) => item.toMap()).toList(),
      };

  factory WorkoutRound.fromMap(Map<String, dynamic> map) => WorkoutRound(
        number: (map['number'] as num).toInt(),
        durationSeconds: (map['durationSeconds'] as num).toInt(),
        elapsedMilliseconds: (map['elapsedMilliseconds'] as num).toInt(),
        completed: map['completed'] as bool? ?? true,
        movements: (map['movements'] as List)
            .map((item) =>
                EmomMovement.fromMap((item as Map).cast<String, dynamic>()))
            .toList(),
      );
}

class WorkoutRoundBlock {
  WorkoutRoundBlock(List<WorkoutRound> rounds)
      : rounds = List.unmodifiable(rounds);

  final List<WorkoutRound> rounds;
  WorkoutRound get first => rounds.first;
  WorkoutRound get last => rounds.last;
  int get elapsedMilliseconds =>
      rounds.fold(0, (sum, round) => sum + round.elapsedMilliseconds);
  int get totalReps => rounds.fold(0, (sum, round) => sum + round.totalReps);
}
