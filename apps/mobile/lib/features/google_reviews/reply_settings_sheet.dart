import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/kit.dart';
import '../../core/widgets/ui.dart';
import '../business/business_repository.dart';
import 'reply_settings.dart';

const replySettingsSaveError = 'Could not save. Check your connection and try again.';

/// Per-rating AI reply settings. Changes only how AI drafts are written; the
/// owner still edits and confirms every reply before it is posted.
class ReplySettingsSheet extends StatefulWidget {
  const ReplySettingsSheet({super.key, required this.initial, required this.businessName, required this.onSave});

  final ReplySettings initial;
  final String businessName;

  /// Saves the settings; throw to report failure (the sheet stays open).
  final Future<void> Function(ReplySettings settings) onSave;

  /// Opens the sheet from the loaded business. If the business cannot be loaded
  /// the sheet still opens with defaults and Save reports a failure.
  static Future<bool?> show(BuildContext context, WidgetRef ref) async {
    var business = ref.read(myBusinessProvider).asData?.value;
    if (business == null) {
      try {
        business = await ref.read(myBusinessProvider.future);
      } catch (_) {
        business = null;
      }
    }
    if (!context.mounted) return null;
    final b = business;
    return showModalBottomSheet<bool>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.dialog))),
      builder: (_) => ReplySettingsSheet(
        initial: b?.replySettings ?? ReplySettings.none,
        businessName: b?.name ?? 'our business',
        onSave: (s) async {
          if (b == null) throw StateError('No business loaded');
          await ref.read(businessRepositoryProvider).updateReplySettings(b.id, s);
          ref.invalidate(myBusinessProvider);
        },
      ),
    );
  }

  @override
  State<ReplySettingsSheet> createState() => _ReplySettingsSheetState();
}

class _ReplySettingsSheetState extends State<ReplySettingsSheet> {
  late ReplySettings _s = widget.initial;
  ReplyGroup _group = ReplyGroup.high;
  bool _busy = false;
  String? _error;

  GroupSettings get _cur => _s.of(_group);

  void _set(GroupSettings g) => setState(() => _s = _s.withGroup(_group, g));

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSave(_s);
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = replySettingsSaveError;
        });
      }
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
        child: Text(t, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: AppColors.muted)),
      );

  @override
  Widget build(BuildContext context) {
    final muted = TextStyle(fontSize: 13, color: AppColors.muted);
    return PopScope(
      canPop: !_busy,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(header: true, child: const Text('Reply settings', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink))),
              const SizedBox(height: AppSpacing.xs),
              Text('How AI drafts your replies. You still check and edit every reply before it is posted.', style: muted),
              const SizedBox(height: AppSpacing.md),
              FilterChips<ReplyGroup>(
                label: 'Review group',
                value: _group,
                onChanged: (g) => setState(() => _group = g),
                options: [for (final g in ReplyGroup.values) KitOption(g, g.label)],
              ),
              Text(_group.note, style: muted),
              const SizedBox(height: AppSpacing.md),
              _label('EXAMPLE OF THE STYLE'),
              Semantics(
                liveRegion: true,
                label: 'Example of the style',
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpacing.gutter),
                  decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppRadius.input)),
                  child: Text(sampleReply(_group, _cur, widget.businessName), style: const TextStyle(fontSize: 15, height: 1.4, color: AppColors.ink)),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Fixed example text. Real drafts answer what each review says${_cur.language == ReplyLanguage.same ? ', in the language of the review' : ''}.',
                style: const TextStyle(fontSize: 12, color: AppColors.muted),
              ),
              const SizedBox(height: AppSpacing.md),
              _label('REPLY LENGTH'),
              FilterChips<ReplyLength>(
                label: 'Reply length',
                value: _cur.length,
                onChanged: (v) => _set(_cur.copyWith(length: v)),
                options: [for (final o in ReplyLength.values) KitOption(o, o.label)],
              ),
              const SizedBox(height: AppSpacing.sm),
              _label('REPLY LANGUAGE'),
              FilterChips<ReplyLanguage>(
                label: 'Reply language',
                value: _cur.language,
                onChanged: (v) => _set(_cur.copyWith(language: v)),
                options: [for (final o in ReplyLanguage.values) KitOption(o, o.label)],
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Semantics(liveRegion: true, child: Text(_error!, style: const TextStyle(fontSize: 14, color: AppColors.danger))),
                ),
              Semantics(
                button: true,
                label: 'Save reply settings',
                excludeSemantics: true,
                onTap: _busy ? null : _save,
                child: GradientButton(label: 'Save settings', icon: Icons.check_rounded, busy: _busy, onPressed: _busy ? null : _save),
              ),
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(96, 48)),
                  onPressed: _busy ? null : () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
