import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_gin_tenant_mobile/app/core_providers.dart';

/// The language of the app, remembered between launches.
class LocaleController extends Notifier<Locale> {
  static const String key = 'locale';

  @override
  Locale build() {
    final saved = ref.read(sharedPreferencesProvider).getString(key);
    if (saved != null && (saved == 'id' || saved == 'en')) return Locale(saved);
    // First launch: follow the phone when it is English, otherwise Indonesian.
    return PlatformDispatcher.instance.locale.languageCode == 'en' ? const Locale('en') : const Locale('id');
  }

  Future<void> set(Locale locale) async {
    state = locale;
    await ref.read(sharedPreferencesProvider).setString(key, locale.languageCode);
  }
}

final NotifierProvider<LocaleController, Locale> localeProvider =
    NotifierProvider<LocaleController, Locale>(LocaleController.new);
