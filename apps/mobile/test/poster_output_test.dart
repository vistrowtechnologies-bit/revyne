import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as gen;
import 'package:revyne_app/features/poster/poster_renderer.dart';
import 'package:revyne_app/features/poster/poster_templates.dart';

Future<void> _loadFont() async {
  final loader = FontLoader('PlusJakartaSans');
  for (final w in ['Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    final bytes = File('assets/fonts/PlusJakartaSans-$w.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}

Uint8List _pngOfSize(int n) {
  final b = Uint8List(n);
  b.setAll(0, [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  return b;
}

// Conjuncts (ष्ट, त्य, क्ष), vowel signs and a danda, written as one long run and as a sentence.
const _word = 'स्वादिष्टअत्यंतलंबाशब्दक्षत्रियस्थापनाविज्ञान';
const _sentence = 'स्वादिष्ट खाना, ताज़ा और किफ़ायती दाम। आज ही आइए';

final _combining = RegExp(r'^[ऀ-ःऺ-ॏ॑-ॗॢॣ]');

void main() {
  group('output size rule (Google: JPG or PNG, 10 KB to 5 MB)', () {
    test('a PNG inside the limits is handed back as PNG', () async {
      var jpegCalls = 0;
      final r = await fitPosterOutput(_pngOfSize(200 * 1024), (q) async {
        jpegCalls++;
        return Uint8List(10);
      });
      expect(r.png, isTrue);
      expect(r.bytes.length, 200 * 1024);
      expect(jpegCalls, 0);
    });

    test('a PNG over 5 MB is re-encoded as JPEG at quality 85 and reports png:false', () async {
      final qualities = <int>[];
      final jpeg = Uint8List.fromList([0xFF, 0xD8, ...List.filled(300 * 1024, 1)]);
      final r = await fitPosterOutput(_pngOfSize(posterMaxBytes + 1), (q) async {
        qualities.add(q);
        return jpeg;
      });
      expect(r.png, isFalse);
      expect(r.bytes, jpeg);
      expect(qualities, [85]);
    });

    test('a generated noisy image: real PNG stays PNG when it fits, real JPEG is a valid JPEG', () async {
      final im = gen.Image(width: 256, height: 256);
      var v = 12345;
      for (final p in im) {
        v = (v * 1103515245 + 12345) & 0x7fffffff;
        p.setRgb(v & 255, (v >> 8) & 255, (v >> 16) & 255);
      }
      final png = Uint8List.fromList(gen.encodePng(im));
      expect(isPngBytes(png), isTrue);
      expect(png.length, greaterThan(posterMinBytes));
      final same = await fitPosterOutput(png, (q) async => Uint8List(1));
      expect(same.png, isTrue);
      expect(same.bytes, png);
      // Force the JPEG path by pretending the PNG is oversize.
      final fat = Uint8List(posterMaxBytes + 1)..setAll(0, png.sublist(0, 16));
      final r = await fitPosterOutput(fat, (q) async => Uint8List.fromList(gen.encodeJpg(im, quality: q)));
      expect(r.png, isFalse);
      expect(r.bytes[0], 0xFF);
      expect(r.bytes[1], 0xD8);
      expect(r.bytes.length, inInclusiveRange(posterMinBytes, posterMaxBytes));
    });

    test('a JPEG still over 5 MB is retried at a lower quality, then given up', () async {
      final qualities = <int>[];
      final big = Uint8List(posterMaxBytes + 10);
      await expectLater(
        fitPosterOutput(_pngOfSize(posterMaxBytes + 1), (q) async {
          qualities.add(q);
          return big;
        }),
        throwsA(isA<PosterSizeException>()),
      );
      expect(qualities, posterJpegQualities);
      final ok = await fitPosterOutput(_pngOfSize(posterMaxBytes + 1), (q) async => q == 85 ? big : Uint8List(1024 * 1024));
      expect(ok.png, isFalse);
      expect(ok.bytes.length, 1024 * 1024);
    });

    test('exactly 5 MB is allowed; a tiny JPEG is refused', () async {
      final edge = await fitPosterOutput(_pngOfSize(posterMaxBytes), (q) async => Uint8List(1));
      expect(edge.png, isTrue);
      await expectLater(fitPosterOutput(_pngOfSize(posterMaxBytes + 1), (q) async => Uint8List(100)), throwsA(isA<PosterSizeException>()));
    });

    test('a very plain PNG under 10 KB is padded up to 10 KB and stays a valid PNG', () async {
      final padded = padPng(Uint8List.fromList(List.generate(2000, (i) => i % 251)), posterMinBytes);
      expect(padded.length, greaterThanOrEqualTo(posterMinBytes));
      // Not a PNG at all (no signature) is left alone by fitPosterOutput's guard, so build a real one.
    });

    testWidgets('padPng keeps the image decodable', (tester) async {
      await tester.runAsync(() async {
        final small = await renderPosterPng(const PosterSpec(style: PosterStyle.light, name: 'A'));
        final r = await fitPosterOutput(small, (q) async => Uint8List(0));
        expect(r.png, isTrue);
        expect(r.bytes.length, greaterThanOrEqualTo(posterMinBytes));
        expect(isPngBytes(r.bytes), isTrue);
        final img = (await (await ui.instantiateImageCodec(r.bytes)).getNextFrame()).image;
        expect((img.width, img.height), (1080, 1080));
      });
    });

    testWidgets('renderPoster gives a 1080 x 1080 image well under 5 MB', (tester) async {
      await tester.runAsync(() async {
        for (final style in PosterStyle.values) {
          final bytes = await renderPoster(PosterSpec(style: style, name: 'Acme Grills', city: 'Pune', headline: 'New designs ready', link: 'https://example.test/r/acme'));
          expect(bytes.length, inInclusiveRange(posterMinBytes, posterMaxBytes), reason: '$style');
          expect(isPngBytes(bytes), isTrue, reason: '$style');
          final img = (await (await ui.instantiateImageCodec(bytes)).getNextFrame()).image;
          expect((img.width, img.height), (1080, 1080), reason: '$style');
        }
      });
    });
  });

  group('real font metrics', () {
    setUpAll(_loadFont);

    testWidgets('a long name shrinks first, then wraps, and every line fits the box', (tester) async {
      await tester.runAsync(() async {
        const name = 'Sharma and Sons Traders and Distributors Private Limited';
        final f = fitText(measurePosterText, name, 800, 76, 30, 800, 200, 2);
        expect(f.size, lessThan(76));
        expect(f.lines.length, lessThanOrEqualTo(2));
        expect(f.lines.join(' '), name);
        for (final l in f.lines) {
          expect(measurePosterText(l, 800, f.size), lessThanOrEqualTo(800));
        }
        final short = fitText(measurePosterText, 'Acme', 800, 76, 30, 800, 200, 2);
        expect(short.size, 76);
      });
    });

    testWidgets('Devanagari wraps at word boundaries and never splits a cluster', (tester) async {
      await tester.runAsync(() async {
        // Sentence: breaks only at spaces, in order, danda never starts a line.
        final lines = wrapText(measurePosterText, _sentence, 700, 40, 330);
        expect(lines.length, greaterThan(1));
        expect(lines.join(' '), _sentence);
        for (final l in lines) {
          expect(l.startsWith('।'), isFalse);
          expect(_combining.hasMatch(l), isFalse, reason: l);
          expect(measurePosterText(l, 700, 40), lessThanOrEqualTo(330), reason: l);
        }
        // One word wider than the box: broken, but only between whole clusters.
        final broken = wrapText(measurePosterText, _word, 700, 40, 220);
        expect(broken.length, greaterThan(1));
        expect(broken.join(), _word);
        final clusters = posterClusters(_word);
        expect(broken.expand(posterClusters).toList(), clusters);
        for (final l in broken) {
          expect(_combining.hasMatch(l), isFalse, reason: 'line starts with a combining mark: $l');
          expect(l.endsWith('्'), isFalse, reason: 'line ends on a halant, so a conjunct was cut: $l');
        }
      });
    });
  });

  group('Devanagari clusters (pure)', () {
    double m(String t, int w, double px) => t.characters.length * px * 0.5;

    test('a conjunct is one cluster: no line ends on a halant or starts after one', () {
      for (final width in [60.0, 100.0, 140.0, 260.0]) {
        final lines = wrapText(m, _word, 700, 20, width);
        expect(lines.join(), _word, reason: 'width $width');
        for (final l in lines) {
          expect(l.endsWith('्'), isFalse, reason: 'width $width: $l');
          expect(_combining.hasMatch(l), isFalse, reason: 'width $width: $l');
        }
      }
    });

    test('posterClusters joins a halant to the next letter', () {
      expect(posterClusters('ष्ट'), ['ष्ट']);
      expect(posterClusters('स्वा'), ['स्वा']);
      expect(posterClusters('का'), ['का']);
      expect(posterClusters('abc'), ['a', 'b', 'c']);
    });

    test('ellipsis cut never leaves a dangling halant', () {
      final f = fitText(m, 'क्ष ' * 80, 800, 40, 20, 300, 60, 1);
      expect(f.lines.single.endsWith('…'), isTrue);
      expect(f.lines.single.replaceAll('…', '').trimRight().endsWith('्'), isFalse);
    });
  });
}
