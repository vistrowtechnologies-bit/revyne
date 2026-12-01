import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_content/create_post_screen.dart';

final _png = Uint8List.fromList(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='));

Widget _host({({Uint8List bytes, bool png})? photo}) =>
    ProviderScope(child: MaterialApp(home: CreatePostScreen(initialText: 'Fresh designs are ready.', initialPhoto: photo)));

void main() {
  testWidgets('an initial photo shows as the chosen photo and can be removed', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(_host(photo: (bytes: _png, png: true)));
    await t.pumpAndSettle();
    expect(find.text('Add a photo (recommended)'), findsNothing);
    expect(find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage), findsOneWidget);
    await t.tap(find.byIcon(Icons.close_rounded));
    await t.pumpAndSettle();
    expect(find.text('Add a photo (recommended)'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('without an initial photo the add button shows', (t) async {
    await t.pumpWidget(_host());
    await t.pumpAndSettle();
    expect(find.text('Add a photo (recommended)'), findsOneWidget);
  });
}
