import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/poster/poster_renderer.dart';
import 'package:revyne_app/features/poster/poster_studio_screen.dart';
import 'package:revyne_app/features/poster/poster_templates.dart';

/// Every character is half the font size wide: deterministic, no fonts needed.
double fakeMeasure(String text, int weight, double px) => text.characters.length * px * 0.5;

final onePx = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');

const hindiLine = 'स्वादिष्ट खाना, ताज़ा और किफ़ायती दाम।';
const hindiWord = 'अत्यंतलंबाशब्दजोकहींनहींटूटेगाक्योंकियहबहुतलंबाहै';

void main() {
  group('layout model', () {
    test('phone is off by default and only supplied fields appear', () {
      const spec = PosterSpec(name: 'Acme Grills');
      expect(spec.phone, '');
      final l = layoutPoster(spec, fakeMeasure);
      expect(l.items.map((i) => i.kind).toList(), [PosterItemKind.name]);
      expect(l.allText, ['Acme Grills']);
    });

    test('nothing is invented: every drawn line comes from the spec or the QR caption', () {
      for (final style in PosterStyle.values) {
        final spec = PosterSpec(style: style, name: 'Acme Grills', city: 'Pune', headline: 'New designs ready', phone: '98765 43210', link: 'https://x.test/r/acme', hasLogo: true, hasPhoto: true);
        final l = layoutPoster(spec, fakeMeasure);
        final allowed = {'Acme Grills', 'Pune', 'New designs ready', '98765 43210', posterQrCaption, posterQrCaptionShort};
        for (final t in l.allText) {
          expect(allowed.contains(t), isTrue, reason: '$style drew "$t"');
        }
        final joined = l.allText.join(' ').toLowerCase();
        for (final bad in ['%', 'off', '₹', 'star', '★', '5']) {
          if (bad == '5') continue; // phone digits
          expect(joined.contains(bad), isFalse, reason: '$style drew "$bad"');
        }
      }
    });

    test('empty headline, city, phone and link draw nothing; logo only when supplied', () {
      final l = layoutPoster(const PosterSpec(name: 'A', headline: '   ', city: ' '), fakeMeasure);
      expect(l.has(PosterItemKind.headline), isFalse);
      expect(l.has(PosterItemKind.city), isFalse);
      expect(l.has(PosterItemKind.phone), isFalse);
      expect(l.has(PosterItemKind.qr), isFalse);
      expect(l.has(PosterItemKind.logo), isFalse);
      final withLogo = layoutPoster(const PosterSpec(name: 'A', hasLogo: true), fakeMeasure);
      expect(withLogo.has(PosterItemKind.logo), isTrue);
    });

    test('phone appears only when given, QR only with a link', () {
      final l = layoutPoster(const PosterSpec(name: 'A', phone: '12345', link: 'https://x.test/r/a'), fakeMeasure);
      expect(l.has(PosterItemKind.phone), isTrue);
      expect(l.has(PosterItemKind.qr), isTrue);
      expect(l.has(PosterItemKind.qrCaption), isTrue);
    });

    test('all items stay inside the 1080 square for every style', () {
      for (final style in PosterStyle.values) {
        final spec = PosterSpec(style: style, name: 'A very long business name that keeps going and going on', city: 'Pune', headline: 'x ' * 60, phone: '1', link: 'https://x.test/r/a', hasLogo: true);
        final l = layoutPoster(spec, fakeMeasure);
        for (final i in l.items) {
          expect(i.rect.left, greaterThanOrEqualTo(0), reason: '$style ${i.kind}');
          expect(i.rect.top, greaterThanOrEqualTo(0), reason: '$style ${i.kind}');
          expect(i.rect.right, lessThanOrEqualTo(posterSize), reason: '$style ${i.kind}');
          expect(i.rect.bottom, lessThanOrEqualTo(posterSize), reason: '$style ${i.kind}');
        }
      }
    });

    test('long names shrink first, then wrap, then cut with an ellipsis', () {
      final short = fitText(fakeMeasure, 'Acme', 800, 76, 30, 800, 200, 2);
      expect(short.size, 76);
      expect(short.lines, ['Acme']);
      // 60 chars need 3 lines at 76px, so it shrinks.
      final mid = fitText(fakeMeasure, 'a' * 60, 800, 76, 30, 800, 200, 2);
      expect(mid.size, lessThan(76));
      expect(mid.lines.length, lessThanOrEqualTo(2));
      // Words wrap to a second line.
      final wrapped = fitText(fakeMeasure, 'Sharma and Sons Traders Pvt Ltd', 800, 76, 30, 800, 200, 2);
      expect(wrapped.lines.length, lessThanOrEqualTo(2));
      expect(wrapped.lines.join(' '), 'Sharma and Sons Traders Pvt Ltd');
      // Hopeless: cut with an ellipsis, never overflow.
      final huge = fitText(fakeMeasure, 'word ' * 200, 800, 76, 30, 800, 200, 2);
      expect(huge.lines.length, 2);
      expect(huge.lines.last.endsWith('…'), isTrue);
      for (final line in huge.lines) {
        expect(fakeMeasure(line, 800, huge.size), lessThanOrEqualTo(800));
      }
    });

    test('Devanagari words are never split mid-cluster', () {
      // Narrow box forces a break inside the long word.
      final lines = wrapText(fakeMeasure, hindiWord, 700, 40, 200);
      expect(lines.length, greaterThan(1));
      expect(lines.join(), hindiWord);
      final clusters = hindiWord.characters.toList();
      // Each line is a whole number of grapheme clusters, in order.
      expect(lines.expand((l) => l.characters).toList(), clusters);
      final combining = RegExp(r'^[ऀ-ःऺ-ॏ॑-ॗॢॣ]');
      for (final l in lines) {
        expect(combining.hasMatch(l), isFalse, reason: 'line starts with a combining mark: $l');
      }
    });

    test('Devanagari sentence wraps at spaces and the danda stays with its word', () {
      final lines = wrapText(fakeMeasure, hindiLine, 700, 40, 300);
      expect(lines.join(' '), hindiLine);
      for (final l in lines) {
        expect(l.startsWith('।'), isFalse);
      }
    });

    test('line breaks the owner typed are kept', () {
      expect(wrapText(fakeMeasure, 'one\ntwo', 700, 20, 500), ['one', 'two']);
    });

    test('the QR caption never asks for a rating', () {
      final t = '$posterQrCaption $posterQrCaptionShort'.toLowerCase();
      expect(t.contains('star'), isFalse);
      expect(t.contains('rate'), isFalse);
      expect(t.contains('5'), isFalse);
    });

    test('photo style puts the QR bottom-right and the text bottom-left', () {
      final l = layoutPoster(const PosterSpec(style: PosterStyle.photo, name: 'Acme', headline: 'Hello', link: 'https://x.test/r/a', hasPhoto: true), fakeMeasure);
      final qr = l.of(PosterItemKind.qr).single;
      expect(qr.rect.right, posterSize - 60);
      final name = l.of(PosterItemKind.name).single;
      expect(name.rect.left, 60);
      expect(name.centered, isFalse);
      expect(name.rect.right, lessThan(qr.plate!.left + 1));
    });
  });

  group('renderer', () {
    Future<ui.Image> solid(Color c) async {
      final rec = ui.PictureRecorder();
      ui.Canvas(rec).drawRect(const Rect.fromLTWH(0, 0, 40, 30), Paint()..color = c);
      return rec.endRecording().toImage(40, 30);
    }

    testWidgets('every style produces a valid 1080 x 1080 PNG', (tester) async {
      await tester.runAsync(() async {
        final logo = await solid(const Color(0xFFCC3300));
        final photo = await solid(const Color(0xFF2266AA));
        for (final style in PosterStyle.values) {
          final spec = PosterSpec(style: style, name: 'Acme Grills', city: 'Pune', headline: hindiLine, phone: '98765 43210', link: 'https://example.test/r/acme');
          final bytes = await renderPosterPng(spec, logo: logo, photo: photo);
          expect(bytes.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A], reason: '$style is not a PNG');
          final codec = await ui.instantiateImageCodec(bytes);
          final img = (await codec.getNextFrame()).image;
          expect(img.width, 1080, reason: '$style');
          expect(img.height, 1080, reason: '$style');
        }
        // And with only a name (no logo, photo, QR, phone).
        final bare = await renderPosterPng(const PosterSpec(name: 'Acme'));
        final img = (await (await ui.instantiateImageCodec(bare)).getNextFrame()).image;
        expect((img.width, img.height), (1080, 1080));
      });
    });

    testWidgets('decodePosterImage reads PNG bytes', (tester) async {
      await tester.runAsync(() async {
        final img = await decodePosterImage(Uint8List.fromList(onePx));
        expect((img.width, img.height), (1, 1));
      });
    });
  });

  group('studio screen', () {
    final biz = Business(id: 'b', ownerId: 'u', name: 'Acme Grills', publicSlug: 'acme', city: 'Pune', phone: '98765 43210');
    late List<PosterSpec> seen;

    Future<Uint8List> fakeRender(PosterSpec spec, {ui.Image? logo, ui.Image? photo}) async {
      seen.add(spec);
      return Uint8List.fromList(onePx);
    }

    Widget host(void Function(({Uint8List bytes, bool png})?) onResult) => ProviderScope(
          overrides: [myBusinessProvider.overrideWith((ref) async => biz)],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () async {
                      final r = await Navigator.of(context).push<({Uint8List bytes, bool png})>(MaterialPageRoute(builder: (_) => PosterStudioScreen(render: fakeRender)));
                      onResult(r);
                    },
                    child: const Text('open studio'),
                  ),
                ),
              ),
            ),
          ),
        );

    Future<void> openStudio(WidgetTester tester, void Function(({Uint8List bytes, bool png})?) onResult) async {
      seen = [];
      tester.view.physicalSize = const Size(1200, 4800); // tall phone, so the whole list is built
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(onResult));
      await tester.pumpAndSettle();
      await tester.tap(find.text('open studio'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1)); // route transition
      await tester.pump(const Duration(milliseconds: 400)); // debounce
      await tester.pump(const Duration(milliseconds: 50)); // render result
    }

    testWidgets('prefills the name, phone stays OFF, QR on', (tester) async {
      await openStudio(tester, (_) {});
      expect(find.widgetWithText(TextField, 'Acme Grills'), findsOneWidget);
      final phoneSwitch = tester.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, 'Show my phone number on the image'));
      expect(phoneSwitch.value, isFalse);
      expect(seen, isNotEmpty);
      expect(seen.last.phone, '');
      expect(seen.last.name, 'Acme Grills');
      expect(seen.last.city, 'Pune');
      expect(seen.last.link, endsWith('/r/acme'));
      expect(seen.last.style, PosterStyle.classic);
    });

    testWidgets('style chips switch the style that is rendered', (tester) async {
      await openStudio(tester, (_) {});
      for (final s in [PosterStyle.bold, PosterStyle.photo, PosterStyle.light, PosterStyle.classic]) {
        await tester.ensureVisible(find.text(s.label));
        await tester.tap(find.text(s.label));
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 50));
        expect(seen.last.style, s);
      }
      expect(find.text('Classic'), findsOneWidget);
      expect(find.text('Bold'), findsOneWidget);
      expect(find.text('Photo'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
    });

    testWidgets('turning the phone on adds it; the headline is the only free text', (tester) async {
      await openStudio(tester, (_) {});
      await tester.ensureVisible(find.text('Show my phone number on the image'));
      await tester.tap(find.text('Show my phone number on the image'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 50));
      expect(seen.last.phone, '98765 43210');
      await tester.enterText(find.widgetWithText(TextField, 'In your own words').first, 'New designs ready');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 50));
      expect(seen.last.headline, 'New designs ready');
      expect(find.textContaining('phone number'), findsWidgets);
    });

    testWidgets('Use this image pops the PNG bytes', (tester) async {
      ({Uint8List bytes, bool png})? result;
      await openStudio(tester, (r) => result = r);
      await tester.ensureVisible(find.text('Use this image'));
      await tester.tap(find.text('Use this image'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(result, isNotNull);
      expect(result!.png, isTrue);
      expect(result!.bytes, onePx);
      expect(find.text('open studio'), findsOneWidget);
    });
  });
}
