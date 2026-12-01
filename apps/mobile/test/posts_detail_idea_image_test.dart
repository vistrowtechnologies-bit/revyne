import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/google_content/create_post_screen.dart';
import 'package:revyne_app/features/home/weekly_idea.dart';
import 'package:revyne_app/features/poster/poster_studio_screen.dart';
import 'package:revyne_app/features/posts/post_detail_screen.dart';
import 'package:revyne_app/features/posts/post_filters.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _client = SupabaseClient('http://localhost:54321', 'test-anon-key', authOptions: const AuthClientOptions(autoRefreshToken: false));
final _png = Uint8List.fromList(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=='));

void main() {
  final idea = PostItem.fromIdea(Suggestion(id: 'i', topic: 'Festival offer', summary: 'Tell people about it', status: 'new'));
  final used = PostItem.fromIdea(Suggestion(id: 'j', topic: 'Old idea', summary: 'Done already', status: 'used'));
  final sched = PostItem.fromScheduled(ScheduledPost(id: 's1', type: PostType.update, summary: 'Diwali sale', publishAt: DateTime.now().add(const Duration(days: 3)), status: 'pending'));

  late List<String> headlines;
  PosterResult? pick;

  Future<void> open(WidgetTester t, PostItem item, {Size size = const Size(360, 800), double scale = 1}) async {
    headlines = [];
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        supabaseProvider.overrideWithValue(_client),
        posterStudioLauncherProvider.overrideWithValue((context, {String initialHeadline = ''}) async {
          headlines.add(initialHeadline);
          return pick;
        }),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: PostDetailScreen(item: item),
      ),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('an idea detail offers Make an image beside Not this one', (t) async {
    pick = null;
    await open(t, idea);
    expect(t.takeException(), isNull);
    expect(find.text('Make an image'), findsOneWidget);
    expect(find.text('Not this one'), findsOneWidget);
    expect(find.text('Review & post'), findsOneWidget);
    expect(t.getSize(find.widgetWithText(OutlinedButton, 'Make an image')).height, greaterThanOrEqualTo(48));
  });

  testWidgets('it opens the studio with the idea topic as the headline; closing it keeps nothing', (t) async {
    pick = null;
    await open(t, idea);
    await t.tap(find.text('Make an image'));
    await t.pumpAndSettle();
    expect(headlines, ['Festival offer']);
    expect(find.byKey(const ValueKey('idea-image')), findsNothing);
    expect(find.text('Make an image'), findsOneWidget);
  });

  testWidgets('a picked image shows on the idea and goes into Create post as the chosen photo', (t) async {
    pick = (bytes: _png, png: true);
    await open(t, idea);
    await t.tap(find.text('Make an image'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('idea-image')), findsOneWidget);
    expect(find.text('Change the image'), findsOneWidget);
    // Nothing was posted or opened yet.
    expect(find.byType(CreatePostScreen), findsNothing);
    await t.tap(find.text('Review & post'));
    await t.pumpAndSettle();
    final screen = t.widget<CreatePostScreen>(find.byType(CreatePostScreen));
    expect(screen.initialPhoto, isNotNull);
    expect(screen.initialPhoto!.bytes, _png);
    expect(screen.initialPhoto!.png, isTrue);
    expect(screen.initialText, 'Tell people about it');
    // Shown as the already-chosen photo, with the add button gone.
    expect(find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage && (w.image as MemoryImage).bytes == _png), findsOneWidget);
    expect(find.text('Add a photo (recommended)'), findsNothing);
  });

  testWidgets('a JPEG fallback keeps png:false on the way to Create post', (t) async {
    pick = (bytes: _png, png: false); // flag only; the bytes just need to decode in the test
    await open(t, idea);
    await t.tap(find.text('Make an image'));
    await t.pumpAndSettle();
    await t.tap(find.text('Review & post'));
    await t.pumpAndSettle();
    expect(t.widget<CreatePostScreen>(find.byType(CreatePostScreen)).initialPhoto!.png, isFalse);
  });

  testWidgets('without an image Review & post opens Create post with no photo', (t) async {
    pick = null;
    await open(t, idea);
    await t.tap(find.text('Review & post'));
    await t.pumpAndSettle();
    expect(t.widget<CreatePostScreen>(find.byType(CreatePostScreen)).initialPhoto, isNull);
    expect(find.text('Add a photo (recommended)'), findsOneWidget);
  });

  testWidgets('used ideas and other posts do not get the button', (t) async {
    pick = null;
    for (final it in [used, sched]) {
      await open(t, it);
      expect(find.text('Make an image'), findsNothing);
    }
  });

  for (final size in const [Size(360, 800), Size(360, 640)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('idea detail with an image: no overflow at ${size.width.toInt()}x${size.height.toInt()}, text scale $scale', (t) async {
        pick = (bytes: _png, png: true);
        await open(t, idea, size: size, scale: scale);
        await t.tap(find.text('Make an image'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
        await t.drag(find.byType(ListView), const Offset(0, -400));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      });
    }
  }
}
