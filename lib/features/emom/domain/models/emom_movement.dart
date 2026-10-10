class EmomMovement {
  EmomMovement({required this.name, required this.reps});

  final String name;
  final int reps;

  EmomMovement copyWith({String? name, int? reps}) {
    return EmomMovement(
      name: name ?? this.name,
      reps: reps ?? this.reps,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'reps': reps,
    };
  }

  factory EmomMovement.fromMap(Map<String, dynamic> map) {
    return EmomMovement(
      name: (map['name'] as String?)?.trim().isNotEmpty == true
          ? map['name'] as String
          : 'Movement',
      reps: (map['reps'] as num?)?.toInt() ?? 10,
    );
  }
}
