// Illustrative sample replies for the reply settings sheet. Fixed text, never
// sent and never an AI draft. Chosen by business category and star group.
import 'reply_settings.dart';

enum SampleCategory { beauty, food, health, retail, generic }

/// Simple lowercase "contains" rules on Business.category. Health is checked
/// first, then beauty, food and retail; anything else (or null) is generic.
SampleCategory sampleCategoryFor(String? category) {
  final c = (category ?? '').toLowerCase();
  bool has(List<String> words) => words.any(c.contains);
  if (has(['clinic', 'health', 'doctor', 'dental', 'dentist', 'hospital', 'pharmacy', 'physio'])) {
    return SampleCategory.health;
  }
  if (has(['salon', 'beauty', 'barber', 'hair', 'makeup', 'nail'])) {
    return SampleCategory.beauty;
  }
  if (has(['restaurant', 'cafe', 'café', 'food', 'bakery', 'kitchen', 'coffee', 'dhaba', 'sweets'])) {
    return SampleCategory.food;
  }
  if (has(['shop', 'store', 'retail', 'cloth', 'garment', 'boutique', 'jewel', 'electronic', 'optical'])) {
    return SampleCategory.retail;
  }
  return SampleCategory.generic;
}

// Four sentences each, so the length setting (1 to 4 sentences) still applies.
// 1 to 2 stars: calm, apologetic, offers to fix it, no refunds or freebies.
const Map<SampleCategory, Map<ReplyGroup, List<String>>> _templates = {
  SampleCategory.beauty: {
    ReplyGroup.high: [
      'Thank you so much for your kind words!',
      'We are delighted you loved your look at {name}.',
      'Our stylists will be thrilled to hear it.',
      'We cannot wait to see you again for your next appointment.',
    ],
    ReplyGroup.low: [
      'We are sorry your visit to {name} did not turn out the way you hoped.',
      'Thank you for telling us, and we will look into it with our team.',
      'We would like to put it right, so please call us and we will fix it together.',
      'Your feedback helps us do better.',
    ],
  },
  SampleCategory.food: {
    ReplyGroup.high: [
      'Thank you so much for the lovely review!',
      'We are so happy you enjoyed your meal at {name}.',
      'Our kitchen team will be delighted to hear it.',
      'We look forward to serving you again soon.',
    ],
    ReplyGroup.low: [
      'We are sorry your meal at {name} was not up to the mark.',
      'Thank you for letting us know, and we will talk to our kitchen and service team.',
      'We would like to make this right, so please reach out to us directly.',
      'We hope to earn another chance to serve you well.',
    ],
  },
  SampleCategory.health: {
    ReplyGroup.high: [
      'Thank you for your kind feedback.',
      'We are glad you felt well looked after at {name}.',
      'Your trust means a great deal to our team.',
      'Please do reach out whenever you need us.',
    ],
    ReplyGroup.low: [
      'We are sorry your visit to {name} was not a good experience.',
      'Thank you for telling us, and we take your concerns seriously.',
      'Please contact our team directly so we can understand what happened and help.',
      'We are grateful for the chance to improve.',
    ],
  },
  SampleCategory.retail: {
    ReplyGroup.high: [
      'Thank you so much for shopping with us!',
      'We are glad you were happy with your purchase from {name}.',
      'Your review means a lot to our small team.',
      'We hope to see you in the store again soon.',
    ],
    ReplyGroup.low: [
      'We are sorry your experience at {name} fell short.',
      'Thank you for telling us, and we will look into what went wrong.',
      'Please get in touch with us directly so we can sort this out for you.',
      'We want every customer to leave happy, and we will work on it.',
    ],
  },
  SampleCategory.generic: {
    ReplyGroup.high: [
      'Thank you so much for your kind words!',
      'We are really glad you had a good experience with {name}.',
      'Your feedback means a lot to our team.',
      'We look forward to working with you again.',
    ],
    ReplyGroup.low: [
      'We are sorry to hear about your experience with {name}.',
      'Thank you for telling us, and we will look into it right away.',
      'Please contact us directly so we can understand and fix the problem.',
      'We appreciate the chance to improve.',
    ],
  },
};

const Map<ReplyLength, int> _sentences = {
  ReplyLength.ultraShort: 1,
  ReplyLength.short: 2,
  ReplyLength.medium: 3,
  ReplyLength.long: 4,
  ReplyLength.auto: 3,
};

/// The sample for a category and star group with the business name inserted.
/// [length] picks how many sentences are shown (Automatic = 3).
String categorySampleReply({
  required String? category,
  required ReplyGroup group,
  required String businessName,
  ReplyLength length = ReplyLength.auto,
}) {
  final lines = _templates[sampleCategoryFor(category)]![group]!;
  return lines
      .take(_sentences[length]!)
      .map((s) => s.replaceAll('{name}', businessName))
      .join(' ');
}
