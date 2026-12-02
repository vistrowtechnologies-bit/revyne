// "Add photo" flow: sheet (What to upload? / Gallery / Camera) -> pick -> upload checks -> category -> upload.
// Nothing is sent unless the owner picked the photo and tapped "Add to Google".
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../business/business_repository.dart';
import '../google_content/content_repository.dart';
import '../google_content/photo_guide_sheet.dart';
import '../google_content/photo_screens.dart';
import '../google_profile/profile_repository.dart';
import 'photo_categories.dart';
import 'photo_providers.dart';

enum AddPhotoAction { guide, gallery, camera }

const _sheetShape = RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28)));

/// The three rows. Returns the row tapped, or null.
Future<AddPhotoAction?> showAddPhotoSheet(BuildContext context) => showModalBottomSheet<AddPhotoAction>(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.white,
      shape: _sheetShape,
      builder: (context) => const AddPhotoSheet(),
    );

class AddPhotoSheet extends ConsumerWidget {
  const AddPhotoSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(leading: const Icon(Icons.lightbulb_outline_rounded), title: Text(trWatch(ref, 'photos.guideButton')), onTap: () => Navigator.pop(context, AddPhotoAction.guide)),
            ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Gallery'), onTap: () => Navigator.pop(context, AddPhotoAction.gallery)),
            ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Camera'), onTap: () => Navigator.pop(context, AddPhotoAction.camera)),
          ]),
        ),
      );
}

/// Category picker for a picked photo: only the seven categories the backend accepts.
/// [preselected] is highlighted but the owner still taps "Add to Google".
Future<PhotoTab?> chooseUploadCategory(BuildContext context, Uint8List bytes, {PhotoTab? preselected}) => showModalBottomSheet<PhotoTab>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: _sheetShape,
      builder: (_) => UploadCategorySheet(bytes: bytes, preselected: preselected),
    );

class UploadCategorySheet extends ConsumerStatefulWidget {
  const UploadCategorySheet({super.key, this.bytes, this.preselected});
  final Uint8List? bytes;
  final PhotoTab? preselected;

  @override
  ConsumerState<UploadCategorySheet> createState() => _UploadCategorySheetState();
}

class _UploadCategorySheetState extends ConsumerState<UploadCategorySheet> {
  PhotoTab? _chosen;

  @override
  void initState() {
    super.initState();
    final p = widget.preselected;
    _chosen = p != null && p.uploadCategory != null ? p : null;
  }

  @override
  Widget build(BuildContext context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (widget.bytes != null) ...[
              ClipRRect(borderRadius: BorderRadius.circular(16), child: Image.memory(widget.bytes!, height: 160, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox(height: 160))),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(trWatch(ref, 'photos.whatShows'), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
              for (final t in PhotoTab.categories.where((t) => t.uploadCategory != null))
                SelectChip(label: trWatch(ref, t.key), selected: _chosen == t, onTap: () => setState(() => _chosen = t)),
            ]),
            const SizedBox(height: AppSpacing.md),
            GradientButton(label: 'Add to Google', onPressed: _chosen == null ? null : () => Navigator.pop(context, _chosen)),
            const SizedBox(height: AppSpacing.sm),
            const Text('Google checks every photo first. It can take 24 to 48 hours to appear.', style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
          ]),
        ),
      );
}

/// The whole flow, from the pill.
Future<void> startAddPhotoFlow(BuildContext context, WidgetRef ref, {PhotoTab? selected}) async {
  final messenger = ScaffoldMessenger.of(context);
  final action = await showAddPhotoSheet(context);
  if (action == null || !context.mounted) return;
  if (action == AddPhotoAction.guide) {
    await showPhotoGuide(context);
    return;
  }
  final file = await ImagePicker().pickImage(
    source: action == AddPhotoAction.camera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: 2048,
    maxHeight: 2048,
    imageQuality: 85,
  );
  if (file == null || !context.mounted) return;
  final bytes = await file.readAsBytes();
  final png = file.name.toLowerCase().endsWith('.png');
  if (!context.mounted) return;
  if (!await confirmPhotoRules(context, bytes, png: png) || !context.mounted) return;
  final tab = await chooseUploadCategory(context, bytes, preselected: selected);
  final category = tab?.uploadCategory;
  if (category == null || !context.mounted) return;
  // The photo goes to the public Google profile, so the owner confirms first.
  final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr(ref, 'photos.confirm.title')),
          content: Text('It will be added to your Google profile as ${tab!.label}. Google checks photos first, so it can take 24 to 48 hours to appear.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr(ref, 'common.notNow'))),
            TextButton(onPressed: () => Navigator.pop(context, true), child: Text(tr(ref, 'photos.add'))),
          ],
        ),
      ) ??
      false;
  if (!ok || !context.mounted) return;
  await uploadPhotoToGoogle(ref, messenger, bytes, png, category);
}

/// Uploads [bytes] and sends them to Google. The owner has already confirmed. Any failure
/// clears the "Uploading" snackbar and says so, so it never stays up.
Future<void> uploadPhotoToGoogle(WidgetRef ref, ScaffoldMessengerState messenger, Uint8List bytes, bool png, PhotoCategory category) async {
  messenger.showSnackBar(SnackBar(content: Text(tr(ref, 'photos.toast.uploading'))));
  try {
    final repo = ref.read(contentRepositoryProvider);
    final business = await ref.read(myBusinessProvider.future);
    if (business == null) throw const ContentException('Could not add the photo. Please try again.');
    final path = await repo.upload(business.id, bytes, png: png);
    await repo.addPhoto(path, category);
    refreshPhotos(ref);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(tr(ref, 'photos.toast.added'))));
  } on ContentException catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.message)));
  } catch (_) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Could not add the photo. Please try again.')));
  }
}

void refreshPhotos(WidgetRef ref) {
  ref.invalidate(allGbpPhotosProvider);
  ref.invalidate(gbpPhotosProvider);
  ref.invalidate(gbpProfileProvider);
}
