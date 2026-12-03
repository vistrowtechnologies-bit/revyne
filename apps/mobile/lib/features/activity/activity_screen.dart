import 'package:flutter/material.dart';
import '../shell/app_header.dart' show MenuAction;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n/app_language.dart';
import '../../core/supabase/supabase_providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../business/business_repository.dart';
import '../../core/widgets/skeleton.dart';

/// One thing done through RevYne (from `owner_actions`; drafts are left out).
class ActivityEntry {
  const ActivityEntry(this.kind, this.detail, this.at);
  final String kind;
  final String? detail;
  final DateTime at;

  static const _fields = {
    'description': 'description',
    'hours': 'hours',
    'specialHours': 'specialHours',
    'phone': 'phone',
    'website': 'website',
  };
  static const _photoTypes = {
    'COVER': 'cover',
    'PROFILE': 'profile',
    'LOGO': 'logo',
    'EXTERIOR': 'outside',
    'INTERIOR': 'inside',
    'PRODUCT': 'product',
    'AT_WORK': 'atWork',
    'TEAMS': 'team',
  };
  static const _postTypes = {'STANDARD': 'update', 'OFFER': 'offer', 'EVENT': 'event'};

  /// "an update" / "an offer" / "an event" / "a post".
  String _post(AppLanguage l, String? d) => translate(l, 'activity.noun.${_postTypes[(d ?? '').split(' ').last] ?? 'post'}');

  String _photo(AppLanguage l, String? d) => translate(l, 'activity.photo.${_photoTypes[d] ?? 'any'}');

  /// Plain-language line, e.g. "Updated opening hours on Google".
  (IconData, String) get display => displayIn(AppLanguage.en);

  /// Same line in [l] (the keys come from the web app's strings).
  (IconData, String) displayIn(AppLanguage l) {
    String t(String key, [Map<String, String> args = const {}]) => translate(l, key, args: args);
    return switch (kind) {
      'reply_posted' => (Icons.reply_rounded, t('activity.replyPosted')),
      'reply_deleted' => (Icons.delete_outline_rounded, t('activity.replyDeleted')),
      'profile_edit' => (Icons.edit_outlined, t('activity.profileEdit', {'field': t('activity.field.${_fields[detail] ?? 'other'}')})),
      'post_created' when (detail ?? '').startsWith('scheduled') => (Icons.schedule_send_rounded, t('activity.postPublished')),
      'post_created' => (Icons.campaign_outlined, t('activity.postedOnGoogle', {'what': _post(l, detail)})),
      'post_deleted' => (Icons.delete_outline_rounded, t('activity.postDeleted')),
      'post_scheduled' => (Icons.event_available_rounded, t('activity.postScheduled', {'what': _post(l, detail)})),
      'post_schedule_cancelled' => (Icons.event_busy_rounded, t('activity.scheduleCancelled')),
      'photo_added' => (Icons.add_photo_alternate_outlined, t('activity.photoAdded', {'what': _photo(l, detail)})),
      'photo_deleted' => (Icons.hide_image_outlined, t('activity.photoDeleted')),
      _ => (Icons.history_rounded, t('activity.changed')),
    };
  }
}

const _shown = [
  'reply_posted',
  'reply_deleted',
  'profile_edit',
  'post_created',
  'post_deleted',
  'post_scheduled',
  'post_schedule_cancelled',
  'photo_added',
  'photo_deleted',
];

final activityProvider = FutureProvider<List<ActivityEntry>>(retry: (_, _) => null, (ref) async {
  final b = await ref.watch(myBusinessProvider.future);
  if (b == null) return const [];
  final rows = await ref
      .watch(supabaseProvider)
      .from('owner_actions')
      .select('kind,detail,created_at')
      .eq('business_id', b.id)
      .inFilter('kind', _shown)
      .order('created_at', ascending: false)
      .limit(150);
  return [for (final r in rows) ActivityEntry(r['kind'] as String, r['detail'] as String?, DateTime.parse(r['created_at'] as String).toLocal())];
});

String dayLabel(DateTime d, DateTime now, {AppLanguage lang = AppLanguage.en}) {
  final day = DateTime(d.year, d.month, d.day);
  final today = DateTime(now.year, now.month, now.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return translate(lang, 'time.today');
  if (diff == 1) return translate(lang, 'time.yesterday');
  const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${days[d.weekday - 1]} ${d.day} ${months[d.month - 1]}${d.year == now.year ? '' : ' ${d.year}'}';
}

String _clock(DateTime d) {
  final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
}

class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activityProvider);
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: Text(trWatch(ref, 'nav.activityLog')), actions: const [MenuAction()]),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(activityProvider);
          try {
            await ref.read(activityProvider.future);
          } catch (_) {}
        },
        child: async.when(
          loading: () => ListView(padding: const EdgeInsets.all(AppSpacing.md), children: [ListSkeleton(rows: 4, label: trWatch(ref, 'activity.loading'))]),
          error: (_, _) => ListView(children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: EmptyState(icon: Icons.cloud_off_rounded, title: trWatch(ref, 'activity.loadError'), body: 'Pull down to try again.'),
            ),
          ]),
          data: (items) {
            if (items.isEmpty) {
              return ListView(children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: EmptyState(
                    icon: Icons.history_rounded,
                    title: trWatch(ref, 'activity.empty.title'),
                    body: trWatch(ref, 'activity.empty.body'),
                  ),
                ),
              ]);
            }
            final children = <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, AppSpacing.sm),
                child: Text(trWatch(ref, 'activity.intro'), style: TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
              ),
            ];
            String? lastDay;
            for (final e in items) {
              final label = dayLabel(e.at, now, lang: ref.watch(appLanguageProvider));
              if (label != lastDay) {
                lastDay = label;
                children
                  ..add(const SizedBox(height: AppSpacing.sm))
                  ..add(SectionHeader(title: label))
                  ..add(const SizedBox(height: 6));
              }
              final (icon, text) = e.displayIn(ref.watch(appLanguageProvider));
              children.add(Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    IconTile(icon),
                    const SizedBox(width: AppSpacing.gutter),
                    Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle))),
                    Text(_clock(e.at), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                  ]),
                ),
              ));
            }
            return ListView(padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xl), children: children);
          },
        ),
      ),
    );
  }
}
