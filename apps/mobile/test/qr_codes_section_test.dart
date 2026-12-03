import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/get_reviews/qr_codes_repository.dart';
import 'package:revyne_app/features/get_reviews/qr_codes_section.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeRepo implements QrCodesRepository {
  _FakeRepo(this.items, {this.missing = false});
  List<ReviewQr> items;
  final bool missing;
  final added = <String>[];
  final renamed = <String>[];
  final deleted = <String>[];

  @override
  Future<List<ReviewQr>> list(String businessId) async {
    if (missing) throw const PostgrestException(message: 'relation does not exist', code: '42P01');
    return List.of(items);
  }

  @override
  Future<void> add(String businessId, String name) async {
    added.add(name);
    items = [...items, ReviewQr(id: 'n${items.length}', name: name, code: 'newcode1', createdAt: DateTime(2026))];
  }

  @override
  Future<void> rename(String id, String name) async {
    renamed.add(name);
    items = [for (final q in items) q.id == id ? q.copyWith(name: name) : q];
  }

  @override
  Future<void> delete(String id) async {
    deleted.add(id);
    items = items.where((q) => q.id != id).toList();
  }
}

void main() {
  final business = Business.fromJson({'id': 'b', 'owner_id': 'u', 'name': 'Sharma Sweets', 'public_slug': 'abc123def456'});
  final now = DateTime.now();
  ReviewQr qr(String id, String name, {int scans = 0, int google = 0, DateTime? last}) =>
      ReviewQr(id: id, name: name, code: 'code$id' 'xyz', createdAt: DateTime(2026), scans: scans, openedGoogle: google, lastScan: last);

  Future<void> pump(WidgetTester tester, _FakeRepo repo, {Size size = const Size(360, 800), double scale = 1.0}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        myBusinessProvider.overrideWith((ref) async => business),
        qrCodesRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp(
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
        home: Scaffold(
          body: ListView(padding: const EdgeInsets.all(16), children: [QrCodesSection(launch: (_) async => true)]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('rows show name, scans, went to Google and last scan', (tester) async {
    await pump(tester, _FakeRepo([qr('1', 'Counter', scans: 12, google: 3, last: now.subtract(const Duration(days: 2))), qr('2', 'Table 3', scans: 1, google: 0), qr('3', 'Flyer')]));
    expect(find.text('Counter'), findsOneWidget);
    expect(find.text('12 scans · 3 went to Google'), findsOneWidget);
    expect(find.text('last scan 2d ago'), findsOneWidget);
    expect(find.text('1 scan · 0 went to Google'), findsOneWidget);
    expect(find.text('0 scans'), findsOneWidget);
    expect(find.text('Add QR code'), findsOneWidget);
  });

  testWidgets('empty state', (tester) async {
    await pump(tester, _FakeRepo([]));
    expect(find.text('Add a QR code for each place you hand it out'), findsOneWidget);
    expect(find.text('See which one gets the most scans.'), findsOneWidget);
  });

  testWidgets('unavailable state is quiet and hides Add', (tester) async {
    await pump(tester, _FakeRepo([], missing: true));
    expect(find.text('QR codes are being set up. Your main QR still works.'), findsOneWidget);
    expect(find.text('Add QR code'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('add creates a QR with the typed name, and validates', (tester) async {
    final repo = _FakeRepo([]);
    await pump(tester, repo);
    await tester.tap(find.text('Add QR code'));
    await tester.pumpAndSettle();
    expect(find.text('Counter, Table 3, Flyer'), findsOneWidget); // hint
    await tester.tap(find.byKey(const ValueKey('qr-name-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Give this QR a name.'), findsOneWidget);
    expect(repo.added, isEmpty);
    await tester.enterText(find.byKey(const ValueKey('qr-name-field')), '  Counter  ');
    await tester.tap(find.byKey(const ValueKey('qr-name-confirm')));
    await tester.pumpAndSettle();
    expect(repo.added, ['Counter']);
    expect(find.text('Counter'), findsOneWidget);
  });

  testWidgets('add is disabled at 20 with a note', (tester) async {
    final repo = _FakeRepo([for (var i = 0; i < 20; i++) qr('$i', 'QR $i')]);
    await pump(tester, repo);
    await tester.scrollUntilVisible(find.byKey(const ValueKey('qr-limit-note')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const ValueKey('qr-limit-note')), findsOneWidget);
    await tester.tap(find.text('Add QR code'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('qr-name-field')), findsNothing);
  });

  testWidgets('tapping a row opens the sheet; rename validates then saves', (tester) async {
    final repo = _FakeRepo([qr('1', 'Counter', scans: 2)]);
    await pump(tester, repo);
    await tester.tap(find.byKey(const ValueKey('qr-row-1')));
    await tester.pumpAndSettle();
    expect(find.text('Download poster'), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('qr-rename')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('qr-name-field')), 'a' * 41);
    await tester.tap(find.byKey(const ValueKey('qr-name-confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Keep the name to 40 characters.'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('qr-name-field')), 'Door');
    await tester.tap(find.byKey(const ValueKey('qr-name-confirm')));
    await tester.pumpAndSettle();
    expect(repo.renamed, ['Door']);
  });

  testWidgets('delete asks first; Keep it deletes nothing; Delete deletes', (tester) async {
    final repo = _FakeRepo([qr('1', 'Counter')]);
    await pump(tester, repo);
    await tester.tap(find.byKey(const ValueKey('qr-row-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('qr-delete')));
    await tester.pumpAndSettle();
    expect(find.text('Delete this QR?'), findsOneWidget);
    expect(find.text('Printed copies of it will still open your review page, but scans stop being counted under this name.'), findsOneWidget);
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(repo.deleted, isEmpty);
    await tester.tap(find.byKey(const ValueKey('qr-delete')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete').last);
    await tester.pumpAndSettle();
    expect(repo.deleted, ['1']);
    expect(find.text('Add a QR code for each place you hand it out'), findsOneWidget);
  });

  for (final size in const [Size(360, 800), Size(360, 640)]) {
    for (final scale in const [1.0, 1.3]) {
      testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} scale $scale', (tester) async {
        final repo = _FakeRepo([qr('1', 'A long counter name for the front desk', scans: 1234, google: 321, last: now), qr('2', 'Table 3', scans: 1)]);
        await pump(tester, repo, size: size, scale: scale);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('qr-row-1')));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
