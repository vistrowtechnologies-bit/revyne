// Poster studio: the pure layout model. Port of the web templates (lib/posters/templates.ts + text.ts).
//
// Everything here is plain Dart (no canvas, no device): given what the owner supplied and a text
// measuring function it returns the exact boxes and fitted text lines to draw. Every element is
// laid out only if the owner supplied it: no placeholder labels, no invented offers, prices or
// claims. The only fixed wording is the QR caption, a plain instruction that never asks for a rating.
import 'dart:math' as math;
import 'dart:ui' show Color, Rect;

import 'package:flutter/widgets.dart' show StringCharacters;

const double posterSize = 1080;

/// Plain instruction under the QR code. Never asks for a rating.
const posterQrCaption = 'Scan to share your experience on Google';

/// Caption under the QR on the photo style.
const posterQrCaptionShort = 'Scan to review us';

const _violet = Color(0xFF6334E2);
const _ink = Color(0xFF16112E);
const _muted = Color(0xFF5B5575);

enum PosterStyle {
  classic('Classic', 'poster.tpl.classic'),
  bold('Bold', 'poster.tpl.bold'),
  photo('Photo', 'poster.tpl.photo', needsPhoto: true),
  light('Light', 'poster.tpl.light');

  const PosterStyle(this.label, this.key, {this.needsPhoto = false});
  final String label;

  /// i18n key of [label].
  final String key;
  final bool needsPhoto;
}

/// What the owner supplied. Empty string / false means "not supplied, do not draw".
class PosterSpec {
  const PosterSpec({
    this.style = PosterStyle.classic,
    this.name = '',
    this.city = '',
    this.headline = '',
    this.phone = '',
    this.link = '',
    this.hasLogo = false,
    this.hasPhoto = false,
  });

  final PosterStyle style;
  final String name;
  final String city;

  /// The line the owner typed. Empty draws nothing.
  final String headline;

  /// Empty unless the owner switched the phone number on.
  final String phone;

  /// Review link; empty draws no QR.
  final String link;
  final bool hasLogo;
  final bool hasPhoto;

  PosterSpec copyWith({PosterStyle? style, String? name, String? city, String? headline, String? phone, String? link, bool? hasLogo, bool? hasPhoto}) => PosterSpec(
        style: style ?? this.style,
        name: name ?? this.name,
        city: city ?? this.city,
        headline: headline ?? this.headline,
        phone: phone ?? this.phone,
        link: link ?? this.link,
        hasLogo: hasLogo ?? this.hasLogo,
        hasPhoto: hasPhoto ?? this.hasPhoto,
      );

  /// Same spec with every text field trimmed.
  PosterSpec trimmed() => copyWith(name: name.trim(), city: city.trim(), headline: headline.trim(), phone: phone.trim(), link: link.trim());
}

/// Width in pixels of [text] at font [weight] (500..800) and size [px].
typedef TextMeasurer = double Function(String text, int weight, double px);

final _ws = RegExp(r'\s+|\S+');
final _blank = RegExp(r'^\s*$');
final _onlyPunct = RegExp(r'^\p{P}+$', unicode: true);
final _isSpace = RegExp(r'^\s+$');

const _viramas = {0x094D, 0x09CD, 0x0ACD, 0x0B4D, 0x0BCD, 0x0C4D, 0x0CCD, 0x0D4D};

/// Grapheme clusters of [s], with a conjunct kept whole: a cluster that ends in a virama (the
/// "halant" that joins consonants, e.g. the ष् of ष्ट) is merged with the cluster after it, so a
/// line can never break in the middle of a Devanagari conjunct whatever the Unicode tables say.
List<String> posterClusters(String s) {
  final out = <String>[];
  var joinNext = false;
  for (final g in s.characters) {
    if (joinNext && out.isNotEmpty) {
      out[out.length - 1] += g;
    } else {
      out.add(g);
    }
    joinNext = _viramas.contains(g.codeUnitAt(g.length - 1));
  }
  return out;
}

/// Greedy wrap by word. A single word wider than the box is broken at grapheme-cluster
/// boundaries only, so Devanagari conjuncts and vowel signs are never split.
List<String> wrapText(TextMeasurer m, String text, int weight, double px, double maxW) {
  final lines = <String>[];
  double w(String s) => m(s, weight, px);
  for (final para in text.replaceAll('\r', '').split('\n')) {
    var line = '';
    void push() {
      if (!_blank.hasMatch(line)) lines.add(line.trim());
      line = '';
    }

    for (final match in _ws.allMatches(para)) {
      final word = match.group(0)!;
      // Closing punctuation (e.g. the Hindi danda) never starts a line.
      if (line.isNotEmpty && _onlyPunct.hasMatch(word)) {
        line += word;
        continue;
      }
      if (w(line + word) <= maxW) {
        line += word;
        continue;
      }
      push();
      if (_isSpace.hasMatch(word)) continue;
      if (w(word.trim()) <= maxW) {
        line = word.trimLeft();
        continue;
      }
      for (final g in posterClusters(word)) {
        if (line.isNotEmpty && w(line + g) > maxW) push();
        line += g;
      }
    }
    push();
  }
  return lines;
}

class FittedText {
  const FittedText(this.lines, this.size, this.lineH);
  final List<String> lines;
  final double size;
  final double lineH;
  double get height => lines.length * lineH;
}

/// Largest size in [minPx, maxPx] whose wrapped text fits maxW x maxH and maxLines.
/// If even minPx does not fit, the text is cut with an ellipsis rather than overflowing.
FittedText fitText(TextMeasurer m, String text, int weight, double maxPx, double minPx, double maxW, double maxH, int maxLines, [double lh = 1.18]) {
  for (var px = maxPx; px >= minPx; px -= 2) {
    final lines = wrapText(m, text, weight, px, maxW);
    if (lines.length <= maxLines && lines.length * px * lh <= maxH) return FittedText(lines, px, px * lh);
  }
  var lines = wrapText(m, text, weight, minPx, maxW);
  final cap = math.max(1, math.min(maxLines, (maxH / (minPx * lh)).floor()));
  if (lines.length > cap) {
    lines = lines.sublist(0, cap);
    final last = posterClusters(lines[cap - 1]);
    while (last.isNotEmpty && m('${last.join()}…', weight, minPx) > maxW) {
      last.removeLast();
    }
    lines[cap - 1] = '${last.join().trimRight()}…';
  }
  return FittedText(lines, minPx, minPx * lh);
}

enum PosterItemKind { logo, name, city, headline, qr, qrCaption, phone }

/// One thing to draw. Text items carry already-wrapped lines; the renderer only paints.
class PosterItem {
  const PosterItem({required this.kind, required this.rect, this.text, this.weight = 700, this.centered = false, this.color = _ink, this.plate, this.plateRadius = 0, this.logoPad = 0, this.shadow = false});

  final PosterItemKind kind;

  /// Logo box, QR square, or the text block (x = left edge of the text column, width = its width).
  final Rect rect;
  final FittedText? text;
  final int weight;
  final bool centered;
  final Color color;

  /// White rounded plate behind a logo or QR (null = none).
  final Rect? plate;
  final double plateRadius;
  final double logoPad;
  final bool shadow;
}

class PosterLayout {
  const PosterLayout(this.style, this.items, this.scale);
  final PosterStyle style;
  final List<PosterItem> items;

  /// Scale the text stack ended up at (1 = largest).
  final double scale;

  bool has(PosterItemKind k) => items.any((i) => i.kind == k);
  Iterable<PosterItem> of(PosterItemKind k) => items.where((i) => i.kind == k);

  /// Every line of text that will be drawn, in order.
  List<String> get allText => [for (final i in items) ...?i.text?.lines];
}

/// Per-style colours as the web templates define them.
class PosterLook {
  const PosterLook({required this.x, required this.w, required this.center, required this.name, required this.sub, required this.head, required this.plate, this.qrDark = _ink});
  final double x;
  final double w;
  final bool center;
  final Color name;
  final Color sub;
  final Color head;
  final bool plate;
  final Color qrDark;
}

const _looks = <PosterStyle, PosterLook>{
  PosterStyle.classic: PosterLook(x: 140, w: posterSize - 280, center: true, name: _ink, sub: _muted, head: _violet, plate: false),
  PosterStyle.bold: PosterLook(x: 110, w: posterSize - 220, center: true, name: Color(0xFFFFFFFF), sub: Color(0xD1FFFFFF), head: Color(0xFFE8E2F9), plate: true),
  PosterStyle.light: PosterLook(x: 110, w: posterSize - 220, center: false, name: _ink, sub: _muted, head: _violet, plate: true),
};

PosterLook posterLook(PosterStyle s) => _looks[s] ?? _looks[PosterStyle.classic]!;

typedef _Place = List<PosterItem> Function(double y);

class _Block {
  _Block(this.h, this.place);
  final double h;
  final _Place place;
}

({List<_Block> list, double total}) _blocks(TextMeasurer m, PosterSpec p, PosterLook look, double s, bool withQr, bool withLogo) {
  final list = <_Block>[];
  final gap = (30 * s).roundToDouble();
  final cx = look.center ? look.x + look.w / 2 : look.x;
  PosterItem textItem(PosterItemKind k, FittedText f, int weight, Color c, double y) =>
      PosterItem(kind: k, rect: Rect.fromLTWH(look.x, y, look.w, f.height), text: f, weight: weight, centered: look.center, color: c);

  if (withLogo) {
    final box = (170 * s).roundToDouble();
    list.add(_Block(box, (y) {
      final x = look.center ? cx - box / 2 : look.x;
      final r = Rect.fromLTWH(x, y, box, box);
      return [PosterItem(kind: PosterItemKind.logo, rect: r, plate: look.plate ? r : null, plateRadius: 32, logoPad: look.plate ? 14 : 0, shadow: look.plate)];
    }));
  }
  if (p.name.isNotEmpty) {
    final nm = fitText(m, p.name, 800, 76 * s, 30, look.w, 200 * s, 2);
    list.add(_Block(nm.height, (y) => [textItem(PosterItemKind.name, nm, 800, look.name, y)]));
  }
  if (p.city.isNotEmpty) {
    final c = fitText(m, p.city, 600, 36 * s, 22, look.w, 60 * s, 1);
    list.add(_Block(c.lineH, (y) => [textItem(PosterItemKind.city, c, 600, look.sub, y)]));
  }
  if (p.headline.isNotEmpty) {
    final hd = fitText(m, p.headline, 800, 68 * s, 28, look.w, 270 * s, 4, 1.2);
    list.add(_Block(hd.height, (y) => [textItem(PosterItemKind.headline, hd, 800, look.head, y)]));
  }
  if (withQr && p.link.isNotEmpty) {
    final q = (330 * s).roundToDouble();
    final cap = fitText(m, posterQrCaption, 600, 28 * s, 20, look.w, 80, 2);
    list.add(_Block(q + 14 + cap.height + 24, (y0) {
      final y = y0 + 12; // room for the plate edge
      final x = look.center ? cx - q / 2 : look.x;
      return [
        PosterItem(kind: PosterItemKind.qr, rect: Rect.fromLTWH(x, y, q, q), plate: Rect.fromLTWH(x - 6, y - 6, q + 12, q + 12), plateRadius: 28, color: look.qrDark),
        PosterItem(kind: PosterItemKind.qrCaption, rect: Rect.fromLTWH(look.x, y + q + 14, look.w, cap.height), text: cap, weight: 600, centered: look.center, color: look.sub),
      ];
    }));
  }
  if (p.phone.isNotEmpty) {
    final ph = fitText(m, p.phone, 700, 38 * s, 24, look.w, 60, 1);
    list.add(_Block(ph.lineH, (y) => [textItem(PosterItemKind.phone, ph, 700, look.name, y)]));
  }
  final total = list.fold<double>(0, (a, b) => a + b.h) + gap * math.max(0, list.length - 1);
  return (list: list, total: total);
}

/// Shrinks the whole stack until it fits the height, then places it (vertically centred or bottom aligned).
(List<PosterItem>, double) _stack(TextMeasurer m, PosterSpec p, PosterLook look, double top, double maxH, {required bool bottom, bool withQr = true, bool withLogo = true}) {
  var s = 1.0;
  var b = _blocks(m, p, look, s, withQr, withLogo);
  while (b.total > maxH && s > 0.5) {
    s = ((s - 0.05) * 100).round() / 100;
    b = _blocks(m, p, look, s, withQr, withLogo);
  }
  final gap = (30 * s).roundToDouble();
  var y = bottom ? top + math.max(0, maxH - b.total) : top + math.max(0, (maxH - b.total) / 2);
  final out = <PosterItem>[];
  for (final bl in b.list) {
    out.addAll(bl.place(y));
    y += bl.h + gap;
  }
  return (out, s);
}

/// Boxes and fitted text for [spec] in its style. Pure: needs only a text measurer.
PosterLayout layoutPoster(PosterSpec spec, TextMeasurer m) {
  final p = spec.trimmed();
  switch (p.style) {
    case PosterStyle.classic:
    case PosterStyle.bold:
    case PosterStyle.light:
      final look = posterLook(p.style);
      final top = switch (p.style) { PosterStyle.classic => 110.0, PosterStyle.bold => 90.0, _ => 100.0 };
      final maxH = switch (p.style) { PosterStyle.classic => posterSize - 220, PosterStyle.bold => posterSize - 180, _ => posterSize - 200 };
      final (items, s) = _stack(m, p, look, top, maxH, bottom: false, withLogo: p.hasLogo);
      return PosterLayout(p.style, items, s);
    case PosterStyle.photo:
      final hasQr = p.link.isNotEmpty;
      const q = 280.0;
      final textW = hasQr ? posterSize - 120 - q - 50 : posterSize - 120;
      final look = PosterLook(x: 60, w: textW, center: false, name: const Color(0xFFFFFFFF), sub: const Color(0xD9FFFFFF), head: const Color(0xFFFFFFFF), plate: false);
      final items = <PosterItem>[];
      // The logo, if any, sits top-left on a plate.
      if (p.hasLogo) {
        items.add(PosterItem(kind: PosterItemKind.logo, rect: Rect.fromLTWH(60, 60, 150, 150), plate: Rect.fromLTWH(60, 60, 150, 150), plateRadius: 30, logoPad: 12, shadow: true));
      }
      final (stack, s) = _stack(m, p, look, 260, posterSize - 260 - 60, bottom: true, withQr: false, withLogo: false);
      items.addAll(stack);
      if (hasQr) {
        const x = posterSize - 60 - q, y = posterSize - 60 - q - 62;
        final cap = fitText(m, posterQrCaptionShort, 700, 28, 20, q, 40, 1);
        items.add(PosterItem(kind: PosterItemKind.qr, rect: Rect.fromLTWH(x, y, q, q), plate: Rect.fromLTWH(x - 14, y - 14, q + 28, q + 28 + 62), plateRadius: 30, color: _ink));
        items.add(PosterItem(kind: PosterItemKind.qrCaption, rect: Rect.fromLTWH(x, y + q + 10, q, cap.height), text: cap, weight: 700, centered: true, color: _ink));
      }
      return PosterLayout(p.style, items, s);
  }
}
