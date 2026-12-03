// "Photos" tab: explainer, category chips with progress, a grid per category and a floating "Add photo" pill.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../google_content/content_repository.dart';
import '../shell/app_header.dart';
import 'add_photo_sheet.dart';
import 'photo_categories.dart';
import 'photo_providers.dart';
import 'photo_widgets.dart';

class PhotosScreen extends ConsumerStatefulWidget {
  const PhotosScreen({super.key, this.showHeader = true});

  /// False only in tests (the header needs the whole app's providers).
  final bool showHeader;

  @override
  ConsumerState<PhotosScreen> createState() => _PhotosScreenState();
}

class _PhotosScreenState extends ConsumerState<PhotosScreen> {
  PhotoTab _tab = PhotoTab.all;

  Future<void> _refresh() async {
    refreshPhotos(ref);
    try {
      await ref.read(allGbpPhotosProvider.future);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final photos = ref.watch(allGbpPhotosProvider);
    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: SizedBox(
        width: 190,
        child: GradientButton(label: trWatch(ref, 'photos.add'), icon: Icons.add_a_photo_outlined, onPressed: () => startAddPhotoFlow(context, ref, selected: _tab)),
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 120),
            children: [
              if (widget.showHeader) ...[const AppHeader(), const SizedBox(height: AppSpacing.md)],
              Text(trWatch(ref, 'nav.photos'), style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.md),
              const PhotosExplainer(),
              const SizedBox(height: AppSpacing.md),
              PhotoCategoryChips(selected: _tab, groups: photos.value, onSelected: (t) => setState(() => _tab = t)),
              const SizedBox(height: AppSpacing.md),
              photos.when(
                loading: () => const PhotosSkeleton(),
                error: (e, _) => Text(e is ContentException ? e.message : "Couldn't load photos.", style: const TextStyle(color: AppColors.muted)),
                data: (g) => PhotosGridView(
                  groups: g,
                  tab: _tab,
                  onAdd: () => startAddPhotoFlow(context, ref, selected: _tab),
                  onChanged: () => refreshPhotos(ref),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
