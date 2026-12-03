// Shown at the top of Home when RevYne is still linked to the owner's Google profile
// but Google's permission has lapsed (expired or removed). Without it the Google cards
// just show dashes and "couldn't load", which looks like zero reviews or zero views.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/kit/card_action_button.dart';
import '../../core/widgets/ui.dart';
import '../google_reviews/google_reviews_repository.dart';

/// True when the reviews call says Google access must be reconnected.
bool needsGoogleReconnect(Object? error) => error is GoogleReviewsException && error.block == ReviewsBlock.reconnect;

class GoogleReconnectBanner extends ConsumerWidget {
  const GoogleReconnectBanner({super.key, this.onReconnect});

  /// Test hook; by default opens Manage Google Profile, where the Reconnect button is.
  final VoidCallback? onReconnect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reviews = ref.watch(googleReviewsProvider);
    if (!reviews.hasError || !needsGoogleReconnect(reviews.error)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        key: const Key('google-reconnect-banner'),
        padding: const EdgeInsets.all(16),
        borderColor: AppColors.warningText,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const IconTile(Icons.link_off_rounded, size: 40, background: AppColors.amberSoft, foreground: AppColors.warningText),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Google access expired', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
                  const SizedBox(height: 2),
                  const Text(
                    'RevYne cannot read your Google rating, reviews or stats until you reconnect. The dashes below are not zeros.',
                    style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip, height: 1.35),
                  ),
                ]),
              ),
            ]),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: CardActionButton(label: 'Reconnect', icon: Icons.link_rounded, onPressed: onReconnect ?? () => context.go(Routes.google)),
            ),
          ],
        ),
      ),
    );
  }
}
