import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/google_profile/business_logo.dart';
import 'package:revyne_app/features/shell/app_drawer.dart';
import 'package:revyne_app/features/shell/home_shell.dart' show shellScaffoldKey;

GbpPhoto photo(String category, String url) => GbpPhoto(name: 'n-$category', url: url, category: category);

Business business({bool verified = true, String? city = 'Pune'}) => Business(
      id: 'b1',
      ownerId: 'u1',
      name: 'Acme Salon',
      publicSlug: 'acme',
      city: city,
      verifiedAt: verified ? DateTime(2026, 1, 1) : null,
    );

void tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(900, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget host({Business? biz, List<GbpPhoto> photos = const []}) => ProviderScope(
      overrides: [
        myBusinessProvider.overrideWith((ref) async => biz ?? business()),
        gbpPhotosProvider.overrideWith((ref) async => PhotoPage(photos, photos.length)),
      ],
      child: MaterialApp(
        home: Scaffold(
          drawer: const AppDrawer(),
          body: Builder(builder: (context) => TextButton(onPressed: () => Scaffold.of(context).openDrawer(), child: const Text('open'))),
        ),
      ),
    );

void main() {
  group('logoUrl', () {
    test('picks the LOGO photo', () {
      expect(logoUrl([photo('ADDITIONAL', 'a'), photo('LOGO', 'l')]), 'l');
    });
    test('LOGO wins over PROFILE', () {
      expect(logoUrl([photo('PROFILE', 'p'), photo('LOGO', 'l')]), 'l');
    });
    test('falls back to PROFILE', () {
      expect(logoUrl([photo('COVER', 'c'), photo('PROFILE', 'p')]), 'p');
    });
    test('null when there is none (a cover photo is not a logo)', () {
      expect(logoUrl([photo('COVER', 'c'), photo('ADDITIONAL', 'a')]), isNull);
      expect(logoUrl(const []), isNull);
    });
    test('ignores a logo with an empty address', () {
      expect(logoUrl([photo('LOGO', '')]), isNull);
    });
  });

  group('logoInitial', () {
    test('first letter, upper case', () => expect(logoInitial('acme salon'), 'A'));
    test('trims spaces', () => expect(logoInitial('  vistrow'), 'V'));
    test('empty or null gives ?', () {
      expect(logoInitial(''), '?');
      expect(logoInitial(null), '?');
    });
  });

  group('drawerItems', () {
    test('rows are in the owner-chosen order', () {
      expect(drawerItems().map((i) => i.key).toList(),
          ['google', 'report', 'stats', 'keywords', 'plan', 'prefs', 'templates', 'activity', 'account']);
    });
  });

  testWidgets('drawer shows the business, the rows and Sign out', (tester) async {
    tall(tester);
    await tester.pumpWidget(host());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Acme Salon'), findsOneWidget);
    expect(find.text('Pune'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
    expect(find.text('Keywords'), findsOneWidget);
    expect(find.text('My plan'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
    expect(find.text('Google Profile'), findsOneWidget);
    expect(find.byKey(const Key('drawer-signout')), findsOneWidget);
  });

  testWidgets('not linked: Google Profile is still there (it is where you connect)', (tester) async {
    tall(tester);
    await tester.pumpWidget(host(biz: business(verified: false)));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Google Profile'), findsOneWidget);
    expect(find.text('Reports'), findsOneWidget);
  });

  testWidgets('without a logo the header shows the first letter, never an invented image', (tester) async {
    await tester.pumpWidget(host(photos: [photo('COVER', 'c')]));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('Sign out asks first and Cancel leaves you signed in', (tester) async {
    tall(tester);
    await tester.pumpWidget(host());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('drawer-signout')));
    await tester.pumpAndSettle();
    expect(find.text('Sign out of RevYne?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out of RevYne?'), findsNothing);
  });

  testWidgets('a menu button inside a screen with its own Scaffold still opens the shell drawer', (tester) async {
    tall(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        myBusinessProvider.overrideWith((ref) async => business()),
        gbpPhotosProvider.overrideWith((ref) async => const PhotoPage([], 0)),
      ],
      child: MaterialApp(
        home: Scaffold(
          key: shellScaffoldKey,
          drawer: const AppDrawer(),
          // Like HomeScreen: a Scaffold of its own, with no drawer.
          body: Scaffold(
            body: IconButton(key: const Key('home-menu'), icon: const Icon(Icons.menu), onPressed: () => shellScaffoldKey.currentState?.openDrawer()),
          ),
        ),
      ),
    ));
    await tester.tap(find.byKey(const Key('home-menu')));
    await tester.pumpAndSettle();
    expect(find.text('Reports'), findsOneWidget);
  });

  testWidgets('everything fits a normal phone without scrolling (header, 7 rows, Sign out)', (tester) async {
    // 412 x 800 dp, the common Android phone size.
    tester.view.physicalSize = const Size(412 * 2.625, 800 * 2.625);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host());
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final signOut = tester.getRect(find.byKey(const Key('drawer-signout')));
    expect(signOut.bottom, lessThanOrEqualTo(800), reason: 'Sign out must be on screen without scrolling');
    final header = tester.getRect(find.byKey(const Key('drawer-header')));
    expect(header.height, lessThan(140), reason: 'header is one short row');
  });
}
