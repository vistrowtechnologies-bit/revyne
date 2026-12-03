// Collapsing top of the Home tab. The AppHeader row (menu, RevYne mark, bell,
// photo) stays pinned; a thin second line under it fades in with the business
// name once the big greeting has scrolled away.
import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';
import '../shell/app_header.dart';

/// Height of the pinned bar: the header row plus the compact business line.
const double homeHeaderHeight = 56 + 24;

/// How far the raised Get Reviews tab button overhangs the top of the tab bar
/// (see home_shell.dart), and the clear gap kept between it and the progress strip.
const double raisedButtonOverhang = 14;
const double progressStripClearGap = 12;

/// Bottom offset of the progress strip above the bottom of the Home body.
const double progressStripBottom = raisedButtonOverhang + progressStripClearGap;

/// Scroll offset (dp) where the compact business line starts to fade in, and
/// where it is fully visible.
const double homeCompactFadeStart = 60;
const double homeCompactFadeEnd = 100;

/// 0 (hidden) to 1 (visible) for a scroll offset.
double compactOpacityFor(double offset) => ((offset - homeCompactFadeStart) / (homeCompactFadeEnd - homeCompactFadeStart)).clamp(0.0, 1.0);

class HomeHeaderDelegate extends SliverPersistentHeaderDelegate {
  const HomeHeaderDelegate({required this.controller, required this.businessName});

  final ScrollController controller;
  final String? businessName;

  @override
  double get minExtent => homeHeaderHeight;
  @override
  double get maxExtent => homeHeaderHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      HomeHeaderBar(controller: controller, businessName: businessName);

  @override
  bool shouldRebuild(covariant HomeHeaderDelegate old) => old.controller != controller || old.businessName != businessName;
}

class HomeHeaderBar extends StatelessWidget {
  const HomeHeaderBar({super.key, required this.controller, required this.businessName});

  final ScrollController controller;
  final String? businessName;

  @override
  Widget build(BuildContext context) {
    final bg = Theme.of(context).scaffoldBackgroundColor;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final offset = controller.hasClients ? controller.offset : 0.0;
        final scrolled = offset > 0.5;
        final name = businessName?.trim();
        return DecoratedBox(
          key: const Key('home-pinned-bar'),
          decoration: BoxDecoration(
            color: bg,
            border: Border(bottom: BorderSide(color: scrolled ? AppColors.outline.withValues(alpha: 0.25) : Colors.transparent)),
            boxShadow: scrolled ? [BoxShadow(color: AppColors.ink.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, 2))] : const [],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Column(
              children: [
                const SizedBox(height: 56, child: AppHeader()),
                SizedBox(
                  height: 24,
                  child: name == null || name.isEmpty
                      ? null
                      : IgnorePointer(
                          child: Opacity(
                            key: const Key('home-compact-name'),
                            opacity: compactOpacityFor(offset),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.storefront_outlined, size: 14, color: AppColors.muted),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip, fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
