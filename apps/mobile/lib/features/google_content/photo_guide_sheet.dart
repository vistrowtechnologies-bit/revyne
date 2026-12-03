import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import 'photo_rules.dart';

/// "What to upload?": Google's do and don't rules per photo type, with minimum counts.
Future<void> showPhotoGuide(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const PhotoGuideSheet(),
    );

class PhotoGuideSheet extends ConsumerWidget {
  const PhotoGuideSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const muted = TextStyle(color: AppColors.muted, fontSize: AppFont.chip);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, controller) => SafeArea(
        child: ListView(
          controller: controller,
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Text(trWatch(ref, 'photos.guideButton'), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Text(trWatch(ref, 'photoGuide.lead'), style: muted),
            const SizedBox(height: AppSpacing.md),
            for (final c in photoGuideCategories)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (c.image != null) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Stack(children: [
                          AspectRatio(aspectRatio: 3 / 2, child: Image.asset(c.image!, key: Key('guide-image-${c.name}'), width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, _, _) => const SizedBox.shrink())),
                          Positioned(
                            left: 8,
                            bottom: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                              child: const Text('Example', style: TextStyle(color: Colors.white, fontSize: AppFont.caption, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 10),
                    ],
                    Row(children: [
                      Expanded(child: Text(c.nameKey == null ? c.name : trWatch(ref, c.nameKey!), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle))),
                      Text(c.minKey == null ? c.min : trWatch(ref, c.minKey!), style: TextStyle(color: AppColors.violet, fontWeight: FontWeight.w700, fontSize: AppFont.chip)),
                    ]),
                    const SizedBox(height: 4),
                    Text(c.tipKey == null ? c.tip : trWatch(ref, c.tipKey!), style: muted),
                  ]),
                ),
              ),
            Text(trWatch(ref, 'photoGuide.coverLogo'), style: muted),
            const SizedBox(height: AppSpacing.md),
            Text(trWatch(ref, 'photoGuide.avoid'), style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: AppSpacing.sm),
            for (var i = 0; i < photoGuideAvoid.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  IconTile(Icons.block, size: 28, background: AppColors.danger.withValues(alpha: 0.1), foreground: AppColors.danger),
                  const SizedBox(width: 10),
                  Expanded(child: Text(trWatch(ref, photoGuideAvoidKeys[i]), style: const TextStyle(fontSize: AppFont.body))),
                ]),
              ),
            const SizedBox(height: AppSpacing.sm),
            Text(trWatch(ref, 'photoGuide.files'), style: muted),
            const SizedBox(height: AppSpacing.sm),
            AppCard(
              padding: const EdgeInsets.all(14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline, size: 18, color: AppColors.violet),
                const SizedBox(width: 8),
                Expanded(child: Text(trWatch(ref, 'photoGuide.note'), style: const TextStyle(fontSize: AppFont.chip))),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}
