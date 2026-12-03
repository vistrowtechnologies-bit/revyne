import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/tokens.dart';
import '../../business/business_repository.dart';
import 'deletion_export.dart';
import 'deletion_repository.dart';
import 'deletion_state.dart';

const playSubscriptionsUrl = 'https://play.google.com/store/account/subscriptions';

/// Delete-account flow (only reachable with the ACCOUNT_DELETION_V2 flag on):
/// 1 what goes and what stays, 2 type the name or DELETE, 3 the scheduled date.
class DeleteAccountFlowScreen extends ConsumerStatefulWidget {
  const DeleteAccountFlowScreen({super.key});

  @override
  ConsumerState<DeleteAccountFlowScreen> createState() => _DeleteAccountFlowScreenState();
}

class _DeleteAccountFlowScreenState extends ConsumerState<DeleteAccountFlowScreen> {
  final _confirm = TextEditingController();
  int _step = 0;
  String? _reason;
  bool _busy = false;
  String? _error;
  AccountDeletionPending? _done;

  @override
  void dispose() {
    _confirm.dispose();
    super.dispose();
  }

  String? get _businessName => ref.read(myBusinessProvider).value?.name;

  Future<void> _export() async {
    setState(() => _busy = true);
    final msg = await shareAccountExport(ref);
    if (!mounted) return;
    setState(() => _busy = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submit() async {
    if (_busy || !deletionConfirmMatches(_confirm.text, _businessName)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final s = await ref.read(accountDeletionRepositoryProvider).request(confirm: _confirm.text.trim(), reason: _reason);
      if (!mounted) return;
      if (s is AccountDeletionPending) {
        setState(() {
          _done = s;
          _step = 2;
          _busy = false;
        });
      } else {
        setState(() {
          _error = 'Something went wrong. Please try again.';
          _busy = false;
        });
      }
    } on ConfirmMismatchException catch (e) {
      _fail(e.message ?? "That doesn't match. Type your business name or DELETE.");
    } on AlreadyPendingException catch (e) {
      // Already scheduled elsewhere: continue to the gate, which shows the date.
      if (!mounted) return;
      ref.invalidate(accountDeletionStateProvider);
      _fail(e.scheduledFor == null ? 'Deletion is already scheduled.' : 'Deletion is already scheduled for ${formatDeletionDate(e.scheduledFor!)}.');
    } catch (_) {
      _fail('Could not schedule the deletion. Please try again.');
    }
  }

  void _fail(String msg) {
    if (!mounted) return;
    setState(() {
      _error = msg;
      _busy = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _step != 2,
      child: Scaffold(
        appBar: AppBar(title: const Text('Delete account'), automaticallyImplyLeading: _step != 2),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: switch (_step) {
              0 => _stepOne(),
              1 => _stepTwo(),
              _ => _stepDone(),
            },
          ),
        ),
      ),
    );
  }

  Widget _bullets(String title, List<String> items, {IconData icon = Icons.check_rounded, Color? color}) => Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
          const SizedBox(height: 6),
          for (final i in items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(icon, size: 18, color: color ?? AppColors.muted),
                const SizedBox(width: 8),
                Expanded(child: Text(i)),
              ]),
            ),
        ]),
      );

  List<Widget> _stepOne() => [
        const Text('Before you go', style: TextStyle(fontSize: AppFont.section, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('Your account is deleted 30 days after you confirm. Until then you can sign in and restore it.'),
        const SizedBox(height: AppSpacing.md),
        _bullets('What is deleted', const [
          'Your RevYne account and business',
          'Review page visits and private messages',
          "RevYne's access to your Google profile",
        ], icon: Icons.delete_outline_rounded, color: AppColors.danger),
        _bullets('What stays', const [
          "Reviews, replies, posts and photos already on Google stay on Google; RevYne can't remove them.",
          'Invoices are kept as tax law requires.',
          'Anonymous totals, with nothing that identifies you.',
          'A minimal record that the account was deleted.',
        ]),
        _bullets('Your subscription', const [
          'Deleting your account does not cancel a Google Play subscription. Cancel it in Play so you are not charged again.',
        ], icon: Icons.info_outline_rounded),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => launchUrl(Uri.parse(playSubscriptionsUrl), mode: LaunchMode.externalApplication),
            child: const Text('Open Play subscriptions'),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        OutlinedButton.icon(
          onPressed: _busy ? null : _export,
          icon: const Icon(Icons.download_rounded),
          label: const Text('Download my data first'),
        ),
        const SizedBox(height: 6),
        const Text(
          'The file includes the customer names, phone numbers and messages you collected. Keep it private.',
          style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip),
        ),
        const SizedBox(height: AppSpacing.lg),
        const Text('Why are you leaving? (optional)', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final e in deletionReasons.entries)
            ChoiceChip(
              label: Text(e.value),
              selected: _reason == e.key,
              onSelected: (on) => setState(() => _reason = on ? e.key : null),
            ),
        ]),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(autofocus: true, onPressed: () => Navigator.pop(context), child: const Text('Keep my account')),
        const SizedBox(height: 8),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          onPressed: () => setState(() => _step = 1),
          child: const Text('Continue to delete'),
        ),
      ];

  List<Widget> _stepTwo() {
    final name = _businessName;
    final ok = deletionConfirmMatches(_confirm.text, name);
    return [
      const Text('Confirm deletion', style: TextStyle(fontSize: AppFont.section, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text(name == null || name.trim().isEmpty ? 'Type DELETE to confirm.' : 'Type your business name ($name) or DELETE to confirm.'),
      const SizedBox(height: AppSpacing.md),
      TextField(
        controller: _confirm,
        enabled: !_busy,
        autocorrect: false,
        textCapitalization: TextCapitalization.none,
        decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Confirmation'),
        onChanged: (_) => setState(() => _error = null),
      ),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_error!, style: const TextStyle(color: AppColors.danger))),
      const SizedBox(height: AppSpacing.lg),
      FilledButton(
        style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
        onPressed: ok && !_busy ? _submit : null,
        child: _busy
            ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Text('Delete my account'),
      ),
      const SizedBox(height: 8),
      TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
    ];
  }

  List<Widget> _stepDone() => [
        Icon(Icons.schedule_rounded, size: 48, color: AppColors.violet),
        const SizedBox(height: AppSpacing.md),
        const Text('Deletion scheduled', style: TextStyle(fontSize: AppFont.section, fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Text('Your account will be deleted on ${formatDeletionDate(_done!.scheduledFor)}. '
            'Sign in before then and tap Restore to keep it.'),
        const SizedBox(height: AppSpacing.lg),
        FilledButton(
          // The state refresh moves the app to the pending-deletion screen.
          onPressed: () => ref.invalidate(accountDeletionStateProvider),
          child: const Text('Continue'),
        ),
      ];
}
