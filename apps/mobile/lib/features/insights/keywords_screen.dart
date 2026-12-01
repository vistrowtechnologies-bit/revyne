// "Keywords" page opened from the side menu: which of the business's real Google
// search terms its description and posts do not yet mention.
import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../shell/app_header.dart' show MenuAction;
import 'keyword_advice.dart';

class KeywordsScreen extends StatelessWidget {
  const KeywordsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Keywords'), actions: const [MenuAction()]),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
          children: const [KeywordAdviceSection()],
        ),
      );
}
