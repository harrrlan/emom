import 'package:flutter/material.dart';

import '../../features/emom/data/workout_history_repository.dart';
import 'app_localizations.dart';

class LocaleController extends ChangeNotifier {
  LocaleController({required WorkoutHistoryRepository repository})
      : _repository = repository;

  final WorkoutHistoryRepository _repository;

  Locale _locale = const Locale('en');
  bool _isReady = false;

  Locale get locale => _locale;
  bool get isReady => _isReady;

  Future<void> initialize(Locale systemLocale) async {
    final saved = await _repository.loadPreferredLocaleTag();

    Locale resolved;
    if (saved != null && saved.trim().isNotEmpty) {
      resolved = _resolveSupported(_parseLocaleTag(saved));
    } else {
      resolved = _resolveSupported(systemLocale);
      await _repository.savePreferredLocaleTag(_localeToTag(resolved));
    }

    _locale = resolved;
    _isReady = true;
    notifyListeners();
  }

  Future<void> setLocale(Locale locale) async {
    final resolved = _resolveSupported(locale);
    if (resolved == _locale) {
      return;
    }

    _locale = resolved;
    await _repository.savePreferredLocaleTag(_localeToTag(resolved));
    notifyListeners();
  }

  AppLanguage get currentLanguage {
    return AppLocalizations.supportedLanguages.firstWhere(
      (item) => item.locale.languageCode == _locale.languageCode,
      orElse: () => AppLocalizations.supportedLanguages.first,
    );
  }

  Locale _resolveSupported(Locale locale) {
    for (final supported in AppLocalizations.supportedLocales) {
      if (supported.languageCode == locale.languageCode &&
          supported.countryCode == locale.countryCode) {
        return supported;
      }
    }

    for (final supported in AppLocalizations.supportedLocales) {
      if (supported.languageCode == locale.languageCode) {
        return supported;
      }
    }

    return const Locale('en');
  }

  Locale _parseLocaleTag(String tag) {
    final normalized = tag.replaceAll('-', '_');
    final parts = normalized.split('_');
    if (parts.length >= 2) {
      return Locale(parts[0], parts[1]);
    }
    return Locale(parts.first);
  }

  String _localeToTag(Locale locale) {
    final country = locale.countryCode;
    if (country == null || country.isEmpty) {
      return locale.languageCode;
    }
    return '${locale.languageCode}_$country';
  }
}
