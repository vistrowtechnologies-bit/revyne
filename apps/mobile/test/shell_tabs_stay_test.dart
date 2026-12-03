import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/shell/home_shell.dart';

late BuildContext homeContext;

late GoRouter testRouter;

Widget app() {
  final router = testRouter = GoRouter(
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
              routes: [GoRoute(path: 'google', builder: (_, _) => const Scaffold(body: Text('sub page body')))],
            ),
          ]),
          StatefulShellBranch(routes: [GoRoute(path: '/reviews', builder: (_, _) => const Scaffold(body: Text('reviews body')))]),
          StatefulShellBranch(routes: [GoRoute(path: '/get-reviews', builder: (_, _) => const Scaffold(body: Text('get body')))]),
          StatefulShellBranch(routes: [GoRoute(path: '/google', builder: (_, _) => const Scaffold(body: Text('google body')))]),
          StatefulShellBranch(routes: [GoRoute(path: '/account', builder: (_, _) => const Scaffold(body: Text('account body')))]),
        ],
      ),
    ],
  );
  return ProviderScope(
    overrides: [
      myBusinessProvider.overrideWith((ref) async => Business(id: 'b', ownerId: 'u', name: 'Acme', publicSlug: 'a')),
      gbpPhotosProvider.overrideWith((ref) async => const PhotoPage([], 0)),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  testWidgets('a page opened with pushInShell keeps the bottom tabs, and Back closes the page before changing tabs', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('Reviews'), findsOneWidget); // a bottom tab label

    pushInShell(homeContext, const Scaffold(body: Center(child: Text('pushed page'))));
    await tester.pumpAndSettle();
    expect(find.text('pushed page'), findsOneWidget);
    expect(find.text('Reviews'), findsOneWidget, reason: 'tabs stay visible under the pushed page');
    expect(find.text('Photos'), findsOneWidget);

    await tester.binding.handlePopRoute(); // Android Back
    await tester.pumpAndSettle();
    expect(find.text('pushed page'), findsNothing, reason: 'Back closes the page first');
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('Back closes the open side menu first and stays on the same tab', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    shellScaffoldKey.currentState!.openDrawer();
    await tester.pumpAndSettle();
    expect(shellScaffoldKey.currentState!.isDrawerOpen, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(shellScaffoldKey.currentState!.isDrawerOpen, isFalse);
    expect(find.text('home body'), findsOneWidget);
  });

  testWidgets('bottom tabs are Home, Reviews, Get Reviews, Posts, Photos; the selected one has a light brand tint', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    for (final label in ['Home', 'Reviews', 'Get Reviews', 'Posts', 'Photos']) {
      expect(find.text(label), findsWidgets, reason: '$label tab');
    }
    expect(find.text('Google'), findsNothing, reason: 'Google is no longer a tab');
    expect(find.text('Account'), findsNothing, reason: 'Account is no longer a tab');
    Color? tint(String l) => ((tester.widget<Container>(find.byKey(Key('tab-$l'))).decoration) as BoxDecoration).color;
    expect(tint('Home'), isNot(Colors.transparent));
    expect(tint('Reviews'), Colors.transparent);
    // Tapping Posts moves the tint.
    await tester.tap(find.text('Posts'));
    await tester.pumpAndSettle();
    expect(tint('Posts'), isNot(Colors.transparent));
    expect(tint('Home'), Colors.transparent);
  });

  testWidgets('the selected tab shows the filled icon, the others the outlined one', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    IconData iconOf(String l) => tester.widget<Icon>(find.descendant(of: find.byKey(Key('tab-$l')), matching: find.byType(Icon))).icon!;
    expect(iconOf('Home'), Icons.home_rounded);
    expect(iconOf('Reviews'), Icons.chat_bubble_outline_rounded);
    await tester.tap(find.text('Reviews'));
    await tester.pumpAndSettle();
    expect(iconOf('Reviews'), Icons.chat_bubble_rounded);
    expect(iconOf('Home'), Icons.home_outlined);
  });

  testWidgets('no tab is highlighted on a Home sub-page; the tint returns on /home', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    Color? tint(String l) => ((tester.widget<Container>(find.byKey(Key('tab-$l'))).decoration) as BoxDecoration).color;
    testRouter.go('/home/google');
    await tester.pumpAndSettle();
    expect(find.text('sub page body'), findsOneWidget);
    for (final l in ['Home', 'Reviews', 'Posts', 'Photos']) {
      expect(tint(l), Colors.transparent, reason: '$l not highlighted on a sub-page');
    }
    await tester.tap(find.text('Home')); // Home goes back to the Home root
    await tester.pumpAndSettle();
    expect(find.text('home body'), findsOneWidget);
    expect(tint('Home'), isNot(Colors.transparent));
  });
}
