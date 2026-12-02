import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/widgets/kit/card_action_button.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/photos/add_photo_sheet.dart';
import 'package:revyne_app/features/photos/photo_categories.dart';
import 'package:revyne_app/features/photos/photo_providers.dart';
import 'package:revyne_app/features/photos/photos_screen.dart';

GbpPhoto p(String c, String n) => GbpPhoto(name: n, url: 'http://127.0.0.1/$n.jpg', category: c);

void tall(WidgetTester t) {
  t.view.physicalSize = const Size(900, 2600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

Widget host(List<GbpPhoto> photos, {Widget? child}) => ProviderScope(
      overrides: [allGbpPhotosProvider.overrideWith((ref) async => PhotoGroups.from(photos))],
      child: MaterialApp(home: child ?? const PhotosScreen(showHeader: false)),
    );

void main() {
  final photos = [p('EXTERIOR', 'e1'), p('EXTERIOR', 'e2'), p('EXTERIOR', 'e3'), p('LOGO', 'l1'), p('ADDITIONAL', 'a1')];

  testWidgets('strip text and chips with counters', (t) async {
    tall(t);
    await t.pumpWidget(host(photos));
    await t.pumpAndSettle();
    expect(find.text('These photos go to your Google profile. Google checks them first, so they can take 24 to 48 hours to appear.'), findsOneWidget);
    expect(find.text('Google suggests at least 3 photos each for outside, inside, products, at work and team.'), findsOneWidget);
    expect(find.text('3 of 3'), findsOneWidget); // Outside
    expect(find.text('1 of 1'), findsOneWidget); // Logo
    expect(find.text('0 of 1'), findsOneWidget); // Cover
    expect(find.byKey(const Key('photo-done-outside')), findsOneWidget);
    expect(find.byKey(const Key('photo-done-inside')), findsNothing);
    expect(find.text('Food and drink'), findsNothing);
    expect(find.text('Add photo'), findsOneWidget);
  });

  testWidgets('All shows headings; a chip filters the grid', (t) async {
    tall(t);
    await t.pumpWidget(host(photos));
    await t.pumpAndSettle();
    expect(find.text('Outside (3)'), findsOneWidget);
    expect(find.text('Other (1)'), findsOneWidget);
    await t.tap(find.byKey(const Key('photo-chip-logo')));
    await t.pumpAndSettle();
    expect(find.text('Outside (3)'), findsNothing);
    expect(find.byType(InkWell), findsWidgets);
    expect(find.text('No logo photos yet'), findsNothing);
  });

  testWidgets('empty state', (t) async {
    tall(t);
    await t.pumpWidget(host(photos));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('photo-chip-inside')));
    await t.pumpAndSettle();
    expect(find.text('No inside photos yet'), findsOneWidget);
    expect(find.text("Show a truthful view from a customer's position and capture the atmosphere."), findsOneWidget);
    expect(find.widgetWithText(CardActionButton, 'Add a photo'), findsOneWidget);
  });

  testWidgets('empty category state has no overflow at 360x800', (t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(host(photos));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('photo-chip-cover')));
    await t.pumpAndSettle();
    expect(find.widgetWithText(CardActionButton, 'Add a photo'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('Add sheet rows', (t) async {
    tall(t);
    await t.pumpWidget(host(photos));
    await t.pumpAndSettle();
    await t.tap(find.text('Add photo'));
    await t.pumpAndSettle();
    expect(find.text('What to upload?'), findsOneWidget);
    expect(find.text('Gallery'), findsOneWidget);
    expect(find.text('Camera'), findsOneWidget);
  });

  testWidgets('category sheet offers the seven accepted types, preselected, nothing sent until tapped', (t) async {
    tall(t);
    PhotoTab? result;
    await t.pumpWidget(ProviderScope(child: MaterialApp(
      home: Scaffold(
        body: Builder(builder: (c) => TextButton(onPressed: () async => result = await showModalBottomSheet<PhotoTab>(context: c, builder: (_) => const UploadCategorySheet(preselected: PhotoTab.team)), child: const Text('go'))),
      ),
    )));
    await t.tap(find.text('go'));
    await t.pumpAndSettle();
    for (final l in ['Cover', 'Logo', 'Outside', 'Inside', 'Products', 'At work', 'Team']) {
      expect(find.text(l), findsOneWidget);
    }
    expect(find.text('Other'), findsNothing);
    expect(find.text('Food and drink'), findsNothing);
    expect(result, isNull);
    await t.tap(find.text('Add to Google'));
    await t.pumpAndSettle();
    expect(result, PhotoTab.team);
  });

  testWidgets('Add to Google is disabled with no category', (t) async {
    tall(t);
    await t.pumpWidget(const ProviderScope(child: MaterialApp(home: Scaffold(body: UploadCategorySheet(preselected: PhotoTab.other)))));
    final btn = t.widget<InkWell>(find.ancestor(of: find.text('Add to Google'), matching: find.byType(InkWell)).first);
    expect(btn.onTap, isNull);
  });
}
