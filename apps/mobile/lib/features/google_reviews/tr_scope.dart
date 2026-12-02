import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import 'reply_settings.dart';

/// Translator handed to [TrBuilder] builders.
typedef Tr = String Function(String key, {Map<String, String> args});

String _en(String key, {Map<String, String> args = const {}}) => translate(AppLanguage.en, key, args: args);

/// For widgets that have no `ref`: rebuilds when the app language changes. With
/// no ProviderScope above it (some widget tests), it falls back to English.
class TrBuilder extends StatelessWidget {
  const TrBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, Tr t) builder;

  @override
  Widget build(BuildContext context) {
    var hasScope = true;
    try {
      ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      hasScope = false;
    }
    if (!hasScope) return builder(context, _en);
    return Consumer(builder: (context, ref, _) => builder(context, (key, {args = const {}}) => trWatch(ref, key, args: args)));
  }
}

/// Reply-language name; only the ones the web has a key for (the native-script
/// names of the other languages stay as they are).
String replyLanguageLabel(ReplyLanguage l, Tr t) => switch (l) {
  ReplyLanguage.same || ReplyLanguage.en || ReplyLanguage.hi || ReplyLanguage.hinglish => t('replyset.lang.${l.wire}'),
  _ => l.label,
};

/// "Last 5 weeks loaded" → "last 5 weeks loaded" (for use inside brackets).
String lowerFirst(String s) => s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);
