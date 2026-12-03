// Poster studio: builds a 1080 x 1080 image on the phone and hands it back to Create Post.
// It never posts or uploads anything; the owner still reviews and confirms in Create Post.
import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/config/env.dart';
import '../../core/format.dart';
import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../business/business_repository.dart';
import 'poster_renderer.dart';
import 'poster_templates.dart';

typedef PosterRender = Future<Uint8List> Function(PosterSpec spec, {ui.Image? logo, ui.Image? photo});
typedef PosterPick = Future<Uint8List?> Function();

Future<Uint8List?> _pickFromGallery() async {
  final f = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 2048, maxHeight: 2048, imageQuality: 90);
  return f?.readAsBytes();
}

typedef PosterResult = ({Uint8List bytes, bool png});

/// How screens open the studio. A provider so tests can stand in a fake; the app uses [PosterStudioScreen.open].
typedef PosterStudioLauncher = Future<PosterResult?> Function(BuildContext context, {String initialHeadline});

final posterStudioLauncherProvider = Provider<PosterStudioLauncher>((ref) => PosterStudioScreen.open);

/// Longest headline the studio takes (same as the web).
const posterHeadlineMax = 120;

class PosterStudioScreen extends ConsumerStatefulWidget {
  const PosterStudioScreen({super.key, this.render = renderPoster, this.pickImage = _pickFromGallery, this.initialHeadline = ''});

  /// Swappable so tests need no text engine; the app always uses [renderPoster] (PNG, or JPEG if the PNG is over 5 MB).
  final PosterRender render;
  final PosterPick pickImage;

  /// Prefills the headline (e.g. an idea's topic). The owner can change or clear it.
  final String initialHeadline;

  /// Opens the studio inside the current navigator (bottom tabs stay visible). Resolves to the finished image,
  /// or null when closed without using it.
  static Future<PosterResult?> open(BuildContext context, {String initialHeadline = ''}) =>
      Navigator.of(context).push<PosterResult>(MaterialPageRoute(builder: (_) => PosterStudioScreen(initialHeadline: initialHeadline)));

  @override
  ConsumerState<PosterStudioScreen> createState() => _PosterStudioScreenState();
}

class _PosterStudioScreenState extends ConsumerState<PosterStudioScreen> {
  final _name = TextEditingController();
  final _headline = TextEditingController();
  PosterStyle _style = PosterStyle.classic;
  bool _showQr = true;
  bool _showPhone = false; // off by default; the owner opts in
  bool _prefilled = false;
  bool _prefilling = false;
  ui.Image? _logo;
  ui.Image? _photo;
  Uint8List? _out;
  bool _busy = true;
  String? _err;
  Timer? _debounce;
  int _turn = 0;
  int _renders = 0; // renders still using _logo/_photo
  final _retired = <ui.Image>[]; // replaced or removed images a render may still hold

  @override
  void initState() {
    super.initState();
    final h = widget.initialHeadline.trim();
    _headline.text = h.length > posterHeadlineMax ? h.substring(0, posterHeadlineMax) : h;
    for (final c in [_name, _headline]) {
      c.addListener(_schedule);
    }
    _debounce = Timer(const Duration(milliseconds: 250), _renderNow);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _turn++;
    for (final c in [_name, _headline]) {
      c.dispose();
    }
    _retire(_logo);
    _retire(_photo);
    _logo = null;
    _photo = null;
    super.dispose();
  }

  /// Disposes [img] now, or once the running render is done with it.
  void _retire(ui.Image? img) {
    if (img == null) return;
    if (_renders > 0) {
      _retired.add(img);
    } else {
      img.dispose();
    }
  }

  void _flushRetired() {
    if (_renders > 0) return;
    for (final i in _retired) {
      i.dispose();
    }
    _retired.clear();
  }

  String get _city => ref.read(myBusinessProvider).value?.city?.trim() ?? '';
  String get _slug => ref.read(myBusinessProvider).value?.publicSlug ?? '';

  /// The business phone from the profile; the switch is offered only when there is one.
  String get _bizPhone => ref.read(myBusinessProvider).value?.phone?.trim() ?? '';

  PosterSpec get _spec => PosterSpec(
        style: _style,
        name: _name.text,
        city: _city,
        headline: _headline.text,
        phone: _showPhone ? _bizPhone : '',
        link: _showQr && _slug.isNotEmpty ? Env.reviewLink(_slug) : '',
        hasLogo: _logo != null,
        hasPhoto: _photo != null,
      ).trimmed();

  void _schedule() {
    if (_prefilling) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), _renderNow);
    if (!_busy && mounted) setState(() => _busy = true);
  }

  Future<void> _renderNow() async {
    final mine = ++_turn;
    _renders++;
    try {
      final bytes = await widget.render(_spec, logo: _logo, photo: _photo);
      if (!mounted || mine != _turn) return;
      setState(() {
        _out = bytes;
        _err = null;
        _busy = false;
      });
    } catch (e) {
      if (!mounted || mine != _turn) return;
      setState(() {
        _err = e is PosterSizeException ? e.message : 'Could not make the image. Try a different photo or style.';
        _busy = false;
      });
    } finally {
      _renders--;
      _flushRetired();
    }
  }

  Future<void> _pick({required bool logo}) async {
    try {
      final bytes = await widget.pickImage();
      if (bytes == null) return;
      final img = await decodePosterImage(bytes);
      if (!mounted) return img.dispose();
      setState(() {
        if (logo) {
          _retire(_logo);
          _logo = img;
        } else {
          _retire(_photo);
          _photo = img;
        }
      });
      _schedule();
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(ref, 'poster.readFailed'))));
    }
  }

  void _removeImage({required bool logo}) {
    setState(() {
      if (logo) {
        _retire(_logo);
        _logo = null;
      } else {
        _retire(_photo);
        _photo = null;
      }
    });
    _schedule();
  }

  @override
  Widget build(BuildContext context) {
    // Prefill once from the business: name, phone (still off) and the review link.
    final b = ref.watch(myBusinessProvider).value;
    if (b != null && !_prefilled) {
      _prefilled = true;
      _prefilling = true; // text listeners must not setState during build
      _name.text = b.name;
      _prefilling = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _schedule();
      });
    }
    final needsPhoto = _style.needsPhoto && _photo == null;
    final canUse = _out != null && !_busy && _err == null;

    return Scaffold(
      appBar: AppBar(title: Text(trWatch(ref, 'poster.title'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl),
        children: [
          Text(
            trWatch(ref, 'poster.intro'),
            style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body),
          ),
          const SizedBox(height: AppSpacing.md),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  child: Stack(fit: StackFit.expand, children: [
                    ColoredBox(color: AppColors.violet50),
                    if (_out != null)
                      Opacity(
                        opacity: _busy ? 0.5 : 1,
                        child: Image.memory(_out!, key: const ValueKey('poster-preview'), fit: BoxFit.cover, gaplessPlayback: true, semanticLabel: trWatch(ref, 'poster.previewAlt'), errorBuilder: (_, _, _) => const SizedBox()),
                      ),
                    if (_busy) const Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2.6))),
                  ]),
                ),
              ),
            ),
          ),
          if (_err != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(_err!, style: const TextStyle(color: AppColors.danger, fontSize: AppFont.body)),
          ],
          const SizedBox(height: AppSpacing.md),
          const SectionHeader(title: 'Style'),
          const SizedBox(height: AppSpacing.sm),
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
            for (final s in PosterStyle.values)
              SelectChip(
                label: trWatch(ref, s.key),
                selected: _style == s,
                onTap: () {
                  setState(() => _style = s);
                  _schedule();
                },
              ),
          ]),
          if (needsPhoto)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(trWatch(ref, 'poster.needsPhoto'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
            ),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(title: 'Your words'),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: _name, maxLength: 80, decoration: const InputDecoration(labelText: 'Business name')),
              TextField(controller: _headline, maxLength: 120, maxLines: 2, minLines: 1, decoration: const InputDecoration(labelText: 'Headline (optional)', hintText: 'In your own words')),
            ]),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
            OutlinedButton.icon(
              onPressed: () => _pick(logo: true),
              icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
              label: Text(trWatch(ref, _logo == null ? 'poster.addLogo' : 'poster.changeLogo')),
            ),
            if (_logo != null) TextButton(onPressed: () => _removeImage(logo: true), child: Text(trWatch(ref, 'poster.removeLogo'))),
            OutlinedButton.icon(
              onPressed: () => _pick(logo: false),
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              label: Text(trWatch(ref, _photo == null ? 'poster.addPhoto' : 'poster.changePhoto')),
            ),
            if (_photo != null) TextButton(onPressed: () => _removeImage(logo: false), child: Text(trWatch(ref, 'poster.removePhoto'))),
          ]),
          const SizedBox(height: AppSpacing.sm),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(trWatch(ref, 'poster.showQr')),
            value: _showQr,
            onChanged: (v) {
              setState(() => _showQr = v);
              _schedule();
            },
          ),
          // Like the web: the switch exists only if the business has a phone number (off until the owner opts in).
          if (b != null && (b.phone ?? '').trim().isNotEmpty)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(trWatch(ref, 'poster.showPhone')),
              value: _showPhone,
              onChanged: (v) {
                setState(() => _showPhone = v);
                _schedule();
              },
            ),
          const SizedBox(height: AppSpacing.md),
          GradientButton(
            label: trWatch(ref, 'poster.use'),
            icon: Icons.check_rounded,
            onPressed: canUse ? () => Navigator.of(context).pop<PosterResult>((bytes: _out!, png: isPngBytes(_out!))) : null,
          ),
          const SizedBox(height: AppSpacing.sm),
          Center(child: Text(_summary(), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip), textAlign: TextAlign.center)),
        ],
      ),
    );
  }

  /// A plain line saying what is on the image, so nothing on it is a surprise.
  String _summary() {
    final spec = _spec;
    final parts = <String>[
      if (spec.name.isNotEmpty) 'name',
      if (spec.city.isNotEmpty) 'city',
      if (spec.headline.isNotEmpty) 'headline',
      if (spec.link.isNotEmpty) 'review QR',
      if (spec.phone.isNotEmpty) 'phone number',
      if (_logo != null) 'logo',
      if (_photo != null && _style == PosterStyle.photo) 'photo',
    ];
    return 'On the image: ${parts.isEmpty ? 'nothing yet' : parts.join(', ')} (${count(parts.length, 'item')}). The post is only sent from the post screen, after you confirm.';
  }
}
