import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/ui.dart';
import '../business/business.dart';
import '../business/business_repository.dart';
import 'poster_pdf.dart';
import 'qr_codes_repository.dart';

/// wa.me share link for one QR: same friendly line as the main share, with this QR's link.
Uri qrShareUri(Business business, String code) => Uri.https('wa.me', '/', {
      'text': 'Thank you for visiting ${business.name}. We\'d love to hear about your experience: ${qrLink(business, code)}',
    });

/// "Your QR codes": one named QR per place the owner hands it out, each with its scan count.
/// Quiet when the database does not have the feature yet; the main QR above never depends on it.
class QrCodesSection extends ConsumerWidget {
  const QrCodesSection({super.key, this.launch});

  /// Opens the share wa.me link. Injectable so tests never launch anything.
  final Future<bool> Function(Uri uri)? launch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(myBusinessProvider).value;
    if (business == null) return const SizedBox.shrink();
    final state = ref.watch(reviewQrCodesProvider);

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'YOUR QR CODES',
            style: TextStyle(fontSize: AppFont.chip, fontWeight: FontWeight.w800, color: AppColors.muted, letterSpacing: 0.8),
          ),
          const SizedBox(height: AppSpacing.sm),
          state.when(
            loading: () => const CardSkeleton(lines: 2),
            error: (_, _) => AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Could not load your QR codes.', style: TextStyle(fontSize: AppFont.body, color: AppColors.muted)),
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    key: const ValueKey('qr-retry'),
                    style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                    onPressed: () => ref.invalidate(reviewQrCodesProvider),
                    child: Text(trWatch(ref, 'common.tryAgain')),
                  ),
                ],
              ),
            ),
            data: (s) => s.unavailable ? const _UnavailableCard() : _Body(business: business, state: s, launch: launch),
          ),
        ],
      ),
    );
  }
}

class _UnavailableCard extends StatelessWidget {
  const _UnavailableCard();

  @override
  Widget build(BuildContext context) => const AppCard(
        key: ValueKey('qr-unavailable'),
        child: Row(
          children: [
            Icon(Icons.qr_code_2_rounded, size: 28, color: AppColors.muted),
            SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: Text(
                'QR codes are being set up. Your main QR still works.',
                style: TextStyle(fontSize: AppFont.body, color: AppColors.muted),
              ),
            ),
          ],
        ),
      );
}

class _Body extends ConsumerWidget {
  const _Body({required this.business, required this.state, this.launch});

  final Business business;
  final QrCodesState state;
  final Future<bool> Function(Uri uri)? launch;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final name = await showQrNameDialog(context, title: tr(ref, 'qr.add'), confirm: tr(ref, 'common.add'), hint: 'Counter, Table 3, Flyer');
    if (name == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(qrCodesRepositoryProvider).add(business.id, name);
      ref.invalidate(reviewQrCodesProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(
        content: Text(isQrLimitError(e) ? 'You can have up to $maxQrCodes QR codes.' : 'Could not add the QR code. Please try again.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = state.items;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (items.isEmpty) ...[
            Icon(Icons.qr_code_2_rounded, size: 36, color: AppColors.violet),
            const SizedBox(height: AppSpacing.sm),
            const Text(
              'Add a QR code for each place you hand it out',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'See which one gets the most scans.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppFont.chip, color: AppColors.muted),
            ),
          ] else
            for (final qr in items) _QrRow(business: business, qr: qr, launch: launch),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: CardActionButton(
              label: 'Add QR code',
              icon: Icons.add_rounded,
              onPressed: state.atLimit ? null : () => _add(context, ref),
            ),
          ),
          if (state.atLimit) ...[
            const SizedBox(height: 6),
            const Text(
              'You have the most QR codes allowed ($maxQrCodes). Delete one to add another.',
              key: ValueKey('qr-limit-note'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppFont.chip, color: AppColors.muted),
            ),
          ],
        ],
      ),
    );
  }
}

/// "12 scans · 3 went to Google" and, when there is one, "last scan 2d ago".
String qrStatsLine(ReviewQr qr) {
  final base = count(qr.scans, 'scan');
  return qr.scans > 0 || qr.openedGoogle > 0 ? '$base · ${qr.openedGoogle} went to Google' : base;
}

class _QrRow extends ConsumerWidget {
  const _QrRow({required this.business, required this.qr, this.launch});

  final Business business;
  final ReviewQr qr;
  final Future<bool> Function(Uri uri)? launch;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return InkWell(
      key: ValueKey('qr-row-${qr.id}'),
      borderRadius: BorderRadius.circular(12),
      onTap: () => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => _QrSheet(business: business, qr: qr, launch: launch),
      ),
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            QrImageView(data: qrLink(business, qr.code), size: 48, padding: EdgeInsets.zero, backgroundColor: Colors.white),
            const SizedBox(width: AppSpacing.gutter),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(qr.name, style: const TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w700)),
                  Text(qrStatsLine(qr), style: const TextStyle(fontSize: AppFont.chip, color: AppColors.muted)),
                  if (qr.lastScan != null)
                    Text('last scan ${timeAgo(qr.lastScan!)}', style: const TextStyle(fontSize: AppFont.chip, color: AppColors.muted)),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
          ],
        ),
      ),
    );
  }
}

class _QrSheet extends ConsumerStatefulWidget {
  const _QrSheet({required this.business, required this.qr, this.launch});

  final Business business;
  final ReviewQr qr;
  final Future<bool> Function(Uri uri)? launch;

  @override
  ConsumerState<_QrSheet> createState() => _QrSheetState();
}

class _QrSheetState extends ConsumerState<_QrSheet> {
  bool _posterBusy = false;
  late String _name = widget.qr.name;

  String get _link => qrLink(widget.business, widget.qr.code);

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _link));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(ref, 'onb.linkCopied'))));
  }

  Future<void> _share() async {
    final messenger = ScaffoldMessenger.of(context);
    var ok = false;
    try {
      final uri = qrShareUri(widget.business, widget.qr.code);
      ok = widget.launch != null ? await widget.launch!(uri) : await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      await Clipboard.setData(ClipboardData(text: _link));
      messenger.showSnackBar(const SnackBar(content: Text('Could not open WhatsApp. Link copied instead.')));
    }
  }

  Future<void> _poster() async {
    setState(() => _posterBusy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await buildReviewPoster(widget.business, qrLink: _link, caption: _name);
      await Printing.sharePdf(bytes: bytes, filename: 'revyne-poster-${widget.qr.code}.pdf');
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(tr(ref, 'getReviews.toast.posterFailed'))));
    } finally {
      if (mounted) setState(() => _posterBusy = false);
    }
  }

  Future<void> _rename() async {
    final name = await showQrNameDialog(context, title: tr(ref, 'qr.rename.title'), confirm: tr(ref, 'common.save'), initial: _name);
    if (name == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(qrCodesRepositoryProvider).rename(widget.qr.id, name);
      ref.invalidate(reviewQrCodesProvider);
      if (mounted) setState(() => _name = name.trim());
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not rename the QR code. Please try again.')));
    }
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this QR?'),
        content: const Text('Printed copies of it will still open your review page, but scans stop being counted under this name.'),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: AppColors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr(ref, 'common.delete')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      await ref.read(qrCodesRepositoryProvider).delete(widget.qr.id);
      ref.invalidate(reviewQrCodesProvider);
      nav.pop();
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('Could not delete the QR code. Please try again.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    const buttonStyle = ButtonStyle(minimumSize: WidgetStatePropertyAll(Size(48, AppSizes.buttonHeight)));
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(_name, textAlign: TextAlign.center, style: const TextStyle(fontSize: AppFont.section, fontWeight: FontWeight.w800)),
            const SizedBox(height: AppSpacing.md),
            Center(child: QrImageView(data: _link, size: 200, backgroundColor: Colors.white)),
            const SizedBox(height: AppSpacing.sm),
            SelectableText(_link, textAlign: TextAlign.center, style: const TextStyle(fontSize: AppFont.chip, color: AppColors.muted)),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('qr-copy'),
                    style: buttonStyle,
                    onPressed: _copy,
                    icon: const Icon(Icons.link_rounded, size: 20),
                    label: Text(trWatch(ref, 'common.copyLink'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const ValueKey('qr-share'),
                    style: buttonStyle,
                    onPressed: _share,
                    icon: const Icon(Icons.share_rounded, size: 20),
                    label: const Text('Share', maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            GradientButton(label: 'Download poster', icon: Icons.download_rounded, busy: _posterBusy, onPressed: _poster),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    key: const ValueKey('qr-rename'),
                    style: buttonStyle,
                    onPressed: _rename,
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    label: Text(trWatch(ref, 'common.rename'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: TextButton.icon(
                    key: const ValueKey('qr-delete'),
                    style: buttonStyle.merge(TextButton.styleFrom(foregroundColor: AppColors.danger)),
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    label: Text(trWatch(ref, 'common.delete'), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for a QR name (1-40 characters). Returns the trimmed name, or null when cancelled.
Future<String?> showQrNameDialog(
  BuildContext context, {
  required String title,
  required String confirm,
  String initial = '',
  String? hint,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _QrNameDialog(title: title, confirm: confirm, initial: initial, hint: hint),
    );

class _QrNameDialog extends ConsumerStatefulWidget {
  const _QrNameDialog({required this.title, required this.confirm, required this.initial, this.hint});

  final String title;
  final String confirm;
  final String initial;
  final String? hint;

  @override
  ConsumerState<_QrNameDialog> createState() => _QrNameDialogState();
}

class _QrNameDialogState extends ConsumerState<_QrNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = validateQrName(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: TextField(
          key: const ValueKey('qr-name-field'),
          controller: _controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          decoration: InputDecoration(hintText: widget.hint, errorText: _error),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.pop(context),
            child: Text(trWatch(ref, 'common.cancel')),
          ),
          TextButton(
            key: const ValueKey('qr-name-confirm'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: _submit,
            child: Text(widget.confirm),
          ),
        ],
      );
}
