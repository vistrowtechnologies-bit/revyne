// Translation lookup for code that only has a BuildContext (dialogs and helpers that take no WidgetRef).
// Reads the app language from the nearest ProviderScope; falls back to English if there is none.
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';

String trCtx(BuildContext context, String key, {Map<String, String> args = const {}}) {
  var lang = AppLanguage.en;
  try {
    lang = ProviderScope.containerOf(context).read(appLanguageProvider);
  } catch (_) {
    // No ProviderScope above: English.
  }
  return translate(lang, key, args: args);
}
