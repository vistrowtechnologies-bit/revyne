// Pure logic for the Posts tab: which list each chip shows, the date filter for
// "Posted", and the one-line status for every card. No Flutter, no providers.
// There is deliberately no countdown anywhere: a scheduled post just shows the
// day and time it will go out.
import '../google_content/content_repository.dart';
import '../home/weekly_idea.dart';

/// Row 1 chips. Each chip shows only its label.
enum PostTab {
  ideas('Ideas', 'posts.tab.ideas'),
  scheduled('Scheduled', 'common.scheduled'),
  posted('Posted', 'posts.tab.posted'),
  notPosted('Not posted', 'posts.tab.notPosted');

  const PostTab(this.label, this.key);
  final String label;

  /// i18n key of [label].
  final String key;
}

/// Row 2 chips, shown under Ideas only.
enum IdeaFilter {
  pending('Pending', 'posts.idea.pending'),
  approved('Approved', 'posts.idea.approved'),
  rejected('Rejected', 'posts.idea.rejected');

  const IdeaFilter(this.label, this.key);
  final String label;

  /// i18n key of [label].
  final String key;
}

/// Date filter for the Posted list.
enum PostRange {
  thisWeek('This week', 'posts.range.week'),
  thisMonth('This month', 'posts.range.month'),
  last3Months('Last 3 months', 'posts.range.quarter'),
  allTime('All time', 'posts.range.all');

  const PostRange(this.label, this.key);
  final String label;

  /// i18n key of [label].
  final String key;

  /// Whether [date] falls inside this range as of [now]. Dates after [now]
  /// (clock drift) still count. The week starts on Monday.
  bool contains(DateTime date, DateTime now) {
    final d = date.toLocal();
    final today = DateTime(now.year, now.month, now.day);
    switch (this) {
      case PostRange.allTime:
        return true;
      case PostRange.thisWeek:
        // Calendar arithmetic, not Duration: a Duration of whole days is 24h each and slips an hour across DST.
        final monday = DateTime(today.year, today.month, today.day - (today.weekday - 1));
        return !d.isBefore(monday);
      case PostRange.thisMonth:
        return !d.isBefore(DateTime(now.year, now.month));
      case PostRange.last3Months:
        return !d.isBefore(threeMonthsBefore(now));
    }
  }
}

/// Start of the "Last 3 months" window: the same day three months back, with the
/// day cut to the target month's length (31 May gives 28/29 Feb, not 3 Mar).
DateTime threeMonthsBefore(DateTime now) {
  final first = DateTime(now.year, now.month - 3);
  final daysInMonth = DateTime(first.year, first.month + 1, 0).day;
  return DateTime(first.year, first.month, now.day > daysInMonth ? daysInMonth : now.day);
}

enum PostItemKind { idea, scheduled, posted, failed, rejected }

enum StatusTone { amber, green, red, muted }

class StatusLine {
  const StatusLine(this.text, this.tone, {this.key, this.args = const {}});
  final String text;
  final StatusTone tone;

  /// i18n key when the whole [text] has a translation (null: stays English).
  final String? key;

  /// Values for the {placeholders} of [key].
  final Map<String, String> args;
}

/// One row in any Posts list, whatever it was made from.
class PostItem {
  const PostItem._({
    required this.kind,
    required this.id,
    required this.text,
    required this.date,
    this.title,
    this.type = PostType.update,
    this.photoUrl,
    this.searchUrl,
    this.error,
    this.mediaPath,
    this.idea,
    this.scheduledPost,
    this.gbpPost,
  });

  final PostItemKind kind;
  final String id;
  final String text; // caption, or the idea's summary
  final String? title; // offer/event title, or the idea's topic
  final PostType type;
  final DateTime? date; // publish time (scheduled/failed) or created time (posted)
  final String? photoUrl;
  final String? searchUrl;
  final String? error;

  /// The poster/photo (storage path) a scheduled post carries, if any.
  final String? mediaPath;
  final Suggestion? idea;
  final ScheduledPost? scheduledPost;
  final GbpPost? gbpPost;

  factory PostItem.fromIdea(Suggestion s) =>
      PostItem._(kind: PostItemKind.idea, id: 'idea:${s.id}', text: s.summary, title: s.topic, date: null, idea: s);

  factory PostItem.fromScheduled(ScheduledPost p) => PostItem._(
        kind: p.status == 'failed' ? PostItemKind.failed : PostItemKind.scheduled,
        id: 'scheduled:${p.id}',
        text: p.summary,
        title: p.title,
        type: p.type,
        date: p.publishAt,
        error: p.error,
        mediaPath: p.mediaPath,
        scheduledPost: p,
      );

  factory PostItem.fromGbp(GbpPost p) => PostItem._(
        kind: p.state == 'REJECTED' ? PostItemKind.rejected : PostItemKind.posted,
        id: 'gbp:${p.name}',
        text: p.summary,
        title: p.title,
        type: p.type,
        date: p.createdAt,
        photoUrl: p.photoUrl,
        searchUrl: p.searchUrl,
        gbpPost: p,
      );

  bool get isProcessing => gbpPost?.state == 'PROCESSING';

  /// The text shown on a card: the caption, or for an idea its topic and summary.
  String get cardText => kind == PostItemKind.idea && (title ?? '').isNotEmpty ? '$title\n$text' : text;
}

/// Everything the lists are built from.
class PostSources {
  const PostSources({this.ideas = const [], this.scheduled = const [], this.posts = const []});
  final List<Suggestion> ideas;
  final List<ScheduledPost> scheduled;
  final List<GbpPost> posts;
}

/// The items shown for [tab] (and [ideaFilter] under Ideas, [range] under Posted).
List<PostItem> postItemsFor(
  PostSources src,
  PostTab tab, {
  IdeaFilter ideaFilter = IdeaFilter.pending,
  PostRange range = PostRange.allTime,
  required DateTime now,
}) {
  switch (tab) {
    case PostTab.ideas:
      final status = switch (ideaFilter) {
        IdeaFilter.pending => 'new',
        IdeaFilter.approved => 'used',
        IdeaFilter.rejected => 'dismissed',
      };
      return [for (final s in src.ideas) if (s.status == status) PostItem.fromIdea(s)];
    case PostTab.scheduled:
      final list = [
        for (final p in src.scheduled)
          if (p.status == 'pending' || p.status == 'publishing') p
      ]..sort((a, b) => a.publishAt.compareTo(b.publishAt));
      return [for (final p in list) PostItem.fromScheduled(p)];
    case PostTab.posted:
      final list = [
        for (final p in src.posts)
          if ((p.state == 'LIVE' || p.state == 'PROCESSING') && range.contains(p.createdAt, now)) p
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return [for (final p in list) PostItem.fromGbp(p)];
    case PostTab.notPosted:
      final failed = [
        for (final p in src.scheduled)
          if (p.status == 'failed' && !p.publishAt.isBefore(now.subtract(const Duration(days: 7)))) p
      ]..sort((a, b) => b.publishAt.compareTo(a.publishAt));
      final rejected = [
        for (final p in src.posts)
          if (p.state == 'REJECTED') p
      ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return [
        for (final p in failed) PostItem.fromScheduled(p),
        for (final p in rejected) PostItem.fromGbp(p),
      ];
  }
}

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "27 Nov".
String shortDate(DateTime d) {
  final l = d.toLocal();
  return '${l.day} ${_months[l.month - 1]}';
}

/// "Wed 3 Dec, 4:30 pm".
String dateTimeLabel(DateTime d) {
  final l = d.toLocal();
  final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
  return '${_days[l.weekday - 1]} ${l.day} ${_months[l.month - 1]}, $h:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'am' : 'pm'}';
}

/// The one status line on a card. Never a countdown.
StatusLine statusLineFor(PostItem item) {
  switch (item.kind) {
    case PostItemKind.idea:
      return switch (item.idea?.status) {
        'used' => const StatusLine('Approved', StatusTone.green, key: 'posts.idea.approved'),
        'dismissed' => const StatusLine('Not this one', StatusTone.muted),
        _ => const StatusLine('Waiting for you to review', StatusTone.amber),
      };
    case PostItemKind.scheduled:
      if (item.scheduledPost?.status == 'publishing') return const StatusLine('Posting now', StatusTone.amber, key: 'common.postingNow');
      final when = dateTimeLabel(item.date!);
      return StatusLine('Scheduled for $when', StatusTone.amber, key: 'home.nextPost.scheduledFor', args: {'when': when});
    case PostItemKind.failed:
      return const StatusLine('Failed', StatusTone.red, key: 'posts.status.failed');
    case PostItemKind.rejected:
      return const StatusLine("Google didn't accept this post", StatusTone.red);
    case PostItemKind.posted:
      if (item.isProcessing) return const StatusLine('Waiting for Google', StatusTone.amber);
      final date = shortDate(item.date!);
      return StatusLine('Posted $date', StatusTone.green, key: 'posts.line.posted', args: {'date': date});
  }
}

/// Empty-state copy for a list: (title, hint).
/// i18n keys for the empty-state strings that have one (English text -> key).
const emptyCopyKeys = {
  'No rejected ideas': 'posts.history.none.dismissed',
  'No posts in this time': 'posts.posted.emptyRange.title',
};

({String title, String hint}) emptyCopyFor(PostTab tab, IdeaFilter ideaFilter) {
  switch (tab) {
    case PostTab.ideas:
      return switch (ideaFilter) {
        IdeaFilter.pending => (title: 'No new ideas', hint: 'A fresh idea arrives every week.'),
        IdeaFilter.approved => (title: 'No approved ideas', hint: 'Ideas you turn into a post show up here.'),
        IdeaFilter.rejected => (title: 'No rejected ideas', hint: 'Ideas you skip show up here.'),
      };
    case PostTab.scheduled:
      return (title: 'No scheduled posts', hint: 'Tap Create post to write one.');
    case PostTab.posted:
      return (title: 'No posts in this time', hint: 'Try a longer time range, or tap Create post.');
    case PostTab.notPosted:
      return (title: 'Nothing here', hint: 'Posts that failed this week or that Google did not accept show up here.');
  }
}
