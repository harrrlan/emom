// Reproducible captures of the real app widgets with isolated demo preferences.
// Run: flutter test --no-pub tools/store_capture_test.dart --reporter expanded
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:emom/app/app.dart';
import 'package:emom/app/localization/app_localizations.dart';
import 'package:emom/features/emom/domain/models/emom_movement.dart';
import 'package:emom/features/emom/domain/models/workout_configuration.dart';
import 'package:emom/features/emom/domain/models/workout_log.dart';
import 'package:emom/features/emom/domain/models/workout_round.dart';
import 'package:emom/features/stats/domain/models/goal.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fontRoot = Platform.environment['EMOM_FONT_ROOT'] ??
      'C:/dev/flutter/bin/cache/artifacts/material_fonts';
  setUpAll(() async {
    // Roboto is also used as a documented preview fallback for iOS system fonts.
    for (final family in ['Roboto', 'CupertinoSystemText', 'CupertinoSystemDisplay', 'Ahem']) {
      final loader = FontLoader(family);
      for (final face in ['regular', 'medium', 'bold', 'black']) {
        loader.addFont(Future.value(ByteData.sublistView(
            File('$fontRoot/roboto-$face.ttf').readAsBytesSync())));
      }
      await loader.load();
    }
    final icons = FontLoader('MaterialIcons');
    icons.addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  for (final profile in ['android-phone', 'ios-phone', 'ios-ipad', 'android-tablet']) {
    for (final language in ['de', 'en', 'es', 'fr', 'pt']) {
      testWidgets('$profile $language store captures', (tester) async {
        final isTablet = profile.contains('ipad') || profile.contains('tablet');
        final pixelRatio = profile == 'ios-ipad' ? 2.0 : 3.0;
        final logicalSize = isTablet
            ? (profile == 'ios-ipad' ? const Size(1032, 1376) : const Size(720, 1280))
            : const Size(390, 844);
        debugDefaultTargetPlatformOverride = profile.startsWith('ios')
            ? TargetPlatform.iOS : TargetPlatform.android;
        tester.view.physicalSize = logicalSize * pixelRatio;
        tester.view.devicePixelRatio = pixelRatio;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          debugDefaultTargetPlatformOverride = null;
        });
        final now = DateTime.now();
        WorkoutLog sample(int rounds, int duration, int pull, int push, int minutesAgo) {
          final movements = [EmomMovement(name: 'Pull-ups', reps: pull), EmomMovement(name: 'Push-ups', reps: push)];
          return WorkoutLog(timestamp: now.subtract(Duration(minutes: minutesAgo)),
              totalRounds: rounds, roundDurationSeconds: duration,
              movementItems: movements, completedRounds: rounds, alternating: true,
              roundDetails: List.generate(rounds, (i) => WorkoutRound(number: i+1,
                  durationSeconds: duration, elapsedMilliseconds: duration*1000,
                  completed: true, movements: [movements[i%2]])));
        }
        final logs = [sample(6, 60, 10, 12, 15), sample(10, 60, 8, 12, 75), sample(8, 45, 8, 12, 135), sample(6, 60, 8, 12, 195)];
        SharedPreferences.setMockInitialValues({
          'preferred_locale': language,
          'workout_configuration': WorkoutConfiguration(totalRounds: 20,
              roundDurationSeconds: 60, alternating: false,
              movements: [EmomMovement(name:'Pull-ups', reps:10), EmomMovement(name:'Push-ups', reps:12)]).toJson(),
          'workout_history': logs.map((l) => l.toJson()).toList(),
          'workout_goals': [Goal(id:'store-weekly-pull', metric:GoalMetric.reps,
              movementName:'Pull-ups', period:GoalPeriod.weekly, target:150,
              createdAt:now.subtract(const Duration(days:30))).toJson()],
        });
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(RepaintBoundary(key: boundaryKey, child: const EmomApp()));
        // Flame widgets animate continuously; fixed pumping avoids pumpAndSettle.
        Future<void> settle() async {
          for (var i=0;i<14;i++) { await tester.pump(const Duration(milliseconds:100)); }
        }
        await settle();
        final l10n = AppLocalizations(Locale(language));
        final dir = Directory('branding/store-assets/source/captures/$profile/$language');
        dir.createSync(recursive:true);
        Future<void> capture(String name) async {
          await tester.pump();
          expect(tester.takeException(), isNull, reason:'No layout errors in $profile/$language/$name');
          final boundary=boundaryKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
          await tester.runAsync(() async {
            final image=await boundary.toImage(pixelRatio:pixelRatio);
            final data=await image.toByteData(format:ui.ImageByteFormat.png);
            await File('${dir.path}/$name.png').writeAsBytes(data!.buffer.asUint8List());
            image.dispose();
          });
        }
        await capture('01-timer');
        final scroll = find.byType(SingleChildScrollView).first;
        await tester.drag(scroll, const Offset(0,-470));
        await settle();
        await capture('02-workout');
        await tester.tap(find.descendant(of:find.byType(BottomNavigationBar), matching:find.text(l10n.history)));
        await settle();
        await capture('03-history');
        await tester.tap(find.descendant(of:find.byType(BottomNavigationBar), matching:find.text(l10n.stats)));
        await settle();
        await capture('05-goals');
        await tester.drag(find.byType(ListView).hitTestable().first, const Offset(0,-250));
        await settle();
        await capture('04-stats');
        await tester.tap(find.descendant(of:find.byType(BottomNavigationBar), matching:find.text(l10n.training)));
        await settle();
        await tester.ensureVisible(find.byType(SwitchListTile).first);
        await settle();
        await capture('06-focus');
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
        debugDefaultTargetPlatformOverride = null;
      });
    }
  }
}
