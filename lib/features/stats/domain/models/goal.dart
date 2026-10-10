import 'dart:convert';

/// What a goal measures.
enum GoalMetric { reps, workouts }

/// The time window a goal resets in.
enum GoalPeriod { daily, weekly, monthly }

class Goal {
  Goal({
    required this.id,
    required this.metric,
    required this.movementName,
    required this.period,
    required this.target,
    required this.createdAt,
  });

  /// Stable identifier used as a list/animation key.
  final String id;
  final GoalMetric metric;

  /// For [GoalMetric.reps]: the canonical movement name to count, or `null`
  /// to count every movement together. Ignored for [GoalMetric.workouts].
  final String? movementName;
  final GoalPeriod period;
  final int target;
  final DateTime createdAt;

  bool get isDaily => period == GoalPeriod.daily;
  bool get countsAllMovements =>
      metric == GoalMetric.workouts || movementName == null;

  Goal copyWith({
    GoalMetric? metric,
    String? movementName,
    bool clearMovement = false,
    GoalPeriod? period,
    int? target,
  }) {
    return Goal(
      id: id,
      metric: metric ?? this.metric,
      movementName: clearMovement ? null : (movementName ?? this.movementName),
      period: period ?? this.period,
      target: target ?? this.target,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'metric': metric.name,
      'movementName': movementName,
      'period': period.name,
      'target': target,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Goal.fromMap(Map<String, dynamic> map) {
    return Goal(
      id: (map['id'] as String?) ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      metric: GoalMetric.values.firstWhere(
        (m) => m.name == map['metric'],
        orElse: () => GoalMetric.reps,
      ),
      movementName: (map['movementName'] as String?)?.trim().isNotEmpty == true
          ? map['movementName'] as String
          : null,
      period: GoalPeriod.values.firstWhere(
        (p) => p.name == map['period'],
        orElse: () => GoalPeriod.weekly,
      ),
      target: (((map['target'] as num?)?.toInt() ?? 100).clamp(1, 1000000))
          .toInt(),
      createdAt: DateTime.tryParse(map['createdAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }

  String toJson() => jsonEncode(toMap());

  factory Goal.fromJson(String source) =>
      Goal.fromMap(jsonDecode(source) as Map<String, dynamic>);
}
