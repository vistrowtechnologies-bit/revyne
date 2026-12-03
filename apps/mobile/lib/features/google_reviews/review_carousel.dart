import 'package:flutter/material.dart';

import '../../core/format.dart';
import 'tr_scope.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/charts.dart';
import '../../core/widgets/ui.dart';
import 'google_reviews_repository.dart';
import 'review_trend.dart';

/// Two-page card carousel on the Google reviews tab: page 1 is reviews per week,
/// page 2 is the Google rating. Swipe sideways; dots under the cards show the page.
/// Both pages share one height so the list below does not jump.
class ReviewCarousel extends StatefulWidget {
  const ReviewCarousel({
    super.key,
    required this.page,
    required this.waiting,
    this.weeks = const [],
  });

  final GoogleReviewsPage page;
  final int waiting;

  /// Reviews per week from the loaded reviews; the bars need two or more.
  final List<WeekCount> weeks;

  @override
  State<ReviewCarousel> createState() => _ReviewCarouselState();
}

class _ReviewCarouselState extends State<ReviewCarousel> {
  final _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.6);
    return Column(
      children: [
        SizedBox(
          height: 200 * scale,
          child: PageView(
            controller: _controller,
            clipBehavior: Clip.none,
            onPageChanged: (i) => setState(() => _index = i),
            children: [
              _CarouselPage(child: _WeekPage(weeks: widget.weeks)),
              _CarouselPage(
                child: _RatingPage(page: widget.page, waiting: widget.waiting),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 0; i < 2; i++)
              Semantics(
                label: 'Page ${i + 1} of 2${i == _index ? ', selected' : ''}',
                child: AnimatedContainer(
                  key: ValueKey('review-carousel-dot-$i'),
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 18 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: i == _index
                        ? AppColors.primary
                        : AppColors.primary.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CarouselPage extends StatelessWidget {
  const _CarouselPage({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: SizedBox.expand(
      child: GradientCard(padding: const EdgeInsets.all(18), child: child),
    ),
  );
}

class _WeekPage extends StatelessWidget {
  const _WeekPage({required this.weeks});
  final List<WeekCount> weeks;

  @override
  Widget build(BuildContext context) => TrBuilder(builder: _page);

  Widget _page(BuildContext context, Tr t) {
    if (weeks.length < 2) {
      return const Center(
        child: Text(
          'Reviews per week will show here once there are a couple of weeks of reviews.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${t('reviews.hero.perWeek')} (${lowerFirst(weeks.length < 8 ? t('reviews.hero.weeksLoaded', args: {'n': '${weeks.length}'}) : t('reviews.hero.last8'))})',
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.9),
            fontSize: AppFont.chip,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          container: true,
          excludeSemantics: true,
          label:
              'Google reviews per week, oldest first: ${weeks.map((w) => '${w.title} ${w.count}').join(', ')}',
          // HeroBars scrubs on horizontal drags, which would swallow the page swipe, so it
          // is not interactive here; the semantics label carries the counts.
          child: IgnorePointer(
            child: HeroBars(
              height: 90,
              points: [
                for (final w in weeks)
                  ChartPoint(
                    value: w.count,
                    title: w.title,
                    lines: [t(w.count == 1 ? 'common.review.one' : 'common.review.other', args: {'n': groupIndian(w.count)})],
                  ),
              ],
              labels: [for (final w in weeks) w.label],
            ),
          ),
        ),
      ],
    );
  }
}

class _RatingPage extends StatelessWidget {
  const _RatingPage({required this.page, required this.waiting});
  final GoogleReviewsPage page;
  final int waiting;

  @override
  Widget build(BuildContext context) => TrBuilder(builder: _page);

  Widget _page(BuildContext context, Tr t) {
    final avg = page.averageRating;
    return Row(
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                avg == null ? '–' : avg.toStringAsFixed(1),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 52,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var i = 1; i <= 5; i++)
                    Icon(
                      avg != null && i <= avg.round()
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: AppColors.star,
                      size: 24,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                t(page.totalCount == 1 ? 'reviews.hero.basedOn.one' : 'reviews.hero.basedOn.other', args: {'n': groupIndian(page.totalCount)}),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: AppFont.cardTitle,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                t('reviews.hero.live'),
                style: const TextStyle(color: Colors.white, fontSize: AppFont.caption),
              ),
            ],
          ),
        ),
        if (waiting > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$waiting',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppFont.page,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  t('reviews.hero.toReply'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: AppFont.chip,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
