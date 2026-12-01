import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/router.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../business/business_repository.dart';
import '../google_content/content_sections.dart';
import 'business_logo.dart';
import 'hours.dart';
import 'google_changes_sheet.dart';
import 'profile_editors.dart';
import 'profile_repository.dart';
import '../../core/widgets/skeleton.dart';

/// Opens the screen that fixes a score task or edits a profile field.
Future<void> openProfileAction(BuildContext context, WidgetRef ref, ScoreAction action, GbpProfile p) async {
  switch (action) {
    case ScoreAction.description:
      await showProfileEditor(context, DescriptionEditor(current: p.description));
    case ScoreAction.hours:
      await showProfileEditor(context, HoursEditor(current: p.hours, splitHours: p.splitHours));
    case ScoreAction.phone:
      await showProfileEditor(context, TextValueEditor.phone(current: p.phone));
    case ScoreAction.website:
      await showProfileEditor(context, TextValueEditor.website(current: p.website));
    case ScoreAction.getReviews:
      context.go(Routes.getReviews);
    case ScoreAction.reply:
      context.go(Routes.reviews);
    case ScoreAction.photos:
      await startAddPhoto(context, ref);
    case ScoreAction.posts:
      await startNewPost(context, ref);
    case ScoreAction.none:
      break;
  }
}

/// Google Score ring with the biggest open tasks.
class ScoreCard extends ConsumerStatefulWidget {
  const ScoreCard({super.key, required this.view});
  final ProfileView view;

  @override
  ConsumerState<ScoreCard> createState() => _ScoreCardState();
}

class _ScoreCardState extends ConsumerState<ScoreCard> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final v = widget.view;
    final tasks = v.tasks;
    final shown = _all ? tasks : tasks.take(3).toList();
    final verdict = v.score >= 80 ? 'Strong profile' : v.score >= 55 ? 'Good — a few quick wins left' : 'Room to grow';

    return AppCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ScoreRing(score: v.score, size: 76),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Google Score', style: TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.section)),
                    const SizedBox(height: 2),
                    Text(verdict, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
                    if (tasks.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text('${tasks.length} way${tasks.length == 1 ? '' : 's'} to improve',
                          style: TextStyle(color: AppColors.violet, fontWeight: FontWeight.w700, fontSize: AppFont.body)),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (shown.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            const Divider(),
            for (final t in shown) _TaskRow(task: t, onTap: () => openProfileAction(context, ref, t.action, v.profile)),
            if (tasks.length > 3)
              Center(
                child: TextButton(
                  onPressed: () => setState(() => _all = !_all),
                  child: Text(_all ? 'Show fewer' : 'Show all ${tasks.length}'),
                ),
              ),
          ],
          const SizedBox(height: 4),
          const Text(
            'RevYne\'s score, based on what Google rewards. Google\'s own "profile strength" isn\'t shared with apps.',
            style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip),
          ),
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.onTap});
  final ScoreItem task;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: task.action == ScoreAction.none ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: AppColors.successSoft, borderRadius: BorderRadius.circular(AppRadius.chip)),
                child: Text('+${task.max - task.earned}', style: const TextStyle(color: AppColors.success, fontWeight: FontWeight.w800, fontSize: AppFont.chip)),
              ),
              const SizedBox(width: AppSpacing.gutter),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(task.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle)),
                    if (task.tip != null) Text(task.tip!, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                  ],
                ),
              ),
              if (task.action != ScoreAction.none) const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
            ],
          ),
        ),
      );
}

const _descriptionNote = 'AI writes a draft; you review it, and nothing changes on Google until you confirm.';
const _addressNote = 'Change your address on Google Maps; Google verifies address changes.';

/// The profile as customers see it on Google: cover band, name, category and city, the
/// description with "Rewrite with AI", and a link to the live listing.
class ProfileHeader extends StatefulWidget {
  const ProfileHeader({super.key, required this.profile, required this.fallbackName, this.city});
  final GbpProfile profile;
  final String fallbackName;
  final String? city;

  @override
  State<ProfileHeader> createState() => _ProfileHeaderState();
}

class _ProfileHeaderState extends State<ProfileHeader> {
  bool _more = false;

  Future<void> _openMaps(String uri) async {
    final parsed = Uri.tryParse(uri);
    if (parsed == null) return;
    await launchUrl(parsed, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    final desc = p.description;
    final name = p.title.isEmpty ? widget.fallbackName : p.title;
    final sub = [p.primaryCategory, widget.city].where((s) => s != null && s.isNotEmpty).join(' · ');
    Future<void> editDescription() => showProfileEditor(context, DescriptionEditor(current: desc));
    final radius = BorderRadius.circular(AppRadius.card);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, boxShadow: AppShadows.card),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: AppColors.line)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(height: 64, decoration: BoxDecoration(gradient: AppColors.brandGradient)),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Transform.translate(
                    offset: const Offset(0, -24),
                    child: Container(
                      key: const Key('profile-logo'),
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.line, width: 2),
                      ),
                      child: BusinessLogo(name: name, size: 52, radius: 14),
                    ),
                  ),
                  // The name has the full width and wraps; the pill and link sit below it, never over it.
                  Transform.translate(
                    offset: const Offset(0, -12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name, key: const Key('profile-name'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: AppFont.page, height: 1.25)),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: 0,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            // Deliberately not a verified tick: RevYne cannot see Google's verification.
                            const StatusPill(label: 'On Google', background: AppColors.successSoft, foreground: AppColors.success, dot: true),
                            if (p.mapsUri != null && p.mapsUri!.isNotEmpty)
                              TextButton.icon(
                                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                                onPressed: () => _openMaps(p.mapsUri!),
                                icon: const Icon(Icons.open_in_new_rounded, size: 18),
                                label: const Text('Open in Google'),
                              ),
                          ],
                        ),
                        if (sub.isNotEmpty) Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.gutter),
                  if (desc.isEmpty)
                    const Text('No description yet. Customers read it on Google before they call or visit.',
                        style: TextStyle(color: AppColors.danger, fontSize: AppFont.body))
                  else ...[
                    Text(desc, key: const Key('profile-description'), maxLines: _more ? null : 4, overflow: _more ? TextOverflow.visible : TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: AppFont.cardTitle, height: 1.5)),
                    if (desc.length > 240)
                      TextButton(
                        style: TextButton.styleFrom(minimumSize: const Size(48, 48), alignment: Alignment.centerLeft),
                        onPressed: () => setState(() => _more = !_more),
                        child: Text(_more ? 'Show less' : 'Show more'),
                      ),
                  ],
                  const SizedBox(height: AppSpacing.gutter),
                  Wrap(
                    spacing: AppSpacing.sm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                        onPressed: editDescription,
                        icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                        label: Text(desc.isEmpty ? 'Write with AI' : 'Rewrite with AI'),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                        onPressed: editDescription,
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Edit'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(_descriptionNote, style: TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Colours for the open-now pill: green open, grey closed, neutral when hours are not set.
({Color background, Color foreground}) openPillColors(OpenState s) => switch (s) {
      OpenState.open => (background: AppColors.successSoft, foreground: AppColors.success),
      OpenState.closed => (background: const Color(0xFFE4E3EA), foreground: const Color(0xFF3F3B55)),
      OpenState.unknown => (background: Colors.white, foreground: AppColors.muted),
    };

/// Opening hours: status pill, Monday to Sunday with today highlighted, holiday hours row.
class OpeningHoursCard extends StatelessWidget {
  const OpeningHoursCard({super.key, required this.profile, this.now});
  final GbpProfile profile;
  final DateTime? now; // fixed in tests

  String _hoursSummary() {
    final hours = profile.hours;
    if (hours.isEmpty) return 'Not set';
    final open = {for (final h in hours) h.day};
    final first = hours.first;
    final same = hours.every((h) => h.open == first.open && h.close == first.close);
    final days = open.length == 7 ? 'Every day' : '${open.length} days a week';
    return same ? '$days · ${timeLabel(first.open)} – ${timeLabel(first.close)}' : '$days · varies by day';
  }

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final at = now ?? DateTime.now();
    final status = openStatus(p.hours, p.specialHours, at);
    final colors = openPillColors(status.state);
    final todayIdx = at.weekday - 1; // Monday = 0
    return AppCard(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 14, AppSpacing.md, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              label: status.text,
              excludeSemantics: true,
              child: Container(
                key: const Key('open-pill'),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: colors.background,
                  borderRadius: BorderRadius.circular(AppRadius.chip),
                  border: status.state == OpenState.unknown ? Border.all(color: AppColors.line) : null,
                ),
                child: Text(status.text, style: TextStyle(color: colors.foreground, fontWeight: FontWeight.w800, fontSize: AppFont.chip)),
              ),
            ),
          ),
          if (p.hours.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(_hoursSummary(), style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
            const SizedBox(height: 6),
            for (final (i, d) in weekRows(p.hours).indexed)
              Semantics(
                container: true,
                label: '${weekDayLabels[d.day]}, ${d.text}${i == todayIdx ? ', today' : ''}',
                excludeSemantics: true,
                child: Container(
                  key: i == todayIdx ? const Key('hours-today') : null,
                  margin: const EdgeInsets.symmetric(vertical: 1),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(color: i == todayIdx ? AppColors.violet50 : null, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 56,
                        child: Text(d.short,
                            style: TextStyle(fontSize: AppFont.body, color: d.closed ? AppColors.muted : AppColors.ink, fontWeight: i == todayIdx ? FontWeight.w800 : FontWeight.w500)),
                      ),
                      Expanded(
                        child: Text(d.text,
                            style: TextStyle(fontSize: AppFont.body, color: d.closed ? AppColors.muted : AppColors.ink, fontWeight: i == todayIdx ? FontWeight.w800 : FontWeight.w500)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
          const Divider(height: 20),
          InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => showProfileEditor(context, HolidayHoursEditor(current: p.specialHours)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Icon(Icons.event_busy_rounded, color: AppColors.violet),
                    const SizedBox(width: AppSpacing.gutter),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Holiday hours', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle)),
                          Text(p.specialHours.isEmpty ? 'None coming up' : '${count(p.specialHours.length, 'date')} set',
                              style: const TextStyle(color: AppColors.muted, fontSize: AppFont.body)),
                        ],
                      ),
                    ),
                    const Icon(Icons.edit_outlined, size: 20, color: AppColors.muted),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// What Google shows about the business: opening hours, then contact and address. Phone and
/// website open their editors; address and category are read-only.
class ProfileDetails extends ConsumerWidget {
  const ProfileDetails({super.key, required this.profile, this.address, this.now});
  final GbpProfile profile;
  final String? address; // RevYne's record; Google's address is changed on Google Maps
  final DateTime? now;

  Widget _editable(BuildContext context, IconData icon, String label, String value, bool missing, Widget editor) => ListTile(
        leading: Icon(icon, color: AppColors.violet),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle)),
        subtitle: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: missing ? AppColors.danger : AppColors.muted, fontSize: AppFont.body)),
        trailing: const Icon(Icons.edit_outlined, size: 20, color: AppColors.muted),
        onTap: () => showProfileEditor(context, editor),
      );

  /// A plain row, not a disabled button, so screen readers don't call it "dimmed".
  Widget _readOnly(IconData icon, String label, String value, bool missing, {String? note}) => Semantics(
        container: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: AppColors.violet),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.cardTitle)),
                    Text(value, style: TextStyle(color: missing ? AppColors.danger : AppColors.muted, fontSize: AppFont.body)),
                    if (note != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(note, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip))),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = profile;
    final addr = (address ?? '').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (p.hasPendingEdits)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.amberSoft, borderRadius: BorderRadius.circular(14)),
            child: const Row(children: [
              Icon(Icons.hourglass_top_rounded, size: 18, color: AppColors.warningText),
              SizedBox(width: 8),
              Expanded(child: Text('Google is reviewing a recent change. It shows once approved.', style: TextStyle(fontSize: AppFont.chip, color: Color(0xFF5C3D00)))),
            ]),
          ),
        if (p.googleUpdated)
          Container(
            margin: const EdgeInsets.only(bottom: AppSpacing.md),
            padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
            decoration: BoxDecoration(color: AppColors.dangerSoft, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.info_outline_rounded, size: 18, color: AppColors.danger),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Google changed some of your details (often from public suggestions). Check they\'re right.',
                    style: TextStyle(fontSize: AppFont.chip, color: AppColors.ink)),
              ),
              TextButton(onPressed: () => showGoogleChanges(context), child: const Text('Check')),
            ]),
          ),
        SectionHeader(
          title: 'Opening hours',
          action: 'Edit',
          onAction: () => showProfileEditor(context, HoursEditor(current: p.hours, splitHours: p.splitHours)),
        ),
        const SizedBox(height: AppSpacing.sm),
        OpeningHoursCard(profile: p, now: now),
        const SizedBox(height: AppSpacing.lg),
        const SectionHeader(title: 'Contact & address'),
        const SizedBox(height: AppSpacing.sm),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            children: [
              _editable(context, Icons.call_outlined, 'Phone', p.phone.isEmpty ? 'Not set' : p.phone, p.phone.isEmpty, TextValueEditor.phone(current: p.phone)),
              const Divider(indent: 56),
              _editable(context, Icons.language_rounded, 'Website', p.website.isEmpty ? 'Not set' : p.website, p.website.isEmpty, TextValueEditor.website(current: p.website)),
              const Divider(indent: 56),
              _readOnly(Icons.map_outlined, 'Address', addr.isEmpty ? 'Not on file in RevYne' : addr, addr.isEmpty, note: _addressNote),
              if (p.primaryCategory != null) ...[
                const Divider(indent: 56),
                _readOnly(Icons.category_outlined, 'Category', [p.primaryCategory!, ...p.additionalCategories].join(', '), false),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Score + details for the linked business, with loading and blocked states.
class GoogleProfilePanel extends ConsumerWidget {
  const GoogleProfilePanel({super.key, this.onReconnect, this.reconnecting = false});

  /// Called by the 'Reconnect Google Profile' button shown when Google access has lapsed
  /// (the business is still linked, but its Google permission expired or was removed).
  final VoidCallback? onReconnect;
  final bool reconnecting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gbpProfileProvider);
    final business = ref.watch(myBusinessProvider).value;
    return async.when(
      loading: () => const Column(children: [CardSkeleton(lines: 3, label: 'Loading your profile'), SizedBox(height: AppSpacing.lg), ListSkeleton(rows: 3, avatar: false)]),
      error: (e, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EmptyState(
            icon: Icons.cloud_off_rounded,
            title: "Couldn't load your profile",
            body: e is ProfileException ? e.message : 'Pull down to try again.',
          ),
          if (e is ProfileException && e.blocked && onReconnect != null) ...[
            const SizedBox(height: AppSpacing.md),
            GradientButton(key: const Key('reconnect-google'), label: 'Reconnect Google Profile', icon: Icons.link_rounded, busy: reconnecting, onPressed: reconnecting ? null : onReconnect),
          ],
        ],
      ),
      data: (v) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProfileHeader(profile: v.profile, fallbackName: business?.name ?? '', city: business?.city),
          const SizedBox(height: AppSpacing.lg),
          ScoreCard(view: v),
          const SizedBox(height: AppSpacing.lg),
          const SectionHeader(title: 'Your profile on Google'),
          const SizedBox(height: AppSpacing.sm),
          ProfileDetails(profile: v.profile, address: business?.address),
        ],
      ),
    );
  }
}
