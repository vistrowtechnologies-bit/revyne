import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/home/next_post_card.dart';
import 'package:revyne_app/features/posts/post_detail_screen.dart';

class _FakeRepo implements ContentRepository {
  final cancelled = <String>[];
  Object? failWith;
  @override
  Future<void> cancelScheduled(String id) async {
    if (failWith != null) throw failWith!;
    cancelled.add(id);
  }

  @override
  dynamic noSuchMethod(Invocation i) => throw UnimplementedError('${i.memberName}');
}

final _now = DateTime(2026, 11, 27, 12);
final _post = ScheduledPost(
  id: 'p1',
  type: PostType.update,
  summary: 'Diwali offer on all sweets',
  publishAt: _now.add(const Duration(days: 1)),
  status: 'pending',
);

Widget _host(_FakeRepo repo, {String? Function(ScheduledPost)? img}) => ProviderScope(
      key: UniqueKey(),
      overrides: [
        contentRepositoryProvider.overrideWithValue(repo),
        scheduledPostsProvider.overrideWith((ref) async => [_post]),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: ListView(children: [NextPostCard(now: _now, imageUrlFor: img ?? (_) => null)]),
        ),
      ),
    );

void main() {
  testWidgets('no image url: icon tile, no network image', (t) async {
    await t.pumpWidget(_host(_FakeRepo()));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.event_available_outlined), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('image url: thumbnail shown at 72 dp; broken image falls back to the tile', (t) async {
    await t.pumpWidget(_host(_FakeRepo(), img: (_) => 'https://invalid.invalid/p.jpg'));
    await t.pump();
    final img = find.byType(Image);
    expect(img, findsOneWidget);
    expect(t.getSize(img), const Size(72, 72));
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.event_available_outlined), findsOneWidget);
  });

  testWidgets('Edit opens the post detail', (t) async {
    await t.pumpWidget(_host(_FakeRepo()));
    await t.pumpAndSettle();
    await t.tap(find.text('Edit'));
    await t.pumpAndSettle();
    expect(find.byType(PostDetailScreen), findsOneWidget);
  });

  testWidgets('Cancel asks first; Keep it sends nothing', (t) async {
    final repo = _FakeRepo();
    await t.pumpWidget(_host(repo));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'Cancel'));
    await t.pumpAndSettle();
    expect(find.text('Cancel this scheduled post?'), findsOneWidget);
    expect(find.text("It won't be posted on Google."), findsOneWidget);
    expect(repo.cancelled, isEmpty);
    await t.tap(find.text('Keep it'));
    await t.pumpAndSettle();
    expect(find.text('Cancel this scheduled post?'), findsNothing);
    expect(repo.cancelled, isEmpty);
  });

  testWidgets('Cancel post calls cancelScheduled once', (t) async {
    final repo = _FakeRepo();
    await t.pumpWidget(_host(repo));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'Cancel'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel post'));
    await t.pumpAndSettle();
    expect(repo.cancelled, ['p1']);
  });

  testWidgets('a failed cancel shows the error message', (t) async {
    final repo = _FakeRepo()..failWith = const ContentException('Too late to cancel.');
    await t.pumpWidget(_host(repo));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(TextButton, 'Cancel'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancel post'));
    await t.pumpAndSettle();
    expect(find.text('Too late to cancel.'), findsOneWidget);
  });

  for (final size in const [Size(360, 800), Size(360, 640)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()}', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(_host(_FakeRepo(), img: (_) => 'https://invalid.invalid/p.jpg'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      expect(find.text('Edit'), findsOneWidget);
    });
  }
}
