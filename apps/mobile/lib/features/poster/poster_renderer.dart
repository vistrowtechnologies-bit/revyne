// Renders a PosterSpec to a 1080 x 1080 PNG with dart:ui. Nothing here posts or uploads anything:
// the caller gets bytes and the owner still reviews and confirms in Create Post.
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
// `image` ships with the pdf package (already a dependency); only its JPEG encoder is used here.
import 'package:image/image.dart' as img;
import 'package:qr_flutter/qr_flutter.dart';

import 'poster_templates.dart';

const posterFontFamily = 'PlusJakartaSans';

/// Latin first (Plus Jakarta Sans is bundled), then Devanagari and system fallbacks.
const posterFontFallback = ['Noto Sans Devanagari', 'Kohinoor Devanagari', 'Devanagari Sangam MN', 'Mangal', 'sans-serif'];

FontWeight _fw(int w) => switch (w) { <= 500 => FontWeight.w500, <= 600 => FontWeight.w600, <= 700 => FontWeight.w700, _ => FontWeight.w800 };

TextStyle _style(int weight, double px, Color color, {double? height}) => TextStyle(
      fontFamily: posterFontFamily,
      fontFamilyFallback: posterFontFallback,
      fontWeight: _fw(weight),
      fontSize: px,
      color: color,
      height: height,
      leadingDistribution: TextLeadingDistribution.even,
    );

/// Width of [text] as the text engine lays it out (uses the bundled font plus system fallback).
double measurePosterText(String text, int weight, double px) {
  if (text.isEmpty) return 0;
  final tp = TextPainter(text: TextSpan(text: text, style: _style(weight, px, const Color(0xFF000000))), textDirection: TextDirection.ltr, maxLines: 1)..layout();
  final w = tp.width;
  tp.dispose();
  return w;
}

/// Decodes picked bytes (any size) to a drawable image, capped at 2048 px on the long side.
Future<ui.Image> decodePosterImage(Uint8List bytes) async {
  var codec = await ui.instantiateImageCodec(bytes);
  var img = (await codec.getNextFrame()).image;
  final long = math.max(img.width, img.height);
  if (long > 2048) {
    final s = 2048 / long;
    codec.dispose();
    img.dispose();
    codec = await ui.instantiateImageCodec(bytes, targetWidth: (img.width * s).round(), targetHeight: (img.height * s).round());
    img = (await codec.getNextFrame()).image;
  }
  codec.dispose();
  return img;
}

/// Google's photo rules: JPG or PNG, 10 KB to 5 MB.
const posterMinBytes = 10 * 1024;
const posterMaxBytes = 5 * 1024 * 1024;

/// JPEG qualities tried, in order, when the PNG is over 5 MB (85 first, like the web re-encode).
const posterJpegQualities = [85, 70, 55];

/// True when [b] starts with the PNG signature.
bool isPngBytes(Uint8List b) => b.length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47;

/// Thrown when the finished image cannot land between 10 KB and 5 MB.
class PosterSizeException implements Exception {
  const PosterSizeException();
  String get message => 'The image came out an unusable size. Try a different photo or style.';
  @override
  String toString() => message;
}

/// Pure size rule, same as the web: PNG first; if it is over 5 MB, re-encode as JPEG (still 1080 x 1080)
/// via [toJpeg] and hand back png:false. Throws [PosterSizeException] unless the result is 10 KB to 5 MB.
Future<({Uint8List bytes, bool png})> fitPosterOutput(Uint8List png, Future<Uint8List> Function(int quality) toJpeg) async {
  var bytes = png;
  var isPng = true;
  if (bytes.length > posterMaxBytes) {
    for (final q in posterJpegQualities) {
      bytes = await toJpeg(q);
      isPng = false;
      if (bytes.length <= posterMaxBytes) break;
    }
  }
  // A very plain poster can encode below 10 KB; pad the PNG with a harmless text chunk so Google accepts it.
  if (isPng && bytes.length < posterMinBytes && isPngBytes(bytes)) bytes = padPng(bytes, posterMinBytes);
  if (bytes.length > posterMaxBytes || bytes.length < posterMinBytes) throw const PosterSizeException();
  return (bytes: bytes, png: isPng);
}

int _crc32(List<int> data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (c >> 1) ^ 0xEDB88320 : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}

/// Returns [png] grown to at least [minBytes] by a `tEXt` chunk before IEND (decoders ignore it).
Uint8List padPng(Uint8List png, int minBytes) {
  const overhead = 12 + 8; // chunk header + crc, and the "Comment\0" keyword
  if (png.length >= minBytes || png.length < 20) return png;
  final textLen = minBytes - png.length - overhead + 1; // +1 keeps us safely at or above the minimum
  final data = <int>[...'tEXt'.codeUnits, ...'Comment'.codeUnits, 0, ...List.filled(textLen, 0x20)];
  final dataLen = data.length - 4;
  final crc = _crc32(data);
  final chunk = <int>[
    (dataLen >> 24) & 255, (dataLen >> 16) & 255, (dataLen >> 8) & 255, dataLen & 255,
    ...data,
    (crc >> 24) & 255, (crc >> 16) & 255, (crc >> 8) & 255, crc & 255,
  ];
  final iend = png.length - 12; // IEND is always the last 12 bytes
  return Uint8List.fromList([...png.sublist(0, iend), ...chunk, ...png.sublist(iend)]);
}

/// Renders the poster to a valid 1080 x 1080 image within Google's size rules: PNG, or JPEG quality 85
/// when the PNG would be over 5 MB. Nothing is posted or uploaded. Check [isPngBytes] for the format.
Future<Uint8List> renderPoster(PosterSpec spec, {ui.Image? logo, ui.Image? photo}) async {
  final (png, image) = await _renderToImage(spec, logo: logo, photo: photo);
  try {
    final out = await fitPosterOutput(png, (q) async {
      final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (raw == null) throw StateError('Could not make the image.');
      final src = img.Image.fromBytes(width: image.width, height: image.height, bytes: raw.buffer, numChannels: 4, order: img.ChannelOrder.rgba);
      return Uint8List.fromList(img.encodeJpg(src, quality: q));
    });
    return out.bytes;
  } finally {
    image.dispose();
  }
}

/// Renders the poster to raw PNG bytes (no size rule). [logo] / [photo] are the owner's own pictures (null = not supplied).
Future<Uint8List> renderPosterPng(PosterSpec spec, {ui.Image? logo, ui.Image? photo}) async {
  final (png, image) = await _renderToImage(spec, logo: logo, photo: photo);
  image.dispose();
  return png;
}

Future<(Uint8List, ui.Image)> _renderToImage(PosterSpec spec, {ui.Image? logo, ui.Image? photo}) async {
  final s = spec.copyWith(hasLogo: logo != null, hasPhoto: photo != null);
  final layout = layoutPoster(s, measurePosterText);
  final rec = ui.PictureRecorder();
  final canvas = ui.Canvas(rec, const ui.Rect.fromLTWH(0, 0, posterSize, posterSize));
  paintPoster(canvas, layout, link: s.link.trim(), logo: logo, photo: photo);
  final picture = rec.endRecording();
  final image = await picture.toImage(posterSize.toInt(), posterSize.toInt());
  picture.dispose();
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) {
    image.dispose();
    throw StateError('Could not make the image.');
  }
  return (data.buffer.asUint8List(), image);
}

void _violetGradient(ui.Canvas c) {
  final p = ui.Paint()
    ..shader = ui.Gradient.linear(ui.Offset.zero, const ui.Offset(posterSize, posterSize), const [Color(0xFF7B4BF0), Color(0xFF391698)]);
  c.drawRect(const ui.Rect.fromLTWH(0, 0, posterSize, posterSize), p);
}

void _cover(ui.Canvas c, ui.Image im, ui.Rect box) {
  final sc = math.max(box.width / im.width, box.height / im.height);
  final dw = im.width * sc, dh = im.height * sc;
  c.save();
  c.clipRect(box);
  c.drawImageRect(im, ui.Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()), ui.Rect.fromLTWH(box.left + (box.width - dw) / 2, box.top + (box.height - dh) / 2, dw, dh), ui.Paint()..filterQuality = ui.FilterQuality.high);
  c.restore();
}

void _contain(ui.Canvas c, ui.Image im, ui.Rect box) {
  final sc = math.min(box.width / im.width, box.height / im.height);
  final dw = im.width * sc, dh = im.height * sc;
  c.drawImageRect(im, ui.Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()), ui.Rect.fromLTWH(box.left + (box.width - dw) / 2, box.top + (box.height - dh) / 2, dw, dh), ui.Paint()..filterQuality = ui.FilterQuality.high);
}

void _background(ui.Canvas c, PosterStyle style, ui.Image? photo) {
  const full = ui.Rect.fromLTWH(0, 0, posterSize, posterSize);
  switch (style) {
    case PosterStyle.classic:
      _violetGradient(c);
      c.drawRRect(ui.RRect.fromRectAndRadius(const ui.Rect.fromLTWH(56, 56, posterSize - 112, posterSize - 112), const ui.Radius.circular(56)), ui.Paint()..color = const Color(0xFFFFFFFF));
    case PosterStyle.bold:
      _violetGradient(c);
      final soft = ui.Paint()..color = const Color(0x12FFFFFF);
      c.drawCircle(const ui.Offset(posterSize - 80, 120), 330, soft);
      c.drawCircle(const ui.Offset(60, posterSize - 40), 260, soft);
    case PosterStyle.photo:
      if (photo != null) {
        _cover(c, photo, full);
      } else {
        _violetGradient(c);
      }
      c.drawRect(
        full,
        ui.Paint()..shader = ui.Gradient.linear(const ui.Offset(0, posterSize * 0.25), const ui.Offset(0, posterSize), const [Color(0x000A061C), Color(0xE00A061C)]),
      );
    case PosterStyle.light:
      c.drawRect(full, ui.Paint()..color = const Color(0xFFF7F6FC));
      c.drawRect(const ui.Rect.fromLTWH(0, 0, 24, posterSize), ui.Paint()..color = const Color(0xFF6334E2));
  }
}

void _plate(ui.Canvas c, ui.Rect r, double radius, {bool shadow = false}) {
  final rr = ui.RRect.fromRectAndRadius(r, ui.Radius.circular(radius));
  if (shadow) c.drawRRect(rr, ui.Paint()..color = const Color(0x2E16112E)..maskFilter = const ui.MaskFilter.blur(ui.BlurStyle.normal, 12));
  c.drawRRect(rr, ui.Paint()..color = const Color(0xFFFFFFFF));
}

/// Same drawing as the web `drawQr`: square modules, error correction M, 4-module quiet zone on white.
void _drawQr(ui.Canvas c, String link, ui.Rect box, Color dark) {
  final qr = QrCode.fromData(data: link, errorCorrectLevel: QrErrorCorrectLevel.M);
  final n = qr.moduleCount;
  const quiet = 4;
  final cell = (box.width / (n + quiet * 2)).floorToDouble();
  final total = cell * (n + quiet * 2);
  final ox = box.left + ((box.width - total) / 2).roundToDouble();
  final oy = box.top + ((box.height - total) / 2).roundToDouble();
  c.drawRect(ui.Rect.fromLTWH(ox, oy, total, total), ui.Paint()..color = const Color(0xFFFFFFFF));
  final painter = QrPainter.withQr(
    qr: qr,
    gapless: true,
    eyeStyle: QrEyeStyle(eyeShape: QrEyeShape.square, color: dark),
    dataModuleStyle: QrDataModuleStyle(dataModuleShape: QrDataModuleShape.square, color: dark),
  );
  c.save();
  c.translate(ox + quiet * cell, oy + quiet * cell);
  painter.paint(c, ui.Size(cell * n, cell * n));
  c.restore();
}

void _text(ui.Canvas c, PosterItem it) {
  final f = it.text!;
  var y = it.rect.top;
  for (final line in f.lines) {
    final tp = TextPainter(text: TextSpan(text: line, style: _style(it.weight, f.size, it.color, height: f.lineH / f.size)), textDirection: TextDirection.ltr, maxLines: 1)..layout();
    final x = it.centered ? it.rect.center.dx - tp.width / 2 : it.rect.left;
    tp.paint(c, ui.Offset(x, y));
    tp.dispose();
    y += f.lineH;
  }
}

/// Paints a laid-out poster onto [canvas] (1080 x 1080). Exposed so it can be drawn without encoding.
void paintPoster(ui.Canvas canvas, PosterLayout layout, {String link = '', ui.Image? logo, ui.Image? photo}) {
  _background(canvas, layout.style, photo);
  for (final it in layout.items) {
    switch (it.kind) {
      case PosterItemKind.logo:
        if (it.plate != null) _plate(canvas, it.plate!, it.plateRadius, shadow: it.shadow);
        if (logo != null) _contain(canvas, logo, it.rect.deflate(it.logoPad));
      case PosterItemKind.qr:
        if (it.plate != null) _plate(canvas, it.plate!, it.plateRadius);
        _drawQr(canvas, link, it.rect, it.color);
      case PosterItemKind.name || PosterItemKind.city || PosterItemKind.headline || PosterItemKind.phone || PosterItemKind.qrCaption:
        _text(canvas, it);
    }
  }
}
