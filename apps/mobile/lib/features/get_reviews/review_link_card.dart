import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/env.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/ui.dart';
import '../business/business.dart';

/// Message shared with customers on WhatsApp. Asks for honest feedback only —
/// no incentives, no pressure (Google review policy).
String reviewRequestMessage(Business business, {String? customerName}) {
  final name = customerName?.trim() ?? '';
  return 'Namaste${name.isEmpty ? '' : ' $name'}! Thank you for visiting ${business.name}. '
      'We\'d love to hear about your experience: ${Env.reviewLink(business.publicSlug)}';
}

/// The wa.me link. [digits] is the full international number (dial code included), or empty.
Uri whatsAppUri(String text, String digits) => Uri.parse('https://wa.me/$digits?text=${Uri.encodeComponent(text)}');

/// wa.me share link with no recipient: the owner picks the chat in WhatsApp.
/// Same friendly line as the request message, plus the review link. No star-asking.
Uri shareReviewLinkUri(Business business) =>
    Uri.https('wa.me', '/', {'text': reviewRequestMessage(business)});

/// Shares the review link through WhatsApp. If WhatsApp cannot be opened, the link is
/// copied instead and a SnackBar says so. Returns true when WhatsApp opened.
Future<bool> shareReviewLink(
  BuildContext context,
  Business business, {
  Future<bool> Function(Uri uri)? launch,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  var ok = false;
  try {
    final uri = shareReviewLinkUri(business);
    ok = launch != null ? await launch(uri) : await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    ok = false;
  }
  if (!ok) {
    await Clipboard.setData(ClipboardData(text: Env.reviewLink(business.publicSlug)));
    messenger.showSnackBar(const SnackBar(content: Text('Could not open WhatsApp. Link copied instead.')));
  }
  return ok;
}

/// Opens WhatsApp with [text]. [phone] is an Indian mobile number (91 is added to 10 digits)
/// unless [international] is true, when it is already the full number with its dial code.
Future<bool> openWhatsApp(String text, {String? phone, bool international = false}) {
  final digits = phone?.replaceAll(RegExp(r'\D'), '') ?? '';
  final to = digits.isEmpty ? '' : (!international && digits.length == 10 ? '91$digits' : digits);
  return launchUrl(whatsAppUri(text, to), mode: LaunchMode.externalApplication);
}

/// QR code + link for the business's customer review page, with copy/share.
class ReviewLinkCard extends StatelessWidget {
  const ReviewLinkCard({super.key, required this.business});

  final Business business;

  @override
  Widget build(BuildContext context) {
    final link = Env.reviewLink(business.publicSlug);

    return AppCard(
      child: Column(
        children: [
          QrImageView(data: link, size: 200, backgroundColor: Colors.white),
          const SizedBox(height: AppSpacing.sm),
          SelectableText(link, textAlign: TextAlign.center, style: const TextStyle(fontSize: AppFont.chip, color: AppColors.onSurfaceVariant)),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: link));
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Link copied')));
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('Copy'),
                ),
              ),
              const SizedBox(width: AppSpacing.gutter),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    final ok = await openWhatsApp(reviewRequestMessage(business));
                    if (!ok && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('WhatsApp is not installed.')));
                    }
                  },
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('WhatsApp'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
