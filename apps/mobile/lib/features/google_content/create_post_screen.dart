import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/pickers.dart';
import '../../core/widgets/ui.dart';
import '../account/posting_time.dart';
import '../business/business_repository.dart';
import '../poster/poster_studio_screen.dart';
import 'content_i18n.dart';
import 'content_repository.dart';

/// Picks a photo from camera or gallery, sized for Google (≤2048px, JPEG).
Future<({Uint8List bytes, bool png})?> pickPhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    useRootNavigator: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: Text(trCtx(context, 'photos.camera')), onTap: () => Navigator.pop(context, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: Text(trCtx(context, 'photos.gallery')), onTap: () => Navigator.pop(context, ImageSource.gallery)),
        ]),
      ),
    ),
  );
  if (source == null) return null;
  final file = await ImagePicker().pickImage(source: source, maxWidth: 2048, maxHeight: 2048, imageQuality: 85);
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  return (bytes: bytes, png: file.name.toLowerCase().endsWith('.png'));
}

class CreatePostScreen extends ConsumerStatefulWidget {
  const CreatePostScreen({super.key, this.initialBrief, this.initialText, this.afterSent, this.initialPhoto});

  /// An image already made (e.g. in the poster studio from an idea). Shown as the chosen photo;
  /// the owner can still remove or replace it. Nothing is sent until they confirm.
  final ({Uint8List bytes, bool png})? initialPhoto;

  /// Prefills the "what to share" line only (e.g. a keyword). Never fills the post text.
  final String? initialBrief;

  /// Prefills the post text (e.g. this week's idea). The owner still edits and confirms it.
  final String? initialText;

  /// Runs after a post or schedule went through. Best effort: a failure here never fails the post.
  final Future<void> Function()? afterSent;

  /// Resolves to 'posted', 'scheduled', or null when closed without sending.
  static Future<String?> open(BuildContext context, {String? initialBrief, String? initialText, Future<void> Function()? afterSent, ({Uint8List bytes, bool png})? initialPhoto}) =>
      Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => CreatePostScreen(initialBrief: initialBrief, initialText: initialText, afterSent: afterSent, initialPhoto: initialPhoto),
      ));

  @override
  ConsumerState<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends ConsumerState<CreatePostScreen> {
  final _form = PostForm();
  final _brief = TextEditingController();
  final _text = TextEditingController();
  final _title = TextEditingController();
  final _coupon = TextEditingController();
  final _terms = TextEditingController();
  final _link = TextEditingController();
  ({Uint8List bytes, bool png})? _photo;
  bool _drafting = false;
  bool _posting = false;
  DateTime? _scheduleAt; // null → post now

  @override
  void initState() {
    super.initState();
    _photo = widget.initialPhoto;
    final brief = widget.initialBrief;
    if (brief != null) _brief.text = brief.length > 600 ? brief.substring(0, 600) : brief;
    final text = widget.initialText;
    if (text != null) _text.text = text;
  }

  Future<void> _pickSchedule() async {
    final now = DateTime.now();
    // The owner's preferred posting time (Preferences) is the suggestion, never forced.
    final slot = ref.read(postingTimeSlotProvider);
    final suggested = slot == null ? null : defaultScheduleTime(slot, now);
    final date = await pickDate(context, first: now, last: now.add(const Duration(days: 90)), initial: _scheduleAt ?? suggested ?? now, title: 'Publish on');
    if (date == null || !mounted) return;
    final time = await pickTime(context, initial: TimeOfDay.fromDateTime(_scheduleAt ?? suggested ?? now.add(const Duration(hours: 1))), title: 'Publish at');
    if (time == null) return;
    final at = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    if (at.isBefore(DateTime.now().add(const Duration(minutes: 10)))) return _toast(tr(ref, 'createPost.tenMinutes'));
    setState(() => _scheduleAt = at);
  }

  String _when(DateTime d) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '${days[d.weekday - 1]} ${d.day} ${months[d.month - 1]}, $h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
  }

  @override
  void dispose() {
    for (final c in [_brief, _text, _title, _coupon, _terms, _link]) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _draft() async {
    if (_brief.text.trim().isEmpty) return _toast(tr(ref, 'createPost.toast.needBrief'));
    setState(() => _drafting = true);
    try {
      _text.text = await ref.read(contentRepositoryProvider).draftPost(_form.type, _brief.text, title: _title.text.trim());
      setState(() {});
    } on ContentException catch (e) {
      _toast(e.message);
    } finally {
      if (mounted) setState(() => _drafting = false);
    }
  }

  Future<void> _pickDate({required bool start}) async {
    final now = DateTime.now();
    final first = start ? now : (_form.startDate ?? now);
    final picked = await pickDate(
      context,
      first: DateTime(first.year, first.month, first.day),
      last: now.add(const Duration(days: 365)),
      initial: (start ? _form.startDate : _form.endDate) ?? first,
      title: start ? 'Starts on' : 'Ends on',
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _form.startDate = picked;
        if (_form.endDate != null && _form.endDate!.isBefore(picked)) _form.endDate = picked;
      } else {
        _form.endDate = picked;
      }
    });
  }

  Future<void> _post() async {
    _form
      ..summary = _text.text
      ..title = _title.text
      ..couponCode = _coupon.text
      ..terms = _terms.text
      ..buttonUrl = _link.text;
    if (_form.summary.trim().isEmpty) return _toast(tr(ref, 'createPost.toast.needText'));
    final at = _scheduleAt;
    final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(tr(ref, at == null ? 'createPost.confirmPost.title' : 'createPost.confirmSchedule.title')),
            content: Text(at == null
                ? tr(ref, 'createPost.confirmPost.body')
                : 'RevYne will post it on your Google profile on ${_when(at)} (within 5 minutes of that time). You can cancel it until then.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(ref, 'common.cancel'))),
              TextButton(onPressed: () => Navigator.pop(context, true), child: Text(tr(ref, at == null ? 'createPost.confirmPost.action' : 'createPost.schedule'))),
            ],
          ),
        ) ??
        false;
    if (!ok || !mounted) return;
    setState(() => _posting = true);
    try {
      final repo = ref.read(contentRepositoryProvider);
      String? path;
      if (_photo != null) {
        final business = await ref.read(myBusinessProvider.future);
        path = await repo.upload(business!.id, _photo!.bytes, png: _photo!.png);
      }
      if (at == null) {
        await repo.createPost(_form, mediaPath: path);
        ref.invalidate(gbpPostsProvider);
      } else {
        await repo.schedulePost(_form, at, mediaPath: path);
        ref.invalidate(scheduledPostsProvider);
      }
      try {
        await widget.afterSent?.call();
      } catch (_) {
        // The post already went through; never fail it over a follow-up.
      }
      if (!mounted) return;
      Navigator.of(context).pop(at == null ? 'posted' : 'scheduled');
    } on ContentException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast(tr(ref, 'reviews.toast.postFailed'));
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  String _date(DateTime? d) => d == null ? tr(ref, 'createPost.pickDate') : '${d.day}/${d.month}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final t = _form.type;
    return Scaffold(
      appBar: AppBar(title: Text(trWatch(ref, 'createPost.appBar'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl + AppSpacing.lg),
        children: [
          Wrap(spacing: AppSpacing.sm, children: [
            for (final type in PostType.values) SelectChip(label: trWatch(ref, type.key), selected: t == type, onTap: () => setState(() => _form.type = type)),
          ]),
          const SizedBox(height: 6),
          Text(
            switch (t) {
              PostType.update => trWatch(ref, 'createPost.hint.STANDARD'),
              PostType.offer => trWatch(ref, 'createPost.hint.OFFER'),
              PostType.event => trWatch(ref, 'createPost.hint.EVENT'),
            },
            style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body),
          ),
          if (t != PostType.update) ...[
            const SizedBox(height: AppSpacing.md),
            TextField(controller: _title, maxLength: 58, decoration: InputDecoration(hintText: trWatch(ref, t == PostType.offer ? 'createPost.offerTitle' : 'createPost.eventTitle'))),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: () => _pickDate(start: true), icon: const Icon(Icons.event_rounded, size: 18), label: Text(trWatch(ref, 'createPost.from', args: {'date': _date(_form.startDate)})))),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: OutlinedButton.icon(onPressed: () => _pickDate(start: false), icon: const Icon(Icons.event_rounded, size: 18), label: Text(trWatch(ref, 'createPost.to', args: {'date': _date(_form.endDate)})))),
            ]),
          ],
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: trWatch(ref, 'createPost.writeAi')),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _brief,
            maxLines: 2,
            maxLength: 600,
            decoration: InputDecoration(hintText: trWatch(ref, 'createPost.briefPlaceholder')),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _drafting ? null : _draft,
              icon: _drafting
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.auto_awesome_rounded, size: 18),
              label: Text(trWatch(ref, _text.text.isEmpty ? 'createPost.writeWithAi' : 'createPost.rewriteAi')),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SectionHeader(title: trWatch(ref, 'createPost.postText')),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _text,
            minLines: 4,
            maxLines: 12,
            maxLength: 1500,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: trWatch(ref, 'createPost.textPlaceholder')),
          ),
          const SizedBox(height: AppSpacing.md),
          SectionHeader(title: trWatch(ref, 'createPost.photo')),
          const SizedBox(height: AppSpacing.sm),
          if (_photo == null)
            OutlinedButton.icon(
              onPressed: () async {
                final p = await pickPhoto(context);
                if (p != null) setState(() => _photo = p);
              },
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(trWatch(ref, 'createPost.addPhoto')),
            )
          else
            Stack(children: [
              ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.memory(_photo!.bytes, height: 200, width: double.infinity, fit: BoxFit.cover)),
              Positioned(
                top: 8,
                right: 8,
                child: IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Colors.black54),
                  onPressed: () => setState(() => _photo = null),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
            ]),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final p = await PosterStudioScreen.open(context);
                if (p != null && mounted) setState(() => _photo = p);
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Make a poster'),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (t == PostType.offer) ...[
            SectionHeader(title: trWatch(ref, 'createPost.offerDetails')),
            const SizedBox(height: AppSpacing.sm),
            TextField(controller: _coupon, maxLength: 58, decoration: InputDecoration(hintText: trWatch(ref, 'createPost.coupon'))),
            TextField(controller: _terms, maxLines: 3, maxLength: 500, decoration: InputDecoration(hintText: trWatch(ref, 'createPost.terms'))),
          ] else ...[
            SectionHeader(title: trWatch(ref, 'createPost.button')),
            const SizedBox(height: AppSpacing.sm),
            Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
              for (final b in PostButton.values) SelectChip(label: trWatch(ref, b.key), selected: _form.button == b, onTap: () => setState(() => _form.button = b)),
            ]),
            if (_form.button.needsLink) ...[
              const SizedBox(height: AppSpacing.sm),
              TextField(controller: _link, keyboardType: TextInputType.url, decoration: InputDecoration(hintText: trWatch(ref, 'createPost.linkPlaceholder'), prefixIcon: const Icon(Icons.link_rounded))),
            ],
          ],
          const SizedBox(height: AppSpacing.lg),
          SectionHeader(title: trWatch(ref, 'createPost.when')),
          const SizedBox(height: AppSpacing.sm),
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
            SelectChip(label: trWatch(ref, 'createPost.postNow'), selected: _scheduleAt == null, onTap: () => setState(() => _scheduleAt = null)),
            SelectChip(label: _scheduleAt == null ? trWatch(ref, 'createPost.schedule') : _when(_scheduleAt!), selected: _scheduleAt != null, onTap: _pickSchedule),
          ]),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        key: const ValueKey('create-post-bar'),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.outline)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.sm),
            child: GradientButton(
              label: trWatch(ref, _scheduleAt == null ? 'createPost.postOnGoogle' : 'createPost.schedulePost'),
              icon: _scheduleAt == null ? Icons.send_rounded : Icons.schedule_send_rounded,
              busy: _posting,
              onPressed: _posting ? null : _post,
            ),
          ),
        ),
      ),
    );
  }
}
