import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:emom/app/app.dart';
import 'package:emom/app/localization/app_localizations.dart';
import 'package:emom/app/theme/app_theme.dart';
import 'package:emom/features/emom/data/workout_history_repository.dart';
import 'package:emom/features/history/presentation/pages/history_page.dart';
import 'package:emom/features/stats/presentation/widgets/celebration_overlay.dart';

Future<void> settle(WidgetTester tester) async {
  // Some stats widgets animate continuously.
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void setScreen(WidgetTester tester, Size size, FakeViewPadding insets,
    {TargetPlatform platform = TargetPlatform.android}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.view.viewPadding = insets;
  tester.view.padding = insets;
  debugDefaultTargetPlatformOverride = platform;
  final previousHitTestPolicy = WidgetController.hitTestWarningShouldBeFatal;
  WidgetController.hitTestWarningShouldBeFatal = true;
  addTearDown(() {
    tester.view.reset();
    debugDefaultTargetPlatformOverride = null;
    WidgetController.hitTestWarningShouldBeFatal = previousHitTestPolicy;
  });
}

void insideSafeArea(
    WidgetTester tester, Finder finder, Size size, FakeViewPadding insets,
    {double keyboard = 0}) {
  expect(finder, findsOneWidget);
  final rect = tester.getRect(finder);
  expect(rect.left, greaterThanOrEqualTo(insets.left - 0.01));
  expect(rect.right, lessThanOrEqualTo(size.width - insets.right + 0.01));
  expect(rect.top, greaterThanOrEqualTo(insets.top - 0.01));
  expect(
      rect.bottom,
      lessThanOrEqualTo(
          size.height - (keyboard > 0 ? keyboard : insets.bottom) + 0.01));
}

Future<void> boot(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({'preferred_locale': 'en'});
  await tester.pumpWidget(const EmomApp());
  await settle(tester);
}

Future<void> closeApp(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump();
  debugDefaultTargetPlatformOverride = null;
}

Finder filledButton(String label) => find.ancestor(
      of: find.text(label),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );

void main() {
  final profiles = [
    (
      'Android navigation buttons',
      const Size(390, 844),
      const FakeViewPadding(top: 24, bottom: 48),
      TargetPlatform.android
    ),
    (
      'Android gestures',
      const Size(390, 844),
      const FakeViewPadding(top: 32, bottom: 24),
      TargetPlatform.android
    ),
    (
      'Android landscape side navigation',
      const Size(844, 390),
      const FakeViewPadding(left: 44, right: 48),
      TargetPlatform.android
    ),
    (
      'small Android with navigation buttons',
      const Size(360, 640),
      const FakeViewPadding(top: 24, bottom: 48),
      TargetPlatform.android
    ),
    (
      'iPhone notch and home indicator',
      const Size(390, 844),
      const FakeViewPadding(top: 59, bottom: 34),
      TargetPlatform.iOS
    ),
    (
      'iPhone landscape notch',
      const Size(844, 390),
      const FakeViewPadding(left: 44, right: 44, bottom: 21),
      TargetPlatform.iOS
    ),
    (
      'iPad home indicator',
      const Size(1032, 1376),
      const FakeViewPadding(top: 24, bottom: 24),
      TargetPlatform.iOS
    ),
  ];
  for (final (name, size, insets, platform) in profiles) {
    testWidgets('$name keeps all tabs and navigation inside safe area',
        (tester) async {
      setScreen(tester, size, insets, platform: platform);
      await boot(tester);
      for (final label in ['TRAINING', 'STATS', 'HISTORY']) {
        final navLabel = find.descendant(
            of: find.byType(BottomNavigationBar), matching: find.text(label));
        insideSafeArea(tester, navLabel, size, insets);
        await tester.tap(navLabel);
        await settle(tester);
        insideSafeArea(tester, find.byType(IndexedStack), size, insets);
        expect(tester.takeException(), isNull);
      }
      final info = find.widgetWithIcon(IconButton, Icons.info_outline);
      insideSafeArea(tester, info, size, insets);
      await closeApp(tester);
    });
  }

  for (final size in [const Size(360, 640), const Size(844, 390)]) {
    testWidgets('language and donation sheets fit $size with system insets',
        (tester) async {
      const insets = FakeViewPadding(top: 32, left: 32, right: 24, bottom: 48);
      setScreen(tester, size, insets);
      await boot(tester);
      await tester.tap(find.byIcon(Icons.info_outline));
      await settle(tester);
      final language = find.widgetWithText(ListTile, 'Language');
      insideSafeArea(tester, language, size, insets);
      await tester.tap(language);
      await settle(tester);
      expect(tester.takeException(), isNull);
      final english = find.widgetWithText(ListTile, 'English').last;
      await tester.ensureVisible(english);
      await settle(tester);
      insideSafeArea(tester, english, size, insets);
      await tester.tap(english);
      await settle(tester);
      await tester.tap(find.text('PayPal'));
      await settle(tester);
      final donation = find
          .byWidgetPredicate((widget) => widget is FilledButton)
          .hitTestable()
          .last;
      await tester.ensureVisible(donation);
      await settle(tester);
      insideSafeArea(tester, donation, size, insets);
      expect(tester.takeException(), isNull);
      await tester.tap(find.widgetWithIcon(IconButton, Icons.close).last);
      await settle(tester);
      final l10n = AppLocalizations(const Locale('en'));
      for (final title in [l10n.privacy, l10n.imprint]) {
        await tester.tap(find.byIcon(Icons.info_outline));
        await settle(tester);
        final legal = find.widgetWithText(ListTile, title);
        await tester.ensureVisible(legal);
        await settle(tester);
        await tester.tap(legal);
        await settle(tester);
        final close = find.widgetWithIcon(IconButton, Icons.close).last;
        insideSafeArea(tester, close, size, insets);
        final scroll = find.descendant(
            of: find.byType(BottomSheet),
            matching: find.byType(SingleChildScrollView));
        insideSafeArea(tester, scroll, size, insets);
        await tester.tap(close);
        await settle(tester);
        expect(tester.takeException(), isNull);
      }
      await closeApp(tester);
    });
  }

  for (final (size, keyboard) in [
    (const Size(360, 640), 280.0),
    (const Size(844, 390), 210.0)
  ]) {
    testWidgets('movement editor stays reachable above keyboard on $size',
        (tester) async {
      const insets = FakeViewPadding(top: 32, left: 24, right: 24, bottom: 48);
      setScreen(tester, size, insets);
      await boot(tester);
      final add = find.widgetWithText(OutlinedButton, 'ADD MOVEMENT');
      await tester.ensureVisible(add);
      await settle(tester);
      await tester.tap(add);
      await settle(tester);
      final close = find.widgetWithIcon(IconButton, Icons.close).last;
      insideSafeArea(tester, close, size, insets);
      final name = find.byWidgetPredicate((widget) =>
          widget is TextField && widget.decoration?.labelText == 'Name');
      await tester.ensureVisible(name);
      await tester.tap(name);
      await tester.enterText(name, 'Test movement');
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      tester.view.padding = const FakeViewPadding(top: 32, left: 24, right: 24);
      await settle(tester);
      expect(tester.takeException(), isNull);
      final submit = filledButton('ADD MOVEMENT');
      await tester.ensureVisible(submit);
      await settle(tester);
      insideSafeArea(tester, submit, size, insets, keyboard: keyboard);
      await tester.tap(submit);
      await settle(tester);
      expect(find.byIcon(Icons.close), findsNothing);
      await closeApp(tester);
    });

    testWidgets('goal save is reachable above keyboard on $size',
        (tester) async {
      const insets = FakeViewPadding(top: 32, left: 24, right: 24, bottom: 48);
      setScreen(tester, size, insets);
      await boot(tester);
      await tester.tap(find.descendant(
          of: find.byType(BottomNavigationBar), matching: find.text('STATS')));
      await settle(tester);
      await tester.tap(find.text('ADD GOAL'));
      await settle(tester);
      final sheetScroll = find
          .descendant(
              of: find.byType(BottomSheet),
              matching: find.byWidgetPredicate((widget) =>
                  widget is Scrollable &&
                  widget.axisDirection == AxisDirection.down))
          .first;
      final target = find.byType(TextField);
      await tester.scrollUntilVisible(target, 150, scrollable: sheetScroll);
      await settle(tester);
      insideSafeArea(tester, target, size, insets);
      await tester.tap(target);
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      tester.view.padding = const FakeViewPadding(top: 32, left: 24, right: 24);
      await settle(tester);
      final save = filledButton('SAVE GOAL');
      await tester.scrollUntilVisible(save, 100, scrollable: sheetScroll);
      await settle(tester);
      insideSafeArea(tester, save, size, insets, keyboard: keyboard);
      expect(tester.takeException(), isNull);
      await tester.tap(save);
      await settle(tester);
      expect(find.byType(BottomSheet), findsNothing);
      await closeApp(tester);
    });
  }

  testWidgets('standalone history stays clear of side and bottom system areas',
      (tester) async {
    const size = Size(844, 390),
        insets = FakeViewPadding(left: 44, right: 48, bottom: 24);
    setScreen(tester, size, insets);
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        localizationsDelegates: const [AppLocalizations.delegate],
        home: HistoryPage(repository: WorkoutHistoryRepository())));
    await settle(tester);
    insideSafeArea(tester, find.byType(HistoryTab), size, insets);
    expect(tester.takeException(), isNull);
    await closeApp(tester);
  });

  testWidgets('workout completion stays scrollable inside landscape safe area',
      (tester) async {
    const size = Size(844, 390),
        insets = FakeViewPadding(top: 24, left: 44, right: 48, bottom: 48);
    setScreen(tester, size, insets);
    var dismissed = false;
    await tester.pumpWidget(MaterialApp(
        theme: AppTheme.darkTheme,
        home: CelebrationOverlay(
            title: 'WORKOUT COMPLETE',
            rounds: 20,
            reps: 200,
            streak: 5,
            streakLabel: 'weeks',
            roundsLabel: 'Rounds',
            repsLabel: 'Reps',
            tapToContinue: 'Tap to continue',
            onDismiss: () => dismissed = true)));
    await settle(tester);
    final continueLabel = find.text('Tap to continue');
    await tester.ensureVisible(continueLabel);
    await settle(tester);
    insideSafeArea(tester, continueLabel, size, insets);
    expect(tester.takeException(), isNull);
    await tester.tap(continueLabel);
    expect(dismissed, isTrue);
    await closeApp(tester);
  });
}
