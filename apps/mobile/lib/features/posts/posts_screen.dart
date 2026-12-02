// "Posts" tab: this week's idea banner, chip rows (Ideas / Scheduled / Posted /
// Not posted), post cards, and a floating "Create post" pill. Nothing posts
// without the owner's confirm.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/skeleton.dart';
import '../../core/widgets/ui.dart';
import '../google_content/content_repository.dart';
import '../google_content/content_sections.dart';
import '../home/weekly_idea.dart';
import '../shell/app_header.dart';
import 'post_cards.dart';
import 'post_data.dart';
import 'post_detail_screen.dart';
import 'post_filters.dart';

class PostsScreen extends ConsumerStatefulWidget {
  const PostsScreen({super.key});

  @override
  ConsumerState<PostsScreen> createState() => _PostsScreenState();
}

class _PostsScreenState extends ConsumerState<PostsScreen> {
  PostTab _tab = PostTab.ideas;
  IdeaFilter _idea = IdeaFilter.pending;
  PostRange _range = PostRange.allTime;

  AsyncValue<Object?> _needed() {
    final ideas = ref.watch(postIdeasProvider);
    final scheduled = ref.watch(scheduledPostsProvider);
    final posts = ref.watch(gbpPostsProvider);
    final list = switch (_tab) {
      PostTab.ideas => [ideas],
      PostTab.scheduled => [scheduled],
      PostTab.posted => [posts],
      PostTab.notPosted => [scheduled, posts],
    };
    for (final a in list) {
      if (a.hasError && !a.hasValue) return AsyncError<Object?>(a.error!, a.stackTrace ?? StackTrace.empty);
    }
    for (final a in list) {
      if (a.isLoading && !a.hasValue) return const AsyncLoading<Object?>();
    }
    return const AsyncData<Object?>(null);
  }

  PostSources _sources() => PostSources(
        ideas: ref.watch(postIdeasProvider).value ?? const [],
        scheduled: ref.watch(scheduledPostsProvider).value ?? const [],
        posts: ref.watch(gbpPostsProvider).value ?? const [],
      );

  Future<void> _refresh() async {
    ref.invalidate(gbpPostsProvider);
    ref.invalidate(scheduledPostsProvider);
    ref.invalidate(weeklyIdeaProvider);
    ref.invalidate(postIdeasProvider);
    // Keep the spinner until the lists have reloaded; a failed load is shown by the lists themselves.
    for (final load in <Future<Object?>>[
      ref.read(gbpPostsProvider.future),
      ref.read(scheduledPostsProvider.future),
      ref.read(weeklyIdeaProvider.future),
      ref.read(postIdeasProvider.future),
    ]) {
      try {
        await load;
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = _needed();
    final items = postItemsFor(_sources(), _tab, ideaFilter: _idea, range: _range, now: DateTime.now());
    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 190),
        child: IntrinsicWidth(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: GradientButton(label: trWatch(ref, 'title.createPost'), icon: Icons.edit, onPressed: () => startNewPost(context, ref)),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 120),
            children: [
              const AppHeader(),
              const SizedBox(height: AppSpacing.md),
              Text(trWatch(ref, 'nav.posts'), style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: AppSpacing.md),
              // Chips first so they are never pushed under the Create post pill. The
              // idea banner shows on the other chips; on Ideas the idea is the list.
              _chips(items.length),
              const SizedBox(height: AppSpacing.md),
              if (_tab != PostTab.ideas) ...[
                _IdeaBanner(onOpen: () => setState(() {
                  _tab = PostTab.ideas;
                  _idea = IdeaFilter.pending;
                })),
                const SizedBox(height: AppSpacing.md),
              ],
              ..._body(state, items),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chips(int shown) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          for (final t in PostTab.values) ...[
            SelectChip(label: trWatch(ref, t.key), selected: _tab == t, onTap: () => setState(() => _tab = t)),
            const SizedBox(width: AppSpacing.sm),
          ],
        ]),
      ),
      if (_tab == PostTab.ideas) ...[
        const SizedBox(height: AppSpacing.sm),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final f in IdeaFilter.values) ...[
              SelectChip(label: trWatch(ref, f.key), selected: _idea == f, onTap: () => setState(() => _idea = f)),
              const SizedBox(width: AppSpacing.sm),
            ],
          ]),
        ),
      ],
      if (_tab == PostTab.posted) ...[
        const SizedBox(height: AppSpacing.sm),
        Row(children: [
          PopupMenuButton<PostRange>(
            tooltip: 'Filter by date',
            initialValue: _range,
            onSelected: (r) => setState(() => _range = r),
            itemBuilder: (_) => [for (final r in PostRange.values) PopupMenuItem(value: r, child: Text(trWatch(ref, r.key)))],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(AppRadius.chip), border: Border.all(color: AppColors.line)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.calendar_today_outlined, size: 16, color: AppColors.muted),
                const SizedBox(width: 6),
                Text(trWatch(ref, _range.key), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.body)),
                const Icon(Icons.arrow_drop_down_rounded, color: AppColors.muted),
              ]),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          StatusPill(label: trWatch(ref, shown == 1 ? 'posts.count.one' : 'posts.count.other', args: {'n': groupIndian(shown)}), background: AppColors.violet50, foreground: AppColors.violet700),
        ]),
      ],
    ]);
  }

  List<Widget> _body(AsyncValue<Object?> state, List<PostItem> items) {
    if (state.hasError) {
      final e = state.error;
      return [
        EmptyState(
          icon: Icons.cloud_off_rounded,
          title: "Couldn't load posts",
          body: e is ContentException ? e.message : 'Pull down to try again.',
        ),
      ];
    }
    if (state.isLoading) return [const ListSkeleton(rows: 2, avatar: false, label: 'Loading posts')];
    if (items.isEmpty) {
      final c = emptyCopyFor(_tab, _idea);
      return [
        EmptyState(
          icon: switch (_tab) {
            PostTab.ideas => Icons.lightbulb_outline_rounded,
            PostTab.scheduled => Icons.schedule_rounded,
            PostTab.posted => Icons.campaign_outlined,
            PostTab.notPosted => Icons.error_outline_rounded,
          },
          title: emptyCopyKeys[c.title] == null ? c.title : trWatch(ref, emptyCopyKeys[c.title]!),
          body: c.hint,
        ),
      ];
    }
    return [for (final i in items) PostCard(key: ValueKey(i.id), item: i, onTap: () => PostDetailScreen.open(context, i))];
  }
}

/// One compact line for this week's idea on the other chips; tapping it opens Ideas.
/// Hidden when there is no new idea (nothing to approve), so it never takes space for nothing.
class _IdeaBanner extends ConsumerWidget {
  const _IdeaBanner({required this.onOpen});

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idea = ref.watch(weeklyIdeaProvider).value;
    if (idea == null || idea.status != 'new') return const SizedBox.shrink();
    return AppCard(
      key: const Key('idea-banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onOpen,
      child: Row(children: [
        const IconTile(Icons.lightbulb_outline_rounded, size: 36),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(trWatch(ref, 'idea.title'), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
            Text(idea.topic, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.cardTitle)),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
      ]),
    );
  }
}
