import 'package:shared_preferences/shared_preferences.dart';

import '../../stats/domain/models/goal.dart';
import '../domain/models/workout_configuration.dart';
import '../domain/models/workout_log.dart';

class WorkoutHistoryRepository {
  static const _historyKey = 'workout_history';
  static const _configKey = 'workout_configuration';
  static const _movementLibraryKey = 'movement_library';
  static const _preferredLocaleKey = 'preferred_locale';
  static const _goalsKey = 'workout_goals';

  static const List<String> defaultMovements = [
    // --- Cardio & High Intensity ---
    'Burpees',
    'Box Jumps',

    // --- Kraft (Oberkörper) ---
    'Push-ups',
    'Pull-ups',
    'Dips',
  ];

  Future<List<WorkoutLog>> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = prefs.getStringList(_historyKey) ?? [];
    return jsonList.map(WorkoutLog.fromJson).toList()
      ..sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  Future<void> saveWorkout(WorkoutLog log) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = prefs.getStringList(_historyKey) ?? [];

    existing.insert(0, log.toJson());
    if (existing.length > 100) {
      existing.removeRange(100, existing.length);
    }

    await prefs.setStringList(_historyKey, existing);
  }

  Future<void> saveConfiguration(WorkoutConfiguration configuration) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_configKey, configuration.toJson());
  }

  Future<WorkoutConfiguration?> loadConfiguration() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_configKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return WorkoutConfiguration.fromJson(raw);
  }

  Future<List<String>> loadMovementLibrary() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList(_movementLibraryKey) ?? [];

    final merged = <String>{...defaultMovements};
    for (final movement in stored) {
      final value = movement.trim();
      if (value.isNotEmpty) {
        merged.add(value);
      }
    }
    return merged.toList();
  }

  Future<void> saveMovementLibrary(List<String> movementNames) async {
    final prefs = await SharedPreferences.getInstance();
    final unique = <String>{...defaultMovements};
    for (final movement in movementNames) {
      final value = movement.trim();
      if (value.isNotEmpty) {
        unique.add(value);
      }
    }
    await prefs.setStringList(_movementLibraryKey, unique.toList());
  }

  Future<void> registerCustomMovement(String movementName) async {
    final value = movementName.trim();
    if (value.isEmpty) {
      return;
    }
    final library = await loadMovementLibrary();
    if (library.contains(value)) {
      return;
    }
    library.add(value);
    await saveMovementLibrary(library);
  }

  Future<List<Goal>> loadGoals() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonList = prefs.getStringList(_goalsKey) ?? [];
    final goals = <Goal>[];
    for (final raw in jsonList) {
      try {
        goals.add(Goal.fromJson(raw));
      } catch (_) {
        // Skip corrupt entries instead of crashing the stats screen.
      }
    }
    goals.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return goals;
  }

  Future<void> saveGoals(List<Goal> goals) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _goalsKey,
      goals.map((goal) => goal.toJson()).toList(),
    );
  }

  Future<String?> loadPreferredLocaleTag() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_preferredLocaleKey);
  }

  Future<void> savePreferredLocaleTag(String localeTag) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_preferredLocaleKey, localeTag);
  }
}
