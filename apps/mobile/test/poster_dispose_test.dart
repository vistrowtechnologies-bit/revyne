import 'dart:async';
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

void main() {
  testWidgets('leaving the studio mid-render does not dispose the images the render holds', (t) async {
    final pending = <Completer<Uint8List>>[];
    final logos = <ui.Image?>[];
    Future<Uint8List> slowRender(PosterSpec spec, {ui.Image? logo, ui.Image? photo}) {
      logos.add(logo);
      final c = Completer<Uint8List>();
      pending.add(c);
      return c.future;
    }

    t.view.physicalSize = const Size(1200, 4800);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [myBusinessProvider.overrideWith((ref) async => null as Business?)],
      child: MaterialApp(home: PosterStudioScreen(render: slowRender, pickImage: () async => Uint8List.fromList(_png))),
    ));
    await t.pump(const Duration(seconds: 1));
    // First render (no images) finishes.
    pending.first.complete(Uint8List.fromList(_png));
    await t.pump();

    await t.ensureVisible(find.text('Add logo'));
    await t.runAsync(() async {
      await t.tap(find.text('Add logo'));
      await Future<void>.delayed(const Duration(milliseconds: 300));
    });
    await t.pump(const Duration(seconds: 1)); // debounce fires: a render with the logo is now in flight
    final logo = logos.last;
    expect(logo, isNotNull);
    expect(pending.last.isCompleted, isFalse);

    await t.pumpWidget(const SizedBox()); // leave the screen mid-render
    expect(t.takeException(), isNull);
    expect(logo!.debugDisposed, isFalse, reason: 'the render is still using it');

    for (final c in pending) {
      if (!c.isCompleted) c.complete(Uint8List.fromList(_png));
    }
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    expect(logo.debugDisposed, isTrue);
    expect(t.takeException(), isNull);
  });
}
