import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_en.dart';
import '../../l10n/app_localizations_vi.dart';

const String appLocaleStorageKey = 'app_locale';

/// Global notifier controlling the active application [Locale] (`vi` or `en`).
final ValueNotifier<Locale> localeNotifier = ValueNotifier<Locale>(
  const Locale('vi'),
);

/// Loads the persisted application locale from [SharedPreferences].
Future<Locale> loadSavedAppLocale() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(appLocaleStorageKey)?.trim().toLowerCase();
    final resolved = saved == 'en' ? const Locale('en') : const Locale('vi');
    localeNotifier.value = resolved;
    return resolved;
  } catch (_) {
    return localeNotifier.value;
  }
}

/// Updates the active application locale and persists it to [SharedPreferences].
Future<void> setAppLocale(Locale locale) async {
  final normalized = locale.languageCode.toLowerCase().startsWith('en')
      ? const Locale('en')
      : const Locale('vi');
  if (localeNotifier.value != normalized) {
    localeNotifier.value = normalized;
  }
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(appLocaleStorageKey, normalized.languageCode);
  } catch (_) {}
}

/// Whether the globally selected locale is English (for services/formatters without [BuildContext]).
bool get isAppEnglish =>
    localeNotifier.value.languageCode.toLowerCase().startsWith('en');

/// Selects between Vietnamese [vi] and English [en] outside widget trees.
String appTr(String vi, String en) => isAppEnglish ? en : vi;

extension AppLocalizationsBuildContextX on BuildContext {
  /// Safe accessor for [AppLocalizations] that falls back cleanly in isolated widget tests.
  AppLocalizations get l10n =>
      AppLocalizations.of(this) ??
      (isAppEnglish ? AppLocalizationsEn() : AppLocalizationsVi());

  /// Whether the active locale for this [BuildContext] is English (`en`).
  bool get isEnglish => l10n.localeName.toLowerCase().startsWith('en');

  /// Inline bilingual helper subscribed to [Localizations] rebuilds via [l10n].
  String tr(String vi, String en) => isEnglish ? en : vi;
}
