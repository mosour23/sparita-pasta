import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LanguageProvider extends ChangeNotifier {
  static const _preferenceKey = 'app_language';

  Locale _locale = const Locale('en', 'SA');
  Locale get locale => _locale;

  LanguageProvider() {
    unawaited(_loadSavedLanguage());
  }

  Future<void> _loadSavedLanguage() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final languageCode = preferences.getString(_preferenceKey);
      if (languageCode == null) return;
      if (languageCode == 'en' || languageCode == 'ar') {
        _locale = Locale(languageCode, 'SA');
        notifyListeners();
      }
    } catch (_) {
      // Keep English as the default if browser storage is unavailable.
    }
  }

  void setLanguageCode(String languageCode) {
    if (languageCode != 'en' && languageCode != 'ar') return;
    final nextLocale = Locale(languageCode, 'SA');
    if (_locale == nextLocale) return;

    _locale = nextLocale;
    notifyListeners();
    unawaited(_saveLanguage(languageCode));
  }

  Future<void> _saveLanguage(String languageCode) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_preferenceKey, languageCode);
    } catch (_) {
      // The language still changes for this session if storage is unavailable.
    }
  }
}
