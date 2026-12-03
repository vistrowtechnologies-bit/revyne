// "Keywords" page opened from the side menu: which of the business's real Google
// search terms its description and posts do not yet mention.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../shell/app_header.dart' show MenuAction;
import 'keyword_advice.dart';

class KeywordsScreen extends ConsumerWidget {
  const KeywordsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(trWatch(ref, 'nav.keywords')), actions: const [MenuAction()]),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
          children: const [KeywordAdviceSection()],
        ),
      );
}
