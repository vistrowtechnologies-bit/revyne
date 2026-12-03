import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/poster/poster_studio_screen.dart';
import 'package:revyne_app/features/poster/poster_templates.dart';

final _png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');
final _jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0x10, 0x4A, 0x46, 0x49, 0x46, 0, 1, 1, 0, 0, 1, 0, 1, 0, 0]);

const _phoneLabel = 'Show my phone number on the image';

void main() {
  late List<PosterSpec> seen;
  Uint8List out = Uint8List.fromList(_png);

  Future<Uint8List> fakeRender(PosterSpec spec, {ui.Image? logo, ui.Image? photo}) async {
    seen.add(spec);
    return out;
  }

  Widget host(Business biz, {String headline = '', void Function(PosterResult?)? onResult, double scale = 1}) => ProviderScope(
        overrides: [myBusinessProvider.overrideWith((ref) async => biz)],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          home: Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () async {
                    final r = await Navigator.of(context).push<PosterResult>(MaterialPageRoute(builder: (_) => PosterStudioScreen(render: fakeRender, initialHeadline: headline)));
                    onResult?.call(r);
                  },
                  child: const Text('open studio'),
                ),
              ),
            ),
          ),
        ),
      );

  Future<void> open(WidgetTester t, Business biz, {String headline = '', void Function(PosterResult?)? onResult, Size size = const Size(1200, 4800), double dpr = 3, double scale = 1}) async {
    seen = [];
    t.view.physicalSize = size;
    t.view.devicePixelRatio = dpr;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(biz, headline: headline, onResult: onResult, scale: scale));
    await t.pumpAndSettle();
    await t.tap(find.text('open studio'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 50));
  }

  final withPhone = Business(id: 'b', ownerId: 'u', name: 'Acme Grills', publicSlug: 'acme', city: 'Pune', phone: '98765 43210');
  final noPhone = Business(id: 'b', ownerId: 'u', name: 'Acme Grills', publicSlug: 'acme', city: 'Pune');

  group('fields', () {
    testWidgets('the phone switch is hidden when the business has no phone number', (t) async {
      await open(t, noPhone);
      expect(find.text(_phoneLabel), findsNothing);
      expect(seen.last.phone, '');
      expect(find.text('Show the review QR code'), findsOneWidget);
    });

    testWidgets('a blank phone number counts as none', (t) async {
      await open(t, Business(id: 'b', ownerId: 'u', name: 'Acme', publicSlug: 'a', phone: '   '));
      expect(find.text(_phoneLabel), findsNothing);
    });

    testWidgets('with a phone number the switch shows, off by default, and no phone is drawn until switched on', (t) async {
      await open(t, withPhone);
      expect(t.widget<SwitchListTile>(find.widgetWithText(SwitchListTile, _phoneLabel)).value, isFalse);
      expect(seen.last.phone, '');
      await t.tap(find.text(_phoneLabel));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 50));
      expect(seen.last.phone, '98765 43210');
      await t.tap(find.text(_phoneLabel));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 50));
      expect(seen.last.phone, '');
    });

    testWidgets('the headline is prefilled and still editable', (t) async {
      await open(t, noPhone, headline: 'Festival offer');
      expect(find.widgetWithText(TextField, 'Festival offer'), findsOneWidget);
      expect(seen.last.headline, 'Festival offer');
      await t.enterText(find.widgetWithText(TextField, 'Festival offer'), 'Fresh designs ready');
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 50));
      expect(seen.last.headline, 'Fresh designs ready');
    });

    testWidgets('no headline by default; a long prefill is cut to 120 characters', (t) async {
      await open(t, noPhone);
      expect(seen.last.headline, '');
      await t.pumpWidget(const SizedBox());
      await open(t, noPhone, headline: 'x' * 300);
      expect(seen.last.headline.length, posterHeadlineMax);
    });

    testWidgets('only owner-supplied fields reach the renderer', (t) async {
      await open(t, withPhone, headline: 'Festival offer');
      final s = seen.last;
      expect((s.name, s.city, s.headline, s.phone, s.hasLogo, s.hasPhoto), ('Acme Grills', 'Pune', 'Festival offer', '', false, false));
      expect(s.link, endsWith('/r/acme'));
    });
  });

  group('Use this image', () {
    testWidgets('returns the bytes and png:true for a PNG', (t) async {
      out = Uint8List.fromList(_png);
      PosterResult? r;
      await open(t, noPhone, onResult: (v) => r = v);
      await t.ensureVisible(find.text('Use this image'));
      await t.tap(find.text('Use this image'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(r, isNotNull);
      expect(r!.png, isTrue);
      expect(r!.bytes, out);
    });

    testWidgets('returns png:false when the renderer fell back to JPEG', (t) async {
      out = _jpeg;
      PosterResult? r;
      await open(t, noPhone, onResult: (v) => r = v);
      await t.ensureVisible(find.text('Use this image'));
      await t.tap(find.text('Use this image'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(r!.png, isFalse);
      expect(r!.bytes, _jpeg);
      out = Uint8List.fromList(_png);
    });

    testWidgets('going back without using it returns null', (t) async {
      PosterResult? r = (bytes: Uint8List(1), png: true);
      await open(t, noPhone, onResult: (v) => r = v);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(r, isNull);
    });
  });

  group('no overflow', () {
    for (final size in const [Size(360, 800), Size(360, 640)]) {
      for (final scale in const [1.0, 1.3]) {
        testWidgets('${size.width.toInt()}x${size.height.toInt()} at text scale $scale', (t) async {
          out = Uint8List.fromList(_png);
          await open(t, withPhone, headline: 'Festival offer for the whole family this week', size: size, dpr: 1, scale: scale);
          expect(t.takeException(), isNull);
          // Walk the whole list so every row is laid out.
          // Drag from the page margin so a text field never swallows the gesture.
          for (var i = 0; i < 12; i++) {
            await t.dragFrom(Offset(6, size.height / 2), const Offset(0, -300));
            await t.pump();
            expect(t.takeException(), isNull);
          }
          expect(find.text('Use this image'), findsOneWidget);
        });
      }
    }
  });
}
