import 'package:flutter/material.dart';
import '../../core/i18n/app_language.dart';
import '../shell/app_header.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/config/env.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../business/business.dart';
import '../business/business_repository.dart';
import '../account/business_settings_sheet.dart';
import '../reviews/reviews_repository.dart';
import 'country_picker.dart';
import 'phone.dart';
import 'qr_codes_section.dart';
import 'poster_pdf.dart';
import 'review_link_card.dart';
import 'review_requests_list.dart';
import 'review_requests_repository.dart';
import '../../core/widgets/skeleton.dart';

/// Get Reviews: printable counter poster + a WhatsApp request to one customer.
class GetReviewsScreen extends ConsumerWidget {
  const GetReviewsScreen({super.key, this.shareLaunch, this.now, this.header = const AppHeader()});

  /// Top bar. Tests swap it because the real one needs Supabase.
  final Widget header;

  /// Opens the share wa.me link. Injectable so tests never launch anything.
  final Future<bool> Function(Uri uri)? shareLaunch;
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final business = ref.watch(myBusinessProvider).value;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: business == null
            ? const Padding(padding: EdgeInsets.all(AppSpacing.md), child: CardSkeleton(lines: 5))
            : ListView(
                padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.md, AppSpacing.md, 120),
                children: [
                  header,
                  const SizedBox(height: AppSpacing.md),
                  Text(trWatch(ref, 'nav.getReviews'), style: Theme.of(context).textTheme.headlineMedium),
                  const SizedBox(height: 6),
                  Text(
                    trWatch(ref, 'getReviews.intro'),
                    style: TextStyle(color: AppColors.muted, fontSize: AppFont.cardTitle),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _PosterCard(business: business, launch: shareLaunch, now: now),
                  const QrCodesSection(),
                  const SizedBox(height: AppSpacing.sm),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: InkWell(
                      key: const ValueKey('review-page-settings'),
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      onTap: () => BusinessSettingsSheet.show(context, business),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 56),
                        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
                        child: Row(
                          children: [
                            Icon(Icons.tune_rounded, size: 22, color: AppColors.violet),
                            const SizedBox(width: AppSpacing.gutter),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Review page settings', style: TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w700)),
                                  Text('Products, tone and languages', style: TextStyle(fontSize: AppFont.chip, color: AppColors.muted)),
                                ],
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  // Local copy of SectionHeader's style that wraps instead of overflowing at large text sizes.
                  Text(trWatch(ref, 'getReviews.askOnWhatsApp').toUpperCase(), style: TextStyle(fontSize: AppFont.chip, fontWeight: FontWeight.w800, color: AppColors.muted, letterSpacing: 0.8)),
                  const SizedBox(height: AppSpacing.sm),
                  WhatsAppRequestForm(
                    business: business,
                    onOpened: ({required String phone, required String country, String? name}) async {
                      await ref.read(reviewRequestsRepositoryProvider).add(businessId: business.id, phone: phone, country: country, name: name);
                      if (context.mounted) ref.invalidate(reviewRequestsProvider);
                    },
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  SectionHeader(title: trWatch(ref, 'getReviews.recent.title')),
                  const SizedBox(height: AppSpacing.sm),
                  ReviewRequestsList(business: business),
                ],
              ),
      ),
    );
  }
}

/// Visits to the review link in the last 7 days, and how many went on to Google.
({int visits, int wentToGoogle}) linkVisitStats(List<ReviewVisit> visits, DateTime now) {
  final since = now.subtract(const Duration(days: 7));
  final recent = visits.where((v) => v.createdAt.isAfter(since)).toList();
  return (visits: recent.length, wentToGoogle: recent.where((v) => v.openedGoogle).length);
}

/// Compact "Link visits" line under the QR card. Reads the same provider as the
/// Visits tab; hidden while loading or when it cannot be loaded.
class LinkVisitsLine extends ConsumerWidget {
  const LinkVisitsLine({super.key, this.now});

  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final visits = ref.watch(reviewVisitsProvider).value;
    if (visits == null) return const SizedBox.shrink();
    final s = linkVisitStats(visits, now ?? DateTime.now());
    return Row(
      children: [
        const Icon(Icons.visibility_outlined, size: 18, color: AppColors.muted),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Link visits this week: ${s.visits} · ${s.wentToGoogle} went to Google',
            style: const TextStyle(fontSize: AppFont.chip, color: AppColors.muted),
          ),
        ),
      ],
    );
  }
}

class _PosterCard extends ConsumerStatefulWidget {
  const _PosterCard({required this.business, this.launch, this.now});

  final Business business;
  final Future<bool> Function(Uri uri)? launch;
  final DateTime? now;

  @override
  ConsumerState<_PosterCard> createState() => _PosterCardState();
}

class _PosterCardState extends ConsumerState<_PosterCard> {
  PdfPageFormat _format = PdfPageFormat.a5;
  bool _busy = false;

  Future<void> _download() async {
    setState(() => _busy = true);
    try {
      final bytes = await buildReviewPoster(widget.business, format: _format);
      final size = _format == PdfPageFormat.a4 ? 'A4' : 'A5';
      await Printing.sharePdf(bytes: bytes, filename: 'revyne-poster-$size.pdf');
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(ref, 'getReviews.toast.posterFailed'))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.business;
    final link = Env.reviewLink(b.publicSlug);

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Poster preview — mirrors the printed PDF.
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(18)),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
              child: Column(
                children: [
                  Text(b.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: AppFont.section, fontWeight: FontWeight.w800)),
                  if (b.city != null) Text(b.city!, style: const TextStyle(color: AppColors.muted, fontSize: AppFont.chip)),
                  const SizedBox(height: 14),
                  Text(
                    'Share your experience\non Google',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: AppFont.section, fontWeight: FontWeight.w800, color: AppColors.violet, height: 1.25),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(border: Border.all(color: AppColors.line, width: 1.5), borderRadius: BorderRadius.circular(16)),
                    child: QrImageView(data: link, size: 150, backgroundColor: Colors.white),
                  ),
                  const SizedBox(height: 10),
                  const Text('Scan with your phone camera', style: TextStyle(fontWeight: FontWeight.w700, fontSize: AppFont.chip)),
                  const SizedBox(height: 10),
                  const BrandMark(size: 18),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              for (final (label, format) in [('A5', PdfPageFormat.a5), ('A4', PdfPageFormat.a4)]) ...[
                SelectChip(label: label, selected: _format == format, onTap: () => setState(() => _format = format)),
                const SizedBox(width: AppSpacing.sm),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          GradientButton(label: trWatch(ref, 'getReviews.downloadPoster'), icon: Icons.download_rounded, busy: _busy, onPressed: _download),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('copy-link-button'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: link));
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(ref, 'getReviews.toast.linkCopied'))));
                  },
                  icon: const Icon(Icons.link_rounded, size: 20),
                  label: Text(trWatch(ref, 'common.copyLink'), maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton.icon(
                  key: const ValueKey('share-link-button'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => shareReviewLink(context, b, launch: widget.launch),
                  icon: const Icon(Icons.share_rounded, size: 20),
                  label: const Text('Share', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          LinkVisitsLine(now: widget.now),
        ],
      ),
    );
  }
}

/// Opens a wa.me link. Injectable so tests can see the target without launching anything.
typedef WaLauncher = Future<bool> Function(Uri uri);

/// Records a request after WhatsApp opened. Throws if it could not be saved.
typedef RequestLogger = Future<void> Function({required String phone, required String country, String? name});

class WhatsAppRequestForm extends ConsumerStatefulWidget {
  const WhatsAppRequestForm({super.key, required this.business, this.launch, this.onOpened});

  final Business business;
  final WaLauncher? launch;

  /// Called after WhatsApp opened, to add the request to the owner's list.
  final RequestLogger? onOpened;

  @override
  ConsumerState<WhatsAppRequestForm> createState() => _WhatsAppRequestFormState();
}

class _WhatsAppRequestFormState extends ConsumerState<WhatsAppRequestForm> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  Country _country = countries.first; // India by default.

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  bool get _phoneValid => isValidNumber(_country, _phone.text);

  Future<void> _pickCountry() async {
    final code = await showCountryPicker(context, value: _country.code);
    if (code != null && mounted) setState(() => _country = countryOf(code));
  }

  Future<void> _send() async {
    if (!_phoneValid) return;
    final text = reviewRequestMessage(widget.business, customerName: _name.text);
    final to = waNumber(_country, _phone.text);
    final name = _name.text;
    final country = _country.code;
    final messenger = ScaffoldMessenger.of(context);
    final log = widget.onOpened;
    final launch = widget.launch;
    // WhatsApp opens first; the list entry is added afterwards and never blocks or undoes it.
    final ok = launch != null
        ? await launch(whatsAppUri(text, to))
        : await openWhatsApp(text, phone: to, international: true);
    if (!mounted) return;
    if (!ok) {
      messenger.showSnackBar(const SnackBar(content: Text('WhatsApp is not installed.')));
      return;
    }
    _name.clear();
    _phone.clear();
    setState(() {});
    if (log == null) return;
    try {
      await log(phone: to, country: country, name: name);
    } catch (_) {
      messenger.showSnackBar(SnackBar(content: Text(tr(ref, 'getReviews.toast.requestNotLogged'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final showError = _phone.text.trim().isNotEmpty && !_phoneValid;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(hintText: trWatch(ref, 'getReviews.customerName'), prefixIcon: const Icon(Icons.person_outline_rounded)),
          ),
          const SizedBox(height: AppSpacing.gutter),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                button: true,
                label: trWatch(ref, 'getReviews.countryAria', args: {'country': _country.name, 'dial': _country.dial}),
                excludeSemantics: true,
                child: OutlinedButton(
                  key: const ValueKey('country-code-button'),
                  onPressed: _pickCountry,
                  style: OutlinedButton.styleFrom(minimumSize: const Size(48, 54), padding: const EdgeInsets.symmetric(horizontal: 12)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.phone_outlined, size: 20, color: AppColors.muted),
                    const SizedBox(width: 6),
                    Text('+${_country.dial}', style: const TextStyle(fontSize: AppFont.cardTitle, fontWeight: FontWeight.w600, color: AppColors.ink)),
                    const Icon(Icons.expand_more, size: 18, color: AppColors.muted),
                  ]),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(hintText: 'Phone number'),
                ),
              ),
            ],
          ),
          if (showError)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(trWatch(ref, 'getReviews.numberError', args: {'digits': _country.min == _country.max ? '${_country.min}' : '${_country.min}–${_country.max}', 'country': _country.name}), style: const TextStyle(color: AppColors.danger, fontSize: AppFont.chip)),
            ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.violet50, borderRadius: BorderRadius.circular(14)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(trWatch(ref, 'getReviews.messagePreview'), style: TextStyle(fontSize: AppFont.caption, fontWeight: FontWeight.w800, color: AppColors.violet700, letterSpacing: 0.8)),
                const SizedBox(height: 6),
                Text(reviewRequestMessage(widget.business, customerName: _name.text), style: const TextStyle(fontSize: AppFont.body, height: 1.45)),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          GradientButton(label: trWatch(ref, 'getReviews.openWhatsApp'), icon: Icons.send_rounded, onPressed: _phoneValid ? _send : null),
          const SizedBox(height: AppSpacing.sm),
          Text(
            trWatch(ref, 'getReviews.pressSend'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppFont.chip, color: AppColors.muted),
          ),
        ],
      ),
    );
  }
}
