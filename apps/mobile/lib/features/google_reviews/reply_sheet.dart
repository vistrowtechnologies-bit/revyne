import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../business/business_repository.dart';
import '../templates/reply_templates.dart';
import 'google_reviews_repository.dart';

/// Reply to one Google review. AI only drafts; the owner edits, then confirms
/// before anything is posted publicly. Pops `true` when Google changed.
class ReplySheet extends ConsumerStatefulWidget {
  const ReplySheet({super.key, required this.review});

  final GoogleReview review;

  static Future<bool?> show(BuildContext context, GoogleReview review) =>
      showModalBottomSheet<bool>(
        context: context,
        useRootNavigator: true,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        builder: (_) => ReplySheet(review: review),
      );

  @override
  ConsumerState<ReplySheet> createState() => _ReplySheetState();
}

class _ReplySheetState extends ConsumerState<ReplySheet> {
  late final _text = TextEditingController(text: widget.review.reply ?? '');
  bool _drafting = false;
  bool _posting = false;
  bool _showOriginal = false;

  GoogleReviewsRepository get _repo =>
      ref.read(googleReviewsRepositoryProvider);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _toast(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  Future<void> _draft() async {
    setState(() => _drafting = true);
    try {
      _text.text = await _repo.draft(widget.review.id);
    } on GoogleReviewsException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast(tr(ref, 'reviews.toast.draftFailed'));
    } finally {
      if (mounted) setState(() => _drafting = false);
    }
  }

  Future<bool> _confirm(
    String title,
    String body,
    String action, {
    bool danger = false,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr(ref, 'common.cancel')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, true),
              style: danger
                  ? TextButton.styleFrom(foregroundColor: AppColors.danger)
                  : null,
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _post() async {
    final comment = _text.text.trim();
    if (comment.isEmpty) return _toast('Write a reply first.');
    final ok = await _confirm(
      tr(ref, 'reviews.confirmPost.title'),
      tr(ref, 'reviews.confirmPost.body'),
      tr(ref, 'reviews.confirmPost.action'),
    );
    if (!ok || !mounted) return;
    setState(() => _posting = true);
    try {
      await _repo.reply(widget.review.id, comment);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      _toast(tr(ref, 'reviews.toast.posted'));
    } on GoogleReviewsException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast(tr(ref, 'reviews.toast.postFailed'));
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _delete() async {
    final ok = await _confirm(
      tr(ref, 'reviews.confirmDelete.title'),
      tr(ref, 'reviews.confirmDelete.body'),
      tr(ref, 'common.delete'),
      danger: true,
    );
    if (!ok || !mounted) return;
    setState(() => _posting = true);
    try {
      await _repo.deleteReply(widget.review.id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
      _toast(tr(ref, 'reviews.toast.deleted'));
    } on GoogleReviewsException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast(tr(ref, 'common.toast.deleteFailed'));
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.review;
    final translated = r.displayComment != r.comment.trim();
    final busy = _drafting || _posting;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    12,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppColors.line,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          InitialsAvatar(r.reviewer),
                          const SizedBox(width: AppSpacing.gutter),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  r.reviewer ?? trWatch(ref, 'common.googleUser'),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: AppFont.cardTitle,
                                  ),
                                ),
                                Text(
                                  timeAgo(r.createdAt),
                                  style: const TextStyle(
                                    color: AppColors.muted,
                                    fontSize: AppFont.chip,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (r.rating > 0) Stars(r.rating, size: 18),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.gutter),
                      Text(
                        r.comment.trim().isEmpty
                            ? trWatch(ref, 'common.ratingOnly')
                            : (_showOriginal
                                  ? r.comment.trim()
                                  : r.displayComment),
                        style: TextStyle(
                          fontSize: AppFont.cardTitle,
                          height: 1.5,
                          color: r.comment.trim().isEmpty
                              ? AppColors.muted
                              : AppColors.ink,
                        ),
                      ),
                      if (translated)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: () =>
                                setState(() => _showOriginal = !_showOriginal),
                            child: Text(
                              _showOriginal
                                  ? trWatch(ref, 'reviews.showTranslation')
                                  : trWatch(ref, 'reviews.showOriginal'),
                            ),
                          ),
                        ),
                      const SizedBox(height: AppSpacing.md),
                      Row(
                        children: [
                          Expanded(
                            child: SectionHeader(title: trWatch(ref, 'reviews.yourReply')),
                          ),
                          TextButton.icon(
                            onPressed: busy ? null : _draft,
                            icon: _drafting
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(
                                    Icons.auto_awesome_rounded,
                                    size: 18,
                                  ),
                            label: Text(
                              _text.text.isEmpty
                                  ? trWatch(ref, 'reviews.draftWithAi')
                                  : trWatch(ref, 'reviews.newDraft'),
                            ),
                          ),
                        ],
                      ),
                      TemplateChips(
                        currentText: _text.text,
                        onPick: (t) async {
                          final business =
                              (await ref.read(
                                myBusinessProvider.future,
                              ))?.name ??
                              '';
                          _text.text = fillTemplate(
                            t.body,
                            reviewer: r.reviewer,
                            business: business,
                          );
                          setState(() {});
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextField(
                        controller: _text,
                        minLines: 4,
                        maxLines: 10,
                        maxLength: 1500,
                        enabled: !_posting,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: trWatch(ref, 'reviews.placeholder'),
                        ),
                      ),
                      Text(
                        trWatch(ref, 'reviews.checkDraft'),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: AppFont.chip,
                        ),
                      ),
                      if (!r.needsReply) ...[
                        const SizedBox(height: AppSpacing.sm),
                        TextButton(
                          onPressed: busy ? null : _delete,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.danger,
                          ),
                          child: Text(trWatch(ref, 'reviews.deleteReply')),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.line)),
                ),
                child: GradientButton(
                  label: trWatch(ref, r.needsReply ? 'reviews.postReply' : 'reviews.updateReply'),
                  icon: Icons.send_rounded,
                  busy: _posting,
                  onPressed: busy || _text.text.trim().isEmpty ? null : _post,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
