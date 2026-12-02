// App language (A20). Device-only: saved in shared_preferences under
// 'app_language'. Strings use the same dotted ids as the web app. Only strings
// that have a key are translated; everything else stays hard-coded English.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'strings_en.dart';
import 'strings_hi.dart';
import 'strings_web_en.dart';
import 'strings_web_hi.dart';

const appLanguagePrefsKey = 'app_language';

enum AppLanguage {
  en('English'),
  hi('Hindi (beta)');

  const AppLanguage(this.label);

  /// Shown in the language picker (the same in every language).
  final String label;

  static AppLanguage fromCode(String? code) => code == 'hi' ? AppLanguage.hi : AppLanguage.en;
}

/// Looks [key] up in [lang]; falls back to English, then to the key itself.
/// `{name}` placeholders are replaced from [args]; unknown ones are kept.
String translate(AppLanguage lang, String key, {Map<String, String> args = const {}}) {
  var s = (lang == AppLanguage.hi ? (stringsHi[key] ?? webStringsHi[key]) : null) ?? stringsEn[key] ?? webStringsEn[key] ?? key;
  if (args.isNotEmpty) {
    s = s.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => args[m[1]] ?? m[0]!);
  }
  return s;
}

/// Key of the greeting for the local hour (same cut-offs as `greeting()`).
String greetingKey(DateTime now) {
  final h = now.hour;
  if (h < 12) return 'home.greeting.morning';
  if (h < 17) return 'home.greeting.afternoon';
  return 'home.greeting.evening';
}

class AppLanguageNotifier extends Notifier<AppLanguage> {
  bool _touched = false;

  @override
  AppLanguage build() {
    _load();
    return AppLanguage.en;
  }

  Future<void> _load() async {
    try {
      final code = (await SharedPreferences.getInstance()).getString(appLanguagePrefsKey);
      if (!_touched && ref.mounted) state = AppLanguage.fromCode(code);
    } catch (_) {
      // No saved choice readable: stay on English.
    }
  }

  /// Applies at once, then saves on this device.
  Future<void> set(AppLanguage lang) async {
    _touched = true;
    state = lang;
    try {
      await (await SharedPreferences.getInstance()).setString(appLanguagePrefsKey, lang.name);
    } catch (_) {
      // Still switches for this run.
    }
  }
}

final appLanguageProvider = NotifierProvider<AppLanguageNotifier, AppLanguage>(retry: (_, _) => null, AppLanguageNotifier.new);

/// One-off lookup (callbacks, initState). Does not rebuild on a language change.
String tr(WidgetRef ref, String key, {Map<String, String> args = const {}}) => translate(ref.read(appLanguageProvider), key, args: args);

/// Lookup for build(): rebuilds the widget when the language changes.
String trWatch(WidgetRef ref, String key, {Map<String, String> args = const {}}) => translate(ref.watch(appLanguageProvider), key, args: args);
