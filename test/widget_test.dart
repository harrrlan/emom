// Basic smoke test: the EMOM app boots and renders without throwing.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:emom/app/app.dart';
import 'package:emom/features/emom/data/workout_playback.dart';
import 'package:emom/features/emom/data/workout_history_repository.dart';
import 'package:emom/features/history/presentation/pages/history_page.dart';
import 'package:emom/app/localization/app_localizations.dart';
import 'package:emom/app/theme/app_theme.dart';
import 'workout_log_test.dart' show mixedLog;

void main() {
  testWidgets(
      'history renders mixed rounds at phone width and shows both blocks',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'workout_history': [mixedLog().toJson()]
    });
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.darkTheme,
      locale: const Locale('en'),
      localizationsDelegates: const [AppLocalizations.delegate],
      home: Scaffold(body: HistoryTab(repository: WorkoutHistoryRepository())),
    ));
    await tester.pumpAndSettle();
    expect(find.text('180'), findsNWidgets(2));
    await tester.tap(find.text('Round breakdown'));
    await tester.pumpAndSettle();
    expect(find.text('ROUND 1–10'), findsOneWidget);
    expect(find.text('ROUND 11–20'), findsOneWidget);
    expect(find.text('10 × Pull-ups'), findsOneWidget);
    expect(find.text('8 × Pull-ups'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('EmomApp builds and shows the timer screen',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(const EmomApp());
    // Let async initialization (locale + config load) settle.
    await tester.pumpAndSettle();

    // The app boots into a MaterialApp without throwing.
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets(
      'workout switches reach native playback and preparation is visible',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      WorkoutPlayback.channel,
      (call) async {
        calls.add(call);
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(WorkoutPlayback.channel, null));
    await tester.pumpWidget(const EmomApp());
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsNWidgets(2));
    final soundSwitch = find.byType(SwitchListTile).first;
    await tester.ensureVisible(soundSwitch);
    await tester.tap(soundSwitch);
    await tester.pumpAndSettle();
    final screenSwitch = find.byType(SwitchListTile).last;
    await tester.ensureVisible(screenSwitch);
    await tester.tap(screenSwitch);
    await tester.pumpAndSettle();
    final start = find.widgetWithText(FilledButton, 'START');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pump();
    await tester.pump();
    expect(find.text('GET READY'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(calls.single.method, 'start');
    expect(calls.single.arguments['soundsEnabled'], false);
    expect(calls.single.arguments['keepScreenOn'], false);
    final extend = find.text('+10 rounds');
    await tester.ensureVisible(extend);
    await tester.tap(extend);
    await tester.pump();
    expect(calls.last.method, 'timeline');
    expect(calls.last.arguments['rounds'], 30);
    expect(calls.last.arguments['currentRound'], 1);
    final reps = find.descendant(
      of: find.byKey(const ValueKey('live-reps-0')),
      matching: find.byType(TextFormField),
    );
    await tester.ensureVisible(reps);
    await tester.enterText(reps, '10');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.text('10 REPS'), findsOneWidget);
    final pause = find.widgetWithText(FilledButton, 'PAUSE');
    await tester.ensureVisible(pause);
    await tester.tap(pause);
    await tester.pump();
    expect(calls.last.method, 'stop');
    await tester.pumpWidget(const SizedBox());
  });
}
