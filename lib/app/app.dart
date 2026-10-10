import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../features/emom/data/workout_history_repository.dart';
import '../features/emom/presentation/pages/home_page.dart';
import 'localization/app_localizations.dart';
import 'localization/locale_controller.dart';
import 'theme/app_theme.dart';

class EmomApp extends StatefulWidget {
  const EmomApp({super.key});

  @override
  State<EmomApp> createState() => _EmomAppState();
}

class _EmomAppState extends State<EmomApp> {
  late final LocaleController _localeController;

  @override
  void initState() {
    super.initState();
    _localeController =
        LocaleController(repository: WorkoutHistoryRepository());
    _localeController.initialize(
      WidgetsBinding.instance.platformDispatcher.locale,
    );
  }

  @override
  void dispose() {
    _localeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _localeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'EMOM',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.darkTheme,
          locale: _localeController.locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: _localeController.isReady
              ? HomePage(localeController: _localeController)
              : const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                ),
        );
      },
    );
  }
}
