// Detail for one post in the Posts tab. Scheduled/failed posts can be edited and
// re-scheduled; live posts are read-only (Google has no edit action) and can be
// deleted; an idea can be reviewed or skipped ("Not this one").
// Nothing is sent without a confirm dialog.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../google_content/content_repository.dart';
import '../google_content/content_sections.dart';
import '../home/weekly_idea.dart';
import '../poster/poster_studio_screen.dart';
import 'post_cards.dart';
import 'post_data.dart';
import 'post_filters.dart';

const postCaptionLimit = 1500;

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.item});
  final PostItem item;

  /// Pushes inside the tab (the bottom tabs stay).
  static Future<void> open(BuildContext context, PostItem item) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PostDetailScreen(item: item)));

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  late final TextEditingController _text = TextEditingController(text: widget.item.text);
  DateTime? _at;
  bool _busy = false;
  PosterResult? _image; // idea detail only: the image made in the poster studio

  PostItem get item => widget.item;
  bool get _isScheduledKind => item.kind == PostItemKind.scheduled || item.kind == PostItemKind.failed;
  bool get _publishing => item.scheduledPost?.status == 'publishing';
  // Offers and events need dates we don't have here, so only plain updates can be re-scheduled.
  bool get _editable => _isScheduledKind && !_publishing && item.type == PostType.update;

  @override
  void initState() {
    super.initState();
    final d = item.date;
    if (item.kind == PostItemKind.scheduled && d != null && d.isAfter(DateTime.now())) _at = d;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<bool> _confirm(String title, String body, String yes, {String? no}) async {
    final noLabel = no ?? tr(ref, 'common.notNow');
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(noLabel)),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
        ],
      ),
    );
    return r == true;
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    final date = await pickDate(context, first: now, last: now.add(const Duration(days: 90)), initial: _at ?? now, title: 'Publish on');
    if (date == null || !mounted) return;
    final time = await pickTime(context, initial: TimeOfDay.fromDateTime(_at ?? now.add(const Duration(hours: 1))), title: 'Publish at');
    if (time == null) return;
    final at = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (at.isBefore(DateTime.now().add(const Duration(minutes: 10)))) return _toast(tr(ref, 'createPost.tenMinutes'));
    setState(() => _at = at);
  }

  /// Schedules the edited copy first, then cancels the old one, so nothing is lost.
  Future<void> _saveChanges() async {
    final text = _text.text.trim();
    if (text.isEmpty) return _toast('Write something for the post first.');
    final at = _at;
    if (at == null) return _toast('Pick when it should go out.');
    if (at.isBefore(DateTime.now().add(const Duration(minutes: 10)))) return _toast(tr(ref, 'createPost.tenMinutes'));
    final ok = await _confirm(
      item.kind == PostItemKind.failed ? 'Try this post again?' : 'Save your changes?',
      'RevYne will post it on your Google profile on ${dateTimeLabel(at)} (within 5 minutes of that time). You can cancel it until then.',
      item.kind == PostItemKind.failed ? 'Schedule again' : tr(ref, 'common.save'),
    );
    if (!ok || !mounted) return;
    final repo = ref.read(contentRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await repo.schedulePost(PostForm(type: item.type, summary: text, title: item.title ?? ''), at, mediaPath: item.mediaPath);
    } on ContentException catch (e) {
      if (mounted) setState(() => _busy = false);
      return _toast(e.message);
    } catch (_) {
      if (mounted) setState(() => _busy = false);
      return _toast("Couldn't save your changes. Nothing was changed.");
    }
    String? warning;
    try {
      await repo.cancelScheduled(item.scheduledPost!.id);
    } catch (_) {
      warning = item.kind == PostItemKind.failed
          ? 'Scheduled for ${dateTimeLabel(at)}, but the old failed entry could not be removed. You can ignore it.'
          : 'Scheduled for ${dateTimeLabel(at)}, but the earlier copy could not be cancelled, so it may post twice. Please cancel it from the Scheduled list.';
    }
    ref.invalidate(scheduledPostsProvider);
    messenger.showSnackBar(SnackBar(content: Text(warning ?? 'Saved. Scheduled for ${dateTimeLabel(at)}.')));
    nav.pop();
  }

  Future<void> _cancelPost() async {
    final ok = await _confirm('Cancel this post?', 'It will not be posted to Google.', tr(ref, 'home.nextPost.confirmAction'), no: 'Keep it');
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(contentRepositoryProvider).cancelScheduled(item.scheduledPost!.id);
    } on ContentException catch (e) {
      if (mounted) setState(() => _busy = false);
      return _toast(e.message);
    } catch (_) {
      if (mounted) setState(() => _busy = false);
      return _toast("Couldn't cancel this post. Please try again.");
    }
    ref.invalidate(scheduledPostsProvider);
    messenger.showSnackBar(const SnackBar(content: Text('Post cancelled.')));
    nav.pop();
  }

  Future<void> _retry() async {
    setState(() => _busy = true);
    await retryFailedPost(context, ref, item);
    if (!mounted) return;
    setState(() => _busy = false);
  }

  Future<void> _delete() async {
    final ok = await _confirm(tr(ref, 'posts.detail.deleteTitle'), 'It will be removed from your Google profile. This cannot be undone.', tr(ref, 'common.delete'), no: 'Keep it');
    if (!ok || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(contentRepositoryProvider).deletePost(item.gbpPost!.name);
    } on ContentException catch (e) {
      if (mounted) setState(() => _busy = false);
      return _toast(e.message);
    } catch (_) {
      if (mounted) setState(() => _busy = false);
      return _toast("Couldn't delete this post. Please try again.");
    }
    ref.invalidate(gbpPostsProvider);
    messenger.showSnackBar(SnackBar(content: Text(tr(ref, 'posts.detail.toast.deleted'))));
    nav.pop();
  }

  /// Opens the poster studio with the idea topic as the headline. Only keeps the image; nothing is sent from here.
  Future<void> _makeImage() async {
    final r = await ref.read(posterStudioLauncherProvider)(context, initialHeadline: item.idea!.topic);
    if (r != null && mounted) setState(() => _image = r);
  }

  Future<void> _reviewIdea() async {
    final s = item.idea!;
    final repo = ref.read(weeklyIdeaRepositoryProvider);
    final nav = Navigator.of(context);
    await startNewPost(
      context,
      ref,
      initialBrief: s.topic,
      initialText: s.summary,
      initialPhoto: _image,
      afterSent: () async {
        try {
          await repo.markUsed(s.id);
        } catch (_) {}
        ref.invalidate(weeklyIdeaProvider);
        ref.invalidate(postIdeasProvider);
      },
    );
    if (mounted && nav.canPop()) nav.pop();
  }

  Future<void> _skipIdea() async {
    final s = item.idea!;
    final nav = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(weeklyIdeaRepositoryProvider).dismiss(s.id);
    } catch (_) {
      if (mounted) setState(() => _busy = false);
      return _toast("Couldn't skip this idea. Please try again.");
    }
    ref.invalidate(weeklyIdeaProvider);
    ref.invalidate(postIdeasProvider);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final status = statusLineFor(item);
    final statusText = status.key == null ? status.text : trWatch(ref, status.key!, args: status.args);
    final bar = _bottomBar(status, statusText);
    return Scaffold(
      appBar: AppBar(title: Text(item.kind == PostItemKind.idea ? 'Idea' : trWatch(ref, 'posts.detail.label'))),
      bottomNavigationBar: bar,
      body: SafeArea(
        child: ListView(
          // Extra bottom room so nothing hides behind the sticky bar.
          padding: EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, bar == null ? AppSpacing.md : AppSpacing.xl),
          children: [
            Text(statusText, style: TextStyle(color: toneColor(status.tone), fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
            if (item.kind == PostItemKind.failed && (item.error ?? '').isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(item.error!, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
            ],
            const SizedBox(height: AppSpacing.md),
            if ((item.photoUrl ?? '').isNotEmpty) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: Image.network(
                  item.photoUrl!,
                  width: double.infinity,
                  fit: BoxFit.fitWidth,
                  errorBuilder: (_, _, _) => const SizedBox(height: 120, child: Center(child: IconTile(Icons.image_not_supported_outlined, size: 56))),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (item.kind != PostItemKind.idea) ...[
              Text('Type: ${trWatch(ref, item.type.key)}', style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w600)),
              if ((item.title ?? '').isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(item.title!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
              ],
              const SizedBox(height: AppSpacing.sm),
            ],
            if (item.kind == PostItemKind.idea) ..._ideaBody() else if (_editable) ..._editBody() else ..._readOnlyBody(),
          ],
        ),
      ),
    );
  }

  /// Sticky bar with the one primary action; null when the post has none.
  Widget? _bottomBar(StatusLine status, String statusText) {
    String? label;
    VoidCallback? onTap;
    var busy = false;
    if (item.kind == PostItemKind.idea) {
      if (item.idea?.status == 'new') {
        label = trWatch(ref, 'idea.reviewPost');
        onTap = _busy ? null : _reviewIdea;
      }
    } else if (item.kind == PostItemKind.failed && !_publishing) {
      label = trWatch(ref, 'common.retry');
      onTap = _busy ? null : _retry;
    } else if (_editable && item.kind == PostItemKind.scheduled) {
      label = trWatch(ref, 'account.settings.saveChanges');
      busy = _busy;
      onTap = _saveChanges;
    }
    if (label == null) return null;
    return Material(
      color: AppColors.surface,
      child: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.line))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
            child: Row(children: [
              Expanded(
                child: Text(
                  statusText,
                  key: const ValueKey('post-bar-status'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: toneColor(status.tone), fontWeight: FontWeight.w800, fontSize: AppFont.chip),
                ),
              ),
              const SizedBox(width: AppSpacing.gutter),
              ConstrainedBox(
                key: const ValueKey('post-bar-button'),
                constraints: const BoxConstraints(minWidth: 140),
                child: IntrinsicWidth(child: GradientButton(label: label, busy: busy, onPressed: onTap)),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  List<Widget> _ideaBody() {
    final s = item.idea!;
    return [
      Text(s.topic, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section)),
      const SizedBox(height: 6),
      Text(s.summary, style: const TextStyle(fontSize: AppFont.cardTitle, height: 1.4)),
      if (s.imageHint.isNotEmpty) ...[
        const SizedBox(height: 10),
        Text(trWatch(ref, 'idea.photoIdea', args: {'hint': s.imageHint}), style: const TextStyle(color: AppColors.muted)),
      ],
      const SizedBox(height: 10),
      Text(trWatch(ref, 'idea.note'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
      if (s.status == 'new') ...[
        const SizedBox(height: AppSpacing.md),
        if (_image != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: AspectRatio(aspectRatio: 1, child: Image.memory(_image!.bytes, key: const ValueKey('idea-image'), width: double.infinity, fit: BoxFit.contain)), // the poster is square: show all of it
          ),
          const SizedBox(height: 6),
          const Text('This image goes into your post when you press Review & post. You can still change it there.', style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
          const SizedBox(height: AppSpacing.sm),
        ],
        OutlinedButton.icon(
          onPressed: _busy ? null : _makeImage,
          icon: const Icon(Icons.image_outlined, size: 18),
          label: Text(_image == null ? trWatch(ref, 'poster.title') : 'Change the image'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _busy ? null : _skipIdea, child: const Text('Not this one')),
      ],
    ];
  }

  List<Widget> _readOnlyBody() {
    return [
      Text(item.text.isEmpty ? 'No caption' : item.text, style: const TextStyle(fontSize: AppFont.cardTitle, height: 1.4)),
      const SizedBox(height: AppSpacing.md),
      if (_isScheduledKind && !_publishing && item.type != PostType.update)
        const Padding(
          padding: EdgeInsets.only(bottom: AppSpacing.sm),
          child: Text("Offers and events can't be edited here. Cancel this one and create a new post.", style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
        ),
      if (_isScheduledKind && !_publishing) ...[
        OutlinedButton(onPressed: _busy ? null : _cancelPost, child: const Text('Cancel this post')),
      ],
      if (_publishing) const Text('This post is being sent to Google right now.', style: TextStyle(color: AppColors.muted)),
      if (item.kind == PostItemKind.posted || item.kind == PostItemKind.rejected) ...[
        if ((item.searchUrl ?? '').isNotEmpty)
          OutlinedButton.icon(
            onPressed: () => launchUrl(Uri.parse(item.searchUrl!), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.open_in_new_rounded, size: 18),
            label: Text(trWatch(ref, 'google.openInGoogle')),
          ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _busy ? null : _delete,
          style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('Delete post'),
        ),
      ],
    ];
  }

  List<Widget> _editBody() {
    final failed = item.kind == PostItemKind.failed;
    return [
      TextField(
        controller: _text,
        maxLines: 8,
        minLines: 4,
        maxLength: postCaptionLimit,
        decoration: const InputDecoration(labelText: 'Caption'),
      ),
      const SizedBox(height: AppSpacing.sm),
      AppCard(
        padding: const EdgeInsets.all(14),
        onTap: _busy ? null : _pickSchedule,
        child: Row(children: [
          const IconTile(Icons.schedule_rounded, size: 40),
          const SizedBox(width: AppSpacing.gutter),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Publish', style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
              Text(_at == null ? 'Pick a date and time' : dateTimeLabel(_at!), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ]),
      ),
      const SizedBox(height: AppSpacing.md),
      if (failed) ...[
        OutlinedButton(onPressed: _busy ? null : _saveChanges, child: Text(trWatch(ref, 'account.settings.saveChanges'))),
        const SizedBox(height: 8),
      ],
      OutlinedButton(onPressed: _busy ? null : _cancelPost, child: const Text('Cancel this post')),
    ];
  }
}
