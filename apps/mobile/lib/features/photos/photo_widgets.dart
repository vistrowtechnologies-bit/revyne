import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/ui.dart';
import '../google_content/photo_rules.dart';
import '../google_content/photo_screens.dart';
import 'photo_categories.dart';

/// "These photos go to your Google profile..." strip.
class PhotosExplainer extends ConsumerWidget {
  const PhotosExplainer({super.key});

  static const text = 'These photos go to your Google profile. Google checks them first, so they can take 24 to 48 hours to appear.';
  static const tip = 'Google suggests at least 3 photos each for outside, inside, products, at work and team.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The web key holds both sentences as one text; English keeps the two paragraphs.
    final hi = ref.watch(appLanguageProvider) == AppLanguage.hi;
    return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.violet50, borderRadius: BorderRadius.circular(16)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.info_outline_rounded, size: 20, color: AppColors.violet),
          const SizedBox(width: 10),
          Expanded(
            child: hi
                ? Text(translate(AppLanguage.hi, 'photos.explainer'), style: const TextStyle(color: AppColors.ink, fontSize: AppFont.chip, height: 1.35))
                : const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(text, style: TextStyle(color: AppColors.ink, fontSize: AppFont.chip, height: 1.35)),
                    SizedBox(height: 6),
                    Text(tip, style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip, height: 1.35)),
                  ]),
          ),
        ]),
      );
  }
}

/// Horizontally scrollable category chips. [groups] null while loading: labels only, no counters.
class PhotoCategoryChips extends ConsumerWidget {
  const PhotoCategoryChips({super.key, required this.selected, required this.groups, required this.onSelected});

  final PhotoTab selected;
  final PhotoGroups? groups;
  final ValueChanged<PhotoTab> onSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SizedBox(
        height: 44,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: PhotoTab.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
          itemBuilder: (context, i) {
            final t = PhotoTab.values[i];
            final on = t == selected;
            final g = groups;
            final fg = on ? Colors.white : AppColors.ink;
            return InkWell(
              key: Key('photo-chip-${t.name}'),
              onTap: () => onSelected(t),
              borderRadius: BorderRadius.circular(AppRadius.chip),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: on ? AppColors.violet : Colors.white,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  border: Border.all(color: on ? AppColors.violet : AppColors.line),
                ),
                child: Row(children: [
                  Text(trWatch(ref, t.key), style: TextStyle(fontSize: AppFont.body, fontWeight: FontWeight.w700, color: fg)),
                  if (g != null && t != PhotoTab.all) ...[
                    const SizedBox(width: 6),
                    if (g.done(t)) Icon(Icons.check_circle_rounded, key: Key('photo-done-${t.name}'), size: 15, color: on ? Colors.white : AppColors.success),
                    if (g.done(t)) const SizedBox(width: 3),
                    Text(t.hasTarget ? trWatch(ref, 'photos.progress', args: {'n': '${g.count(t)}', 'target': '${t.target}'}) : progressLabel(g, t), style: TextStyle(fontSize: AppFont.chip, color: on ? Colors.white70 : AppColors.muted)),
                  ],
                ]),
              ),
            );
          },
        ),
      );
}

String _hint(WidgetRef ref, PhotoTab t) {
  switch (t) {
    case PhotoTab.cover:
      return 'Choose the photo that best represents your business.';
    case PhotoTab.logo:
      return 'Add your logo so people recognise you.';
    case PhotoTab.other:
      return 'Photos that do not fit another type show up here.';
    default:
      final g = t.guideName;
      for (final c in photoGuideCategories) {
        if (c.name == g) return c.tipKey == null ? c.tip : trWatch(ref, c.tipKey!);
      }
      return 'Add real photos you took at the place.';
  }
}

class PhotosEmpty extends ConsumerWidget {
  const PhotosEmpty({super.key, required this.tab, required this.onAdd});
  final PhotoTab tab;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = tab == PhotoTab.all;
    return AppCard(
      padding: const EdgeInsets.all(24),
      child: Column(children: [
        const IconTile(Icons.photo_library_outlined, size: 56),
        const SizedBox(height: 14),
        Text(all ? trWatch(ref, 'photos.empty.title') : trWatch(ref, 'photos.empty.cat', args: {'label': trWatch(ref, tab.key).toLowerCase()}), textAlign: TextAlign.center, style: const TextStyle(fontSize: AppFont.section, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(all ? 'Add photos of your place, your work and your team. Profiles with photos get more calls.' : _hint(ref, tab), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
        const SizedBox(height: 14),
        CardActionButton(onPressed: onAdd, icon: Icons.add_a_photo_outlined, label: trWatch(ref, 'photos.addTitle')),
      ]),
    );
  }
}

/// The grid for the selected chip. All: every photo under small headings.
class PhotosGridView extends ConsumerWidget {
  const PhotosGridView({super.key, required this.groups, required this.tab, required this.onAdd, required this.onChanged});
  final PhotoGroups groups;
  final PhotoTab tab;
  final VoidCallback onAdd;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (groups.count(tab) == 0) return PhotosEmpty(tab: tab, onAdd: onAdd);
    if (tab != PhotoTab.all) return PhotoGrid(photos: groups.photosFor(tab), onDeleted: (_) => onChanged());
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final t in PhotoTab.categories)
        if (groups.count(t) > 0) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8, top: 4),
            child: Text('${trWatch(ref, t.key)} (${groups.count(t)})', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.body, color: AppColors.muted)),
          ),
          PhotoGrid(photos: groups.photosFor(t), onDeleted: (_) => onChanged()),
          const SizedBox(height: AppSpacing.md),
        ],
    ]);
  }
}

class PhotosSkeleton extends StatelessWidget {
  const PhotosSkeleton({super.key});

  @override
  Widget build(BuildContext context) => SkeletonPulse(
        label: 'Loading photos',
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [for (var i = 0; i < 6; i++) const Sk(height: 100, radius: 12)],
        ),
      );
}
