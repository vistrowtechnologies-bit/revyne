import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n/app_language.dart';
import '../../core/supabase/supabase_providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../../core/widgets/ui.dart';
import '../shell/app_header.dart';

/// Same address as "Contact support" on the Account screen.
const helpSupportEmail = 'hello@vistrow.com';

/// Keep in step with `version:` in pubspec.yaml (no package_info dependency in the app).
const helpAppVersion = '1.0.0 (build 1)';

const helpSubjects = ['Something is not working', 'Question about my plan', 'Feature idea', 'Other'];
const helpMessageMax = 600;

typedef HelpLauncher = Future<bool> Function(Uri uri);

/// The mailto link for the support form. The query is percent-encoded by hand so
/// spaces are %20 (not '+') and newlines, '&' and non-ASCII survive every mail app.
Uri buildSupportMailto({required String subject, required String message, required String appVersion, String? email}) {
  final body = StringBuffer()
    ..write(message.trim())
    ..write('\n\n--\nRevYne app $appVersion')
    ..write('\nSigned in as: ${(email == null || email.isEmpty) ? 'not signed in' : email}');
  final query = 'subject=${Uri.encodeComponent('RevYne help: $subject')}&body=${Uri.encodeComponent(body.toString())}';
  return Uri(scheme: 'mailto', path: helpSupportEmail, query: query);
}

class HelpScreen extends ConsumerStatefulWidget {
  const HelpScreen({super.key, this.launch, this.appVersion = helpAppVersion});

  /// Injectable so tests never open an email app.
  final HelpLauncher? launch;
  final String appVersion;

  @override
  ConsumerState<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends ConsumerState<HelpScreen> {
  final _message = TextEditingController();
  String _subject = helpSubjects.first;

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  bool get _canSend => _message.text.trim().isNotEmpty;

  Future<void> _send() async {
    final email = ref.read(supabaseProvider).auth.currentUser?.email;
    final uri = buildSupportMailto(subject: _subject, message: _message.text, appVersion: widget.appVersion, email: email);
    var ok = false;
    try {
      ok = await (widget.launch ?? launchUrl)(uri);
    } catch (_) {
      ok = false; // no mail app: launchUrl can throw as well as return false
    }
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No email app found. Write to $helpSupportEmail.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(trWatch(ref, 'help.title')), actions: const [MenuAction()]),
      body: ListView(
        padding: const EdgeInsets.all(AppSizes.screenMargin),
        children: [
          const Text('Tell us what you need. We reply by email.', style: TextStyle(fontSize: AppFont.body, color: AppColors.muted)),
          const SizedBox(height: AppSpacing.md),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trWatch(ref, 'help.topicLabel'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in helpSubjects)
                      ChoiceChip(
                        label: Text(s, style: const TextStyle(fontSize: AppFont.chip)),
                        selected: _subject == s,
                        onSelected: (_) => setState(() => _subject = s),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  key: const Key('help-message'),
                  controller: _message,
                  maxLength: helpMessageMax,
                  maxLines: 5,
                  minLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: trWatch(ref, 'help.msgLabel'), alignLabelWithHint: true),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: AppSizes.buttonHeight,
                  width: double.infinity,
                  child: CardActionButton(label: 'Send', icon: Icons.send_rounded, onPressed: _canSend ? _send : null),
                ),
                const SizedBox(height: 8),
                const Center(child: Text('This opens your email app.', style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip))),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(title: 'Common questions'),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < _faqs.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  ExpansionTile(
                    shape: const Border(),
                    collapsedShape: const Border(),
                    title: Text(_faqs[i].$1, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle)),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [Text(_faqs[i].$2, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body))],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _faqs = [
  ('Does RevYne post without asking me?', 'No. RevYne never posts or replies on Google without your OK. Anything it writes is a draft you can edit first.'),
  ('How long until a post or photo shows on Google?', 'Google checks posts and photos first, so it can take 24 to 48 hours to appear.'),
  ('Who decides what goes live?', 'Google, not RevYne, decides what goes live on your profile.'),
];
