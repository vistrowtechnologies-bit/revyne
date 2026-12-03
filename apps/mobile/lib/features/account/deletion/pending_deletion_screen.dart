import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/tokens.dart';
import '../../auth/auth_repository.dart';
import 'deletion_export.dart';
import 'deletion_repository.dart';
import 'deletion_state.dart';

/// Shown instead of the app while the account is pending deletion.
class PendingDeletionScreen extends ConsumerStatefulWidget {
  const PendingDeletionScreen({super.key});

  @override
  ConsumerState<PendingDeletionScreen> createState() => _PendingDeletionScreenState();
}

class _PendingDeletionScreenState extends ConsumerState<PendingDeletionScreen> {
  bool _busy = false;

  void _toast(String m) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
  }

  Future<void> _restore() async {
    setState(() => _busy = true);
    try {
      await ref.read(accountDeletionRepositoryProvider).restore();
      ref.invalidate(accountDeletionStateProvider);
    } on GraceExpiredException {
      _toast('The 30 days are over, so this account can no longer be restored.');
    } on NotPendingException {
      ref.invalidate(accountDeletionStateProvider);
    } catch (_) {
      _toast('Could not restore your account. Please try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _export() async {
    setState(() => _busy = true);
    final m = await shareAccountExport(ref);
    _toast(m);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(accountDeletionStateProvider).value;
    final pending = state is AccountDeletionPending ? state : null;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.schedule_rounded, size: 48, color: AppColors.violet),
              const SizedBox(height: AppSpacing.md),
              const Text('Your account is scheduled for deletion',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: AppFont.section, fontWeight: FontWeight.w800)),
              const SizedBox(height: AppSpacing.sm),
              if (pending != null)
                Text(
                  'It will be deleted on ${formatDeletionDate(pending.scheduledFor)} '
                  '(${pending.daysLeft} ${pending.daysLeft == 1 ? 'day' : 'days'} left). Restore it any time before then.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.onSurfaceVariant),
                ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(onPressed: _busy ? null : _restore, child: const Text('Restore my account')),
              const SizedBox(height: 8),
              TextButton(onPressed: _busy ? null : _export, child: const Text('Download my data')),
              TextButton(
                onPressed: _busy ? null : () => ref.read(authRepositoryProvider).signOut(),
                child: const Text('Sign out'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
