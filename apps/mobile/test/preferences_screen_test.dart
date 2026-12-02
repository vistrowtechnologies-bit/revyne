import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/account/posting_time.dart';
import 'package:revyne_app/features/account/preferences_screen.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeRepo extends Fake implements BusinessRepository {
  final saves = <Map<String, Object?>>[];
  bool fail = false;

  @override
  Future<Business> updatePreferences(String id, {required List<String> products, required List<String> reviewLanguages, required String replyTone}) async {
    if (fail) throw Exception('offline');
    saves.add({'id': id, 'products': products, 'languages': reviewLanguages, 'tone': replyTone});
    return biz();
  }
}

Business biz({List<String> products = const ['Haircut'], List<String> languages = const ['en'], String tone = 'friendly', bool verified = false}) => Business(
      id: 'b1',
      ownerId: 'u1',
      name: 'Acme Salon',
      publicSlug: 'acme',
      products: products,
      reviewLanguages: languages,
      replyTone: tone,
      verifiedAt: verified ? DateTime(2026, 1, 1) : null,
    );

ProfileView gbp({String description = 'We cut hair', bool hours = true}) => ProfileView(
      profile: GbpProfile(
        title: 'Acme',
        description: description,
        phone: '+91 1',
        website: 'https://a.in',
        hours: hours ? const [DayHours('MONDAY', '10:00', '19:00')] : const [],
        specialHours: const [],
        primaryCategory: 'Salon',
      ),
      score: 50,
      items: const [],
    );

Future<FakeRepo> pump(WidgetTester tester, {Business? business, Size size = const Size(360, 800), double textScale = 1}) async {
  final repo = FakeRepo();
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      businessRepositoryProvider.overrideWithValue(repo),
      myBusinessProvider.overrideWith((ref) async => business ?? biz()),
      gbpProfileProvider.overrideWith((ref) async => gbp()),
    ],
    child: MaterialApp(
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
      home: const PreferencesScreen(),
    ),
  ));
  await tester.pumpAndSettle();
  return repo;
}

Future<void> openGroup(WidgetTester tester, String title) async {
  await tester.scrollUntilVisible(find.text(title), 200, scrollable: find.byType(Scrollable).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

Future<void> tapTip(WidgetTester tester, String tip) async {
  final f = find.byTooltip(tip);
  final list = find.byType(Scrollable).first;
  if (f.evaluate().isEmpty) {
    // Not built yet: look further down, then back up.
    await tester.drag(list, const Offset(0, -3000));
    await tester.pumpAndSettle();
    if (f.evaluate().isEmpty) {
      await tester.drag(list, const Offset(0, 6000));
      await tester.pumpAndSettle();
    }
  }
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('title and fill counters: review 3/3, posting 0/1', (tester) async {
    await pump(tester);
    expect(find.text('Preferences'), findsOneWidget);
    expect(find.text('3/3 filled'), findsOneWidget);
    expect(find.text('0/1 filled'), findsOneWidget);
    expect(find.text('Google profile basics'), findsNothing);
  });

  testWidgets('counter counts real data: 1/3 with no products and no tone', (tester) async {
    await pump(tester, business: biz(products: const [], tone: ''));
    expect(find.text('1/3 filled'), findsOneWidget);
  });

  testWidgets('Google basics counted when the business is verified', (tester) async {
    await pump(tester, business: biz(verified: true));
    expect(find.text('5/5 filled'), findsOneWidget);
    await openGroup(tester, 'Google profile basics');
    expect(find.text('Edit on the Google profile page'), findsOneWidget);
  });

  test('preferencesProgress totals', () {
    expect(preferencesProgress(business: null), (0, 0));
    expect(preferencesProgress(business: biz()), (3, 4));
    expect(preferencesProgress(business: biz(), slot: PostingSlot.evening), (4, 4));
    expect(preferencesProgress(business: biz(verified: true)), (3, 4)); // Google not loaded yet
    expect(preferencesProgress(business: biz(verified: true), google: gbp().profile, slot: PostingSlot.morning), (9, 9));
  });

  testWidgets('pencil opens edit with X and check; the value is read-only before', (tester) async {
    await pump(tester);
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Cancel'), findsNothing);
    await tapTip(tester, 'Edit Products or services');
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('Cancel'), findsOneWidget);
    expect(find.byTooltip('Save'), findsOneWidget);
  });

  testWidgets('X cancels without saving', (tester) async {
    final repo = await pump(tester);
    await tapTip(tester, 'Edit Products or services');
    await tester.enterText(find.byType(TextField), 'Haircut, Facial');
    await tapTip(tester, 'Cancel');
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Haircut'), findsOneWidget);
    expect(repo.saves, isEmpty);
  });

  testWidgets('check saves products once, trimmed and de-duplicated, other fields kept', (tester) async {
    final repo = await pump(tester);
    await tapTip(tester, 'Edit Products or services');
    await tester.enterText(find.byType(TextField), ' Haircut , facial,,haircut ');
    await tapTip(tester, 'Save');
    expect(repo.saves, [
      {'id': 'b1', 'products': ['Haircut', 'facial'], 'languages': ['en'], 'tone': 'friendly'},
    ]);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('a product over 60 characters is refused and nothing is saved', (tester) async {
    final repo = await pump(tester);
    await tapTip(tester, 'Edit Products or services');
    await tester.enterText(find.byType(TextField), 'x' * 61);
    await tapTip(tester, 'Save');
    expect(find.text('Each product can be up to 60 characters.'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(repo.saves, isEmpty);
  });

  test('parseProducts limits', () {
    expect(parseProducts('a, b'), ['a', 'b']);
    expect(() => parseProducts(List.generate(21, (i) => 'p$i').join(',')), throwsException);
  });

  testWidgets('a failed save keeps the edit open with an error', (tester) async {
    final repo = await pump(tester);
    repo.fail = true;
    await tapTip(tester, 'Edit Products or services');
    await tester.enterText(find.byType(TextField), 'Facial');
    await tapTip(tester, 'Save');
    expect(find.text('offline'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('languages: pencil, pick, check saves once; X cancels', (tester) async {
    final repo = await pump(tester);
    await tapTip(tester, 'Edit Review languages');
    await tester.tap(find.text('Hindi'));
    await tester.pumpAndSettle();
    await tapTip(tester, 'Cancel');
    expect(repo.saves, isEmpty);

    await tapTip(tester, 'Edit Review languages');
    await tester.tap(find.text('Hindi'));
    await tester.pumpAndSettle();
    await tapTip(tester, 'Save');
    expect(repo.saves, [
      {'id': 'b1', 'products': ['Haircut'], 'languages': ['en', 'hi'], 'tone': 'friendly'},
    ]);
  });

  testWidgets('languages: the last language cannot be removed', (tester) async {
    final repo = await pump(tester);
    await tapTip(tester, 'Edit Review languages');
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    await tapTip(tester, 'Save'); // unchanged, so nothing is sent
    expect(repo.saves, isEmpty);
  });

  testWidgets('reply tone: choose another and save once', (tester) async {
    final repo = await pump(tester);
    await tapTip(tester, 'Edit Reply tone');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Formal').last);
    await tester.pumpAndSettle();
    await tapTip(tester, 'Save');
    expect(repo.saves, [
      {'id': 'b1', 'products': ['Haircut'], 'languages': ['en'], 'tone': 'formal'},
    ]);
  });

  group('posting time', () {
    testWidgets('shows the honest hint and Not set', (tester) async {
      await pump(tester);
      await openGroup(tester, 'Posting');
      expect(find.text('Used as the suggested time when you schedule a post.'), findsOneWidget);
      expect(find.text('Not set'), findsOneWidget);
    });

    testWidgets('presets are offered, saving stores the slot on the device and the counter turns 1/1', (tester) async {
      await pump(tester);
      await openGroup(tester, 'Posting');
      await tapTip(tester, 'Edit Posting time');
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text('Morning (9 to 11)'), findsOneWidget);
      expect(find.text('Afternoon (12 to 3)'), findsOneWidget);
      expect(find.text('Evening (5 to 8)'), findsOneWidget);
      await tester.tap(find.text('Evening (5 to 8)').last);
      await tester.pumpAndSettle();
      await tapTip(tester, 'Save');
      expect((await SharedPreferences.getInstance()).getString('posting_time_slot'), 'evening');
      expect(find.text('Evening (5 to 8)'), findsOneWidget);
      expect(find.text('1/1 filled'), findsOneWidget);
    });

    testWidgets('a saved slot loads on open', (tester) async {
      SharedPreferences.setMockInitialValues({'posting_time_slot': 'morning'});
      await pump(tester);
      await tester.pumpAndSettle();
      expect(find.text('1/1 filled'), findsOneWidget);
      await openGroup(tester, 'Posting');
      expect(find.text('Morning (9 to 11)'), findsOneWidget);
    });
  });

  group('festival posts', () {
    testWidgets('six switches, all off, counter 0/6; toggling updates it and the device copy', (tester) async {
      await pump(tester);
      expect(find.text('0/6 on'), findsOneWidget);
      await openGroup(tester, 'Festival posts');
      expect(find.textContaining('Pick the festivals you celebrate.'), findsOneWidget);
      expect(find.byType(Switch), findsNWidgets(6));
      for (final w in tester.widgetList<Switch>(find.byType(Switch))) {
        expect(w.value, isFalse);
      }
      for (final label in ['Hindu', 'Muslim', 'Christian', 'Sikh', 'Jain', 'Buddhist']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.textContaining('thnic'), findsNothing);
      await tester.ensureVisible(find.text('Sikh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sikh'));
      await tester.pumpAndSettle();
      expect(find.text('1/6 on'), findsOneWidget);
      expect((await SharedPreferences.getInstance()).getString('festival_religions'), '["sikh"]');
      await tester.ensureVisible(find.text('Sikh'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sikh'));
      await tester.pumpAndSettle();
      expect(find.text('0/6 on'), findsOneWidget);
    });

    testWidgets('a saved pick loads on open', (tester) async {
      SharedPreferences.setMockInitialValues({'festival_religions': '["hindu","jain"]'});
      await pump(tester);
      expect(find.text('2/6 on'), findsOneWidget);
    });

    for (final size in [const Size(360, 800), const Size(360, 640)]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()} text $scale', (tester) async {
          await pump(tester, size: size, textScale: scale);
          await openGroup(tester, 'Festival posts');
          await tester.drag(find.byType(ListView), const Offset(0, -3000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(Switch), findsNWidgets(6));
        });
      }
    }
  });

  for (final size in [const Size(360, 800), const Size(360, 640)]) {
    testWidgets('no overflow at ${size.width.toInt()}x${size.height.toInt()}, groups open, editing, big text', (tester) async {
      await pump(tester, business: biz(verified: true, products: const ['Haircut', 'Beard trim', 'Hair colour', 'Bridal makeup']), size: size, textScale: 1.3);
      expect(tester.takeException(), isNull);
      await openGroup(tester, 'Google profile basics');
      await openGroup(tester, 'Posting');
      await tapTip(tester, 'Edit Review languages');
      expect(tester.takeException(), isNull);
      await tapTip(tester, 'Edit Posting time');
      expect(tester.takeException(), isNull);
      await tester.drag(find.byType(ListView), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }
}
