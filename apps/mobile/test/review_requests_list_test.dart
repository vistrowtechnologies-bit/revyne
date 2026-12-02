import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/get_reviews/get_reviews_screen.dart';
import 'package:revyne_app/features/get_reviews/review_link_card.dart';
import 'package:revyne_app/features/get_reviews/review_requests_list.dart';
import 'package:revyne_app/features/get_reviews/review_requests_repository.dart';

class FakeRepo implements ReviewRequestsRepository {
  FakeRepo(this.rows);
  List<ReviewRequest> rows;
  bool failList = false;
  bool failAdd = false;
  int listCalls = 0;
  final added = <Map<String, Object?>>[];
  final deleted = <String>[];

  @override
  Future<List<ReviewRequest>> list(String businessId) async {
    listCalls++;
    if (failList) throw Exception('table missing');
    return List.of(rows);
  }

  @override
  Future<void> add({required String businessId, required String phone, required String country, String? name}) async {
    if (failAdd) throw Exception('nope');
    added.add(reviewRequestInsertRow(businessId: businessId, phone: phone, country: country, name: name));
  }

  @override
  Future<void> delete(String id) async {
    deleted.add(id);
    rows = rows.where((r) => r.id != id).toList();
  }
}

void main() {
  final business = Business.fromJson({'id': 'b', 'owner_id': 'u', 'name': 'Test Shop', 'public_slug': 'abc123def456'});
  final now = DateTime.utc(2026, 11, 27, 12);
  ReviewRequest row(String id, String? name, String phone, {String country = 'IN', int minutesAgo = 5}) =>
      ReviewRequest(id: id, name: name, phone: phone, country: country, createdAt: now.subtract(Duration(minutes: minutesAgo)));

  late FakeRepo repo;
  late List<Uri> launched;

  Widget host(Widget child) => ProviderScope(
        overrides: [
          reviewRequestsRepositoryProvider.overrideWithValue(repo),
          myBusinessProvider.overrideWith((ref) async => business),
        ],
        child: MaterialApp(home: Scaffold(body: SingleChildScrollView(child: child))),
      );

  Future<void> pumpList(WidgetTester tester) async {
    launched = [];
    await tester.pumpWidget(host(ReviewRequestsList(
      business: business,
      now: now,
      launch: (u) async {
        launched.add(u);
        return true;
      },
    )));
    await tester.pumpAndSettle();
  }

  testWidgets('rows show name or Customer, formatted number and time ago, and the privacy note', (tester) async {
    repo = FakeRepo([row('1', 'Test Customer', '919000000001'), row('2', null, '971500000002', country: 'AE', minutesAgo: 180)]);
    await pumpList(tester);
    expect(find.text('Test Customer'), findsOneWidget);
    expect(find.text('Customer'), findsOneWidget);
    expect(find.text('+91 9000000001 · 5m ago'), findsOneWidget);
    expect(find.text('+971 500000002 · 3h ago'), findsOneWidget);
    expect(find.text('Only you can see this list. Entries are deleted after 90 days.'), findsOneWidget);
  });

  testWidgets('rows keep the order the repository gives (newest first)', (tester) async {
    repo = FakeRepo([row('1', 'First', '919000000001', minutesAgo: 1), row('2', 'Second', '919000000002', minutesAgo: 9)]);
    await pumpList(tester);
    expect(tester.getTopLeft(find.text('First')).dy, lessThan(tester.getTopLeft(find.text('Second')).dy));
  });

  testWidgets('Ask again reopens WhatsApp with the same message and number and adds no row', (tester) async {
    repo = FakeRepo([row('1', 'Test Customer', '919000000001')]);
    await pumpList(tester);
    final expected = whatsAppUriFor(business, 'Test Customer', '919000000001');
    await tester.tap(find.text('Ask again'));
    await tester.pumpAndSettle();
    expect(launched, [expected]);
    expect(repo.added, isEmpty);
    expect(repo.listCalls, 1); // list not reloaded
    expect(find.text('Test Customer'), findsOneWidget);
  });

  testWidgets('delete asks first; Cancel keeps the row', (tester) async {
    repo = FakeRepo([row('1', 'Test Customer', '919000000001')]);
    await pumpList(tester);
    await tester.tap(find.byTooltip('Delete Test Customer from the list'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this request from your list?'), findsOneWidget);
    expect(repo.deleted, isEmpty); // nothing deleted before confirming
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.deleted, isEmpty);
    expect(find.text('Test Customer'), findsOneWidget);
  });

  testWidgets('Delete removes the row from the repository and the list', (tester) async {
    repo = FakeRepo([row('1', 'Test Customer', '919000000001'), row('2', 'Other', '919000000002')]);
    await pumpList(tester);
    await tester.tap(find.byTooltip('Delete Test Customer from the list'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(repo.deleted, ['1']);
    expect(find.text('Test Customer'), findsNothing);
    expect(find.text('Other'), findsOneWidget);
  });

  testWidgets('empty state', (tester) async {
    repo = FakeRepo([]);
    await pumpList(tester);
    expect(find.text('Start collecting reviews'), findsOneWidget);
    expect(find.text('Send your first request on WhatsApp above.'), findsOneWidget);
    expect(find.text('Only you can see this list. Entries are deleted after 90 days.'), findsOneWidget);
  });

  testWidgets('load error shows the message and Try again, not an empty state', (tester) async {
    repo = FakeRepo([row('1', 'Test Customer', '919000000001')])..failList = true;
    await pumpList(tester);
    expect(find.text("Couldn't load your list."), findsOneWidget);
    expect(find.textContaining('Requests you open in WhatsApp show here'), findsNothing);
    repo.failList = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load your list."), findsNothing);
    expect(find.text('Test Customer'), findsOneWidget);
  });

  group('WhatsApp form logging', () {
    Future<void> openFlow(WidgetTester tester, {required Future<void> Function({required String phone, required String country, String? name}) onOpened, required List<Uri> launched}) async {
      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WhatsAppRequestForm(
              business: business,
              launch: (u) async {
                launched.add(u);
                return true;
              },
              onOpened: onOpened,
            ),
          ),
        ),
      )));
      await tester.enterText(find.widgetWithText(TextField, 'Customer name (optional)'), '  Test Customer ');
      await tester.enterText(find.widgetWithText(TextField, 'Phone number'), '9000000001');
      await tester.pump();
      await tester.tap(find.text('Open in WhatsApp'));
      await tester.pumpAndSettle();
    }

    testWidgets('inserts after WhatsApp opened, with the full number and country', (tester) async {
      repo = FakeRepo([]);
      final l = <Uri>[];
      final order = <String>[];
      await openFlow(tester, launched: l, onOpened: ({required phone, required country, name}) async {
        order.add('insert:${l.length}'); // WhatsApp already launched
        await repo.add(businessId: 'b', phone: phone, country: country, name: name);
      });
      expect(l, hasLength(1));
      expect(order, ['insert:1']);
      expect(repo.added.single.keys.toSet(), {'business_id', 'customer_name', 'phone', 'country'});
      expect(repo.added.single['phone'], '919000000001');
      expect(repo.added.single['country'], 'IN');
      expect(repo.added.single['customer_name'], 'Test Customer');
    });

    testWidgets('insert failure shows the exact SnackBar and WhatsApp still opened', (tester) async {
      repo = FakeRepo([])..failAdd = true;
      final l = <Uri>[];
      await openFlow(tester, launched: l, onOpened: ({required phone, required country, name}) => repo.add(businessId: 'b', phone: phone, country: country, name: name));
      expect(l, hasLength(1));
      expect(find.text("WhatsApp opened, but this request couldn't be added to your list."), findsOneWidget);
      // The form was cleared: the open is not undone.
      expect(tester.widget<TextField>(find.widgetWithText(TextField, 'Phone number')).controller!.text, isEmpty);
    });

    testWidgets('no insert when WhatsApp is not installed', (tester) async {
      var inserted = false;
      await tester.pumpWidget(ProviderScope(child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WhatsAppRequestForm(
              business: business,
              launch: (_) async => false,
              onOpened: ({required phone, required country, name}) async => inserted = true,
            ),
          ),
        ),
      )));
      await tester.enterText(find.widgetWithText(TextField, 'Phone number'), '9000000001');
      await tester.pump();
      await tester.tap(find.text('Open in WhatsApp'));
      await tester.pumpAndSettle();
      expect(inserted, isFalse);
      expect(find.text('WhatsApp is not installed.'), findsOneWidget);
    });
  });
}

Uri whatsAppUriFor(Business b, String name, String digits) => whatsAppUri(reviewRequestMessage(b, customerName: name), digits);
