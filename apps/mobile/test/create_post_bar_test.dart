import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_content/create_post_screen.dart';

Widget host() => const ProviderScope(child: MaterialApp(home: CreatePostScreen(initialText: 'Fresh designs are ready.')));

void main() {
  testWidgets('main button sits in a bottom bar and stays put while the form scrolls', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host());
    final bar = find.byKey(const ValueKey('create-post-bar'));
    expect(bar, findsOneWidget);
    expect(find.descendant(of: bar, matching: find.text('Post on Google')), findsOneWidget);
    final before = t.getTopLeft(find.text('Post on Google'));
    await t.drag(find.byType(ListView), const Offset(0, -600));
    await t.pump();
    expect(t.getTopLeft(find.text('Post on Google')), before);
    expect(t.getRect(bar).bottom, closeTo(800, 0.1));
    expect(t.takeException(), isNull);
  });

  testWidgets('tapping it still opens the same confirm dialog', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host());
    await t.tap(find.text('Post on Google'));
    await t.pumpAndSettle();
    expect(find.text('Post this on Google?'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });
}
