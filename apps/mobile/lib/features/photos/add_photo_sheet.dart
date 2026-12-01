// "Add photo" flow: sheet (What to upload? / Gallery / Camera) -> pick -> upload checks -> category -> upload.
// Nothing is sent unless the owner picked the photo and tapped "Add to Google".
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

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

class AddPhotoSheet extends StatelessWidget {
  const AddPhotoSheet({super.key});

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(leading: const Icon(Icons.lightbulb_outline_rounded), title: const Text('What to upload?'), onTap: () => Navigator.pop(context, AddPhotoAction.guide)),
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

class UploadCategorySheet extends StatefulWidget {
  const UploadCategorySheet({super.key, this.bytes, this.preselected});
  final Uint8List? bytes;
  final PhotoTab? preselected;

  @override
  State<UploadCategorySheet> createState() => _UploadCategorySheetState();
}

class _UploadCategorySheetState extends State<UploadCategorySheet> {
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
            Text('What does it show?', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(spacing: AppSpacing.sm, runSpacing: AppSpacing.sm, children: [
              for (final t in PhotoTab.categories.where((t) => t.uploadCategory != null))
                SelectChip(label: t.label, selected: _chosen == t, onTap: () => setState(() => _chosen = t)),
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
          title: const Text('Add this photo to Google?'),
          content: Text('It will be added to your Google profile as ${tab!.label}. Google checks photos first, so it can take 24 to 48 hours to appear.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Add photo')),
          ],
        ),
      ) ??
      false;
  if (!ok || !context.mounted) return;
  messenger.showSnackBar(const SnackBar(content: Text('Uploading photo…')));
  try {
    final repo = ref.read(contentRepositoryProvider);
    final business = await ref.read(myBusinessProvider.future);
    final path = await repo.upload(business!.id, bytes, png: png);
    await repo.addPhoto(path, category);
    refreshPhotos(ref);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Photo added to Google. It may take a little while to appear.')));
  } on ContentException catch (e) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.message)));
  }
}

void refreshPhotos(WidgetRef ref) {
  ref.invalidate(allGbpPhotosProvider);
  ref.invalidate(gbpPhotosProvider);
  ref.invalidate(gbpProfileProvider);
}
