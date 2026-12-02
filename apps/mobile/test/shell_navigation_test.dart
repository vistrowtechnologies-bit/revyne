import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/shell/home_shell.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:revyne_app/features/shell/app_header.dart';

late BuildContext homeContext;
late GoRouter router;

class _Auth extends Fake implements GoTrueClient {
  @override
  User? get currentUser => null;
}

class _Client extends Fake implements SupabaseClient {
  @override
  GoTrueClient get auth => _Auth();
}

class PageA extends StatelessWidget {
  const PageA({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('page a'), actions: const [MenuAction()]));
}

class PageB extends StatelessWidget {
  const PageB({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('page b'));
}

Scaffold page(String text) => Scaffold(appBar: AppBar(title: Text(text), actions: const [MenuAction()]), body: Text('$text body'));

Widget app({double textScale = 1}) {
  router = GoRouter(
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => HomeShell(navigationShell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(
              path: '/home',
              builder: (_, _) => Scaffold(
                body: Builder(builder: (context) {
                  homeContext = context;
                  return const Center(child: Text('home body'));
                }),
              ),
              routes: [
                GoRoute(path: 'google', builder: (_, _) => page('google sub')),
                GoRoute(path: 'account', builder: (_, _) => page('account sub')),
              ],
            ),
          ]),
          StatefulShellBranch(routes: [GoRoute(path: '/reviews', builder: (_, _) => page('reviews'))]),
          StatefulShellBranch(routes: [GoRoute(path: '/get-reviews', builder: (_, _) => page('get'))]),
          StatefulShellBranch(routes: [GoRoute(path: '/posts', builder: (_, _) => page('posts'))]),
          StatefulShellBranch(routes: [GoRoute(path: '/photos', builder: (_, _) => page('photos'))]),
        ],
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      myBusinessProvider.overrideWith((ref) async => Business(id: 'b', ownerId: 'u', name: 'Acme', publicSlug: 'a')),
      gbpPhotosProvider.overrideWith((ref) async => const PhotoPage([], 0)),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      // The test font is about twice as wide as the real one.
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)), child: child!),
    ),
  );
}

void size(WidgetTester tester, double w, double h) {
  tester.view.physicalSize = Size(w, h);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('wide layout (>= 900 dp): the menu opens the drawer and Back closes it', (tester) async {
    size(tester, 1100, 800);
    await tester.pumpWidget(app(textScale: 0.5));
    await tester.pumpAndSettle();
    router.go('/reviews');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-menu')));
    await tester.pumpAndSettle();
    expect(shellScaffoldKey.currentState!.isDrawerOpen, isTrue, reason: 'MenuAction must work on a wide screen');
    expect(find.byKey(const Key('drawer-report')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(shellScaffoldKey.currentState!.isDrawerOpen, isFalse);
    expect(find.text('reviews body'), findsOneWidget, reason: 'Back closed the drawer only');
  });

  testWidgets('Back closes the drawer first even when it was opened from a page pushed on the tab', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    pushInShell(homeContext, const PageA());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-menu')));
    await tester.pumpAndSettle();
    expect(shellScaffoldKey.currentState!.isDrawerOpen, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(shellScaffoldKey.currentState!.isDrawerOpen, isFalse, reason: 'drawer closes first');
    expect(find.text('page a'), findsOneWidget, reason: 'the pushed page is still there');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('page a'), findsNothing, reason: 'the next Back closes the page');
  });

  testWidgets('the Get Reviews circle does not overlap page content: the body ends above it', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    final body = tester.getRect(find.ancestor(of: find.text('home body'), matching: find.byType(Scaffold)).first);
    final circle = tester.getRect(find.byIcon(Icons.qr_code_2_rounded));
    final circleTop = tester.getTopLeft(find.ancestor(of: find.byIcon(Icons.qr_code_2_rounded), matching: find.byType(Container)).first).dy;
    expect(body.bottom, lessThanOrEqualTo(circleTop), reason: 'page ends above the circle ($circle)');
    // The whole circle is still tappable, including its top edge.
    await tester.tapAt(Offset(circle.center.dx, circleTop + 3));
    await tester.pumpAndSettle();
    expect(find.text('get body'), findsOneWidget);
  });

  testWidgets('Back after a context.go goes to the tab the owner came from', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reviews'));
    await tester.pumpAndSettle();
    router.go('/photos'); // like the avatar or a card: not the tab bar
    await tester.pumpAndSettle();
    expect(find.text('photos body'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('reviews body'), findsOneWidget, reason: 'back to Reviews, not Home');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('popTabToRoot closes pushed pages; topShellPageName names the page on top', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(topShellPageName(), isNull);
    pushInShell(homeContext, const PageA());
    await tester.pumpAndSettle();
    expect(topShellPageName(), 'PageA');
    pushInShell(homeContext, const PageB());
    await tester.pumpAndSettle();
    expect(topShellPageName(), 'PageB');
    popTabToRoot();
    await tester.pumpAndSettle();
    expect(topShellPageName(), isNull);
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('drawer: Google Profile while a page is pushed shows the Google Profile page', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    router.go('/home/google');
    await tester.pumpAndSettle();
    pushInShell(homeContext, const PageA());
    await tester.pumpAndSettle();
    expect(find.text('page a'), findsOneWidget);
    await tester.tap(find.byKey(const Key('home-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('drawer-google')));
    await tester.pumpAndSettle();
    expect(find.text('page a'), findsNothing, reason: 'the pushed page no longer hides the target');
    expect(find.text('google sub body'), findsOneWidget);
  });

  testWidgets('Home tab from a menu page pushed on a sub page returns to Home, not one page back', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    router.go('/home/account'); // Account
    await tester.pumpAndSettle();
    pushInShell(homeContext, const PageA()); // Preferences
    await tester.pumpAndSettle();
    expect(find.text('page a'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tab-Home')));
    await tester.pumpAndSettle();
    expect(find.text('page a'), findsNothing);
    expect(find.text('account sub body'), findsNothing, reason: 'not one page back');
    expect(find.text('home body'), findsOneWidget);
    expect(topShellPageName(), isNull);
  });

  testWidgets('Home tab while already on Home with a pushed page pops it', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    pushInShell(homeContext, const PageA());
    await tester.pumpAndSettle();
    pushInShell(homeContext, const PageB());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-Home')));
    await tester.pumpAndSettle();
    expect(find.text('page a'), findsNothing);
    expect(find.text('page b'), findsNothing);
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('a tab tap from a page pushed on another tab pops it and shows the target root', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-Reviews')));
    await tester.pumpAndSettle();
    pushInShell(tester.element(find.text('reviews body')), const PageA());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-Posts')));
    await tester.pumpAndSettle();
    expect(find.text('posts body'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tab-Reviews')));
    await tester.pumpAndSettle();
    expect(find.text('page a'), findsNothing, reason: 'Reviews shows its first page again');
    expect(find.text('reviews body'), findsOneWidget);
  });

  testWidgets('Back does not return to a sub page already left with Back', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    router.go('/home/account');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute(); // leave Account with Back
    await tester.pumpAndSettle();
    expect(find.text('home body'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tab-Posts')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('account sub body'), findsNothing, reason: 'Account was left already');
    expect(find.text('home body'), findsOneWidget);
    await tester.binding.handlePopRoute(); // Home: first Back only warns
    await tester.pumpAndSettle();
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('Back after Account then Posts goes Account-free: Posts, Home (stale sub page dropped)', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    router.go('/home/account');
    await tester.pumpAndSettle();
    pushInShell(homeContext, const PageA());
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute(); // closes Preferences
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute(); // closes Account
    await tester.pumpAndSettle();
    router.go('/posts'); // not the tab bar
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('account sub body'), findsNothing);
    expect(find.text('page a'), findsNothing);
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('Back with the drawer open closes the drawer first after tab changes', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-Posts')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-menu')));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(shellScaffoldKey.currentState!.isDrawerOpen, isFalse);
    expect(find.text('posts body'), findsOneWidget, reason: 'drawer used up this Back');
  });

  testWidgets('Account opened from Posts: Back closes Account, then Posts, then Home, never Account again', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-Posts')));
    await tester.pumpAndSettle();
    router.go('/home/account'); // drawer: Account
    await tester.pumpAndSettle();
    expect(find.text('account sub body'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('account sub body'), findsNothing, reason: 'Back closes the Account page');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('posts body'), findsOneWidget, reason: 'then the tab it came from');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('account sub body'), findsNothing, reason: 'Account was left with Back');
    expect(find.text('home body'), findsOneWidget);
  });

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<void> tapTab(WidgetTester tester, String name) async {
    await tester.tap(find.byKey(Key('tab-$name')));
    await tester.pumpAndSettle();
  }

  const exitHint = 'Press back again to exit';

  testWidgets('Reviews, Posts, then the Home tab: Back shows the exit hint and stays on Home', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tapTab(tester, 'Reviews');
    await tapTab(tester, 'Posts');
    await tapTab(tester, 'Home');
    expect(find.text('home body'), findsOneWidget);
    await back(tester);
    expect(find.text(exitHint), findsOneWidget, reason: 'Home is the top level: first Back only warns');
    expect(find.text('home body'), findsOneWidget);
    expect(find.text('reviews body'), findsNothing, reason: 'old history must not be walked from Home');
  });

  testWidgets('Posts then Back goes Home, then Back again shows the exit hint', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tapTab(tester, 'Posts');
    await back(tester);
    expect(find.text('home body'), findsOneWidget);
    expect(find.text(exitHint), findsNothing, reason: 'the first Back only left Posts');
    await back(tester);
    expect(find.text(exitHint), findsOneWidget);
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('Reviews, Posts: Back goes Reviews, then Home, then shows the exit hint', (tester) async {
    size(tester, 400, 800);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    await tapTab(tester, 'Reviews');
    await tapTab(tester, 'Posts');
    await back(tester);
    expect(find.text('reviews body'), findsOneWidget, reason: 'history between non-Home tabs still works');
    await back(tester);
    expect(find.text('home body'), findsOneWidget);
    expect(find.text(exitHint), findsNothing);
    await back(tester);
    expect(find.text(exitHint), findsOneWidget);
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('the avatar in the header is a labelled 48 dp button', (tester) async {
    size(tester, 400, 800);
    // The header lives on tab pages; mount it on its own under the same providers.
    await tester.pumpWidget(ProviderScope(
      overrides: [
        supabaseProvider.overrideWithValue(_Client()),
        myPhotoUrlProvider.overrideWith((ref) async => null),
      ],
      child: const MaterialApp(home: Scaffold(body: AppHeader())),
    ));
    await tester.pump();
    final node = find.bySemanticsLabel('Account');
    expect(node, findsOneWidget);
    expect(tester.getSize(node).shortestSide, greaterThanOrEqualTo(48));
  });
}
