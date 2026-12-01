import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/account/account_logic.dart';
import 'package:revyne_app/features/account/account_sections.dart';
import 'package:revyne_app/features/account/plan_screen.dart';
import 'package:revyne_app/features/account/subscription_provider.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> pump(WidgetTester tester, Subscription? sub, {List<Uri>? opened, Size size = const Size(360, 800)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [subscriptionProvider.overrideWith((ref) async => sub)],
    child: MaterialApp(home: PlanScreen(launch: (u, m) async {
      expect(m, LaunchMode.externalApplication);
      opened?.add(u);
      return true;
    })),
  ));
  await tester.pumpAndSettle();
}

const paid = Subscription(plan: 'pro', status: SubStatus.active, provider: 'google_play');

void main() {
  testWidgets('free: plan card, no payments, no cancel, coming-soon note', (tester) async {
    await pump(tester, null);
    expect(find.byType(PlanCard), findsOneWidget);
    expect(find.text('Free plan'), findsOneWidget);
    expect(find.text('BILLING HISTORY'), findsOneWidget);
    expect(find.text('No payments yet.'), findsOneWidget);
    expect(find.text('Cancel plan'), findsNothing);
    expect(find.text('Plans and prices are coming soon.'), findsOneWidget);
  });

  testWidgets('paid: Cancel plan opens the Play subscriptions page externally', (tester) async {
    final opened = <Uri>[];
    await pump(tester, paid, opened: opened);
    expect(find.text('Pro plan'), findsOneWidget);
    await tester.tap(find.text('Cancel plan'));
    await tester.pump();
    expect(opened.single.toString(), 'https://play.google.com/store/account/subscriptions');
    expect(cancelPlanUri, opened.single);
  });

  testWidgets('cancelled paid plan shows no Cancel plan', (tester) async {
    await pump(tester, const Subscription(plan: 'pro', status: SubStatus.cancelled, provider: 'google_play'));
    expect(find.text('Cancel plan'), findsNothing);
  });

  testWidgets('no price text, no overflow at 360x640', (tester) async {
    await pump(tester, paid, size: const Size(360, 640));
    expect(tester.takeException(), isNull);
    final texts = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join(' ');
    expect(RegExp(r'₹|\$|Rs\.?|per month|/mo|% off|offer|limited', caseSensitive: false).hasMatch(texts), isFalse);
  });
}
