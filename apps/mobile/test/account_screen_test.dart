import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/supabase/supabase_providers.dart';
import 'package:revyne_app/features/account/account_logic.dart';
import 'package:revyne_app/features/account/account_screen.dart';
import 'package:revyne_app/features/account/subscription_provider.dart';
import 'package:revyne_app/features/auth/auth_repository.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';
import 'package:revyne_app/features/profile/user_avatar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// SAFETY: nothing here may delete the account, sign out, touch the network, launch a URL or
// change data. The fakes below record any such call and every test asserts the log is empty.
final calls = <String>[];

class _Auth extends Fake implements GoTrueClient {
  @override
  User? get currentUser => null;
}

class _Client extends Fake implements SupabaseClient {
  @override
  GoTrueClient get auth => _Auth();
  @override
  FunctionsClient get functions {
    calls.add('functions');
    throw StateError('account-delete must never be reached in a test');
  }
}

class _AuthRepo extends Fake implements AuthRepository {
  @override
  Future<void> signOut() async => calls.add('signOut');
}

Business business({List<String> products = const ['Haircut'], List<String> languages = const ['en'], String tone = 'friendly', bool verified = false}) => Business(
      id: 'b1',
      ownerId: 'u1',
      name: 'Acme Salon',
      publicSlug: 'acme',
      city: 'Pune',
      products: products,
      reviewLanguages: languages,
      replyTone: tone,
      verifiedAt: verified ? DateTime(2026, 1, 1) : null,
    );

ProfileView gbp({String description = 'We cut hair', String phone = '+91 1', String website = 'https://a.in', bool hours = true, String? category = 'Salon'}) => ProfileView(
      profile: GbpProfile(
        title: 'Acme',
        description: description,
        phone: phone,
        website: website,
        hours: hours ? const [DayHours('MONDAY', '10:00', '19:00')] : const [],
        specialHours: const [],
        primaryCategory: category,
      ),
      score: 50,
      items: const [],
    );

Subscription sub(SubStatus s, {String plan = 'pro', DateTime? end, String? provider = 'google_play'}) => Subscription(plan: plan, status: s, periodEnd: end, provider: provider);

Future<void> pump(
  WidgetTester tester, {
  Future<Subscription?> Function()? plan,
  Business? biz,
  Future<ProfileView> Function()? profile,
}) async {
  calls.clear();
  tester.view.physicalSize = const Size(420, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      supabaseProvider.overrideWithValue(_Client()),
      authRepositoryProvider.overrideWithValue(_AuthRepo()),
      myPhotoUrlProvider.overrideWith((ref) async => null),
      myBusinessProvider.overrideWith((ref) async => biz ?? business()),
      subscriptionProvider.overrideWith((ref) => (plan ?? () async => null)()),
      gbpProfileProvider.overrideWith((ref) => (profile ?? () async => gbp())()),
    ],
    child: const MaterialApp(home: AccountScreen()),
  ));
  await tester.pumpAndSettle();
}

Future<void> open(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.textContaining(title));
  await tester.pumpAndSettle();
  await tester.tap(find.textContaining(title));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() => expect(calls, isEmpty, reason: 'no delete / sign-out / network call may happen'));

  group('plan card', () {
    testWidgets('no row: Free plan, grey Free, nothing charged', (tester) async {
      await pump(tester);
      expect(find.text('Free plan'), findsNWidgets(2)); // profile pill + plan card
      expect(find.text('Free'), findsOneWidget);
      expect(find.text('No payment method is on file and nothing is charged.'), findsOneWidget);
      expect(find.text("Paid plans aren't available yet."), findsOneWidget);
      expect(find.text('Manage in Google Play'), findsNothing);
    });

    testWidgets('free plan row', (tester) async {
      await pump(tester, plan: () async => sub(SubStatus.active, plan: 'free'));
      expect(find.text('Free plan'), findsNWidgets(2));
      expect(find.text('Free'), findsOneWidget);
    });

    testWidgets('active google_play: pill, date, Google Play line and link; profile pill shows the plan', (tester) async {
      await pump(tester, plan: () async => sub(SubStatus.active, end: DateTime(2026, 12, 27)));
      expect(find.text('Pro plan'), findsNWidgets(2));
      expect(find.text('Free plan'), findsNothing);
      expect(find.text('Active'), findsOneWidget);
      expect(find.text('Next billing date: 27 Dec 2026.'), findsOneWidget);
      expect(find.text('Manage or cancel it in Google Play.'), findsOneWidget);
      expect(find.text('Manage in Google Play'), findsOneWidget);
    });

    testWidgets('active with another provider: contact support, no link', (tester) async {
      await pump(tester, plan: () async => sub(SubStatus.active, end: DateTime(2026, 12, 27), provider: 'razorpay'));
      expect(find.text('To cancel, contact support.'), findsOneWidget);
      expect(find.text('Manage or cancel it in Google Play.'), findsNothing);
      expect(find.text('Manage in Google Play'), findsNothing);
    });

    testWidgets('pending', (tester) async {
      await pump(tester, plan: () async => sub(SubStatus.pending));
      expect(find.text('Confirming'), findsOneWidget);
      expect(find.text('Your payment is being confirmed. This usually takes a few minutes.'), findsOneWidget);
    });

    testWidgets('past_due', (tester) async {
      await pump(tester, plan: () async => sub(SubStatus.pastDue));
      expect(find.text('Payment failed'), findsOneWidget);
      expect(find.text('The last payment did not go through. Update your payment method to keep your plan.'), findsOneWidget);
    });

    testWidgets('cancelled, end date ahead', (tester) async {
      await pump(tester, plan: () async => sub(SubStatus.cancelled, end: DateTime(2099, 1, 5)));
      expect(find.text('Cancelled'), findsOneWidget);
      expect(find.text('Cancelled. You keep your plan until 5 Jan 2099.'), findsOneWidget);
    });

    testWidgets('cancelled, end date passed', (tester) async {
      await pump(tester, plan: () async => sub(SubStatus.cancelled, end: DateTime(2020, 3, 9)));
      expect(find.text('This plan was cancelled.'), findsOneWidget);
    });

    testWidgets('expired', (tester) async {
      await pump(tester, plan: () async => sub(SubStatus.expired, end: DateTime(2020, 3, 9)));
      expect(find.text('Ended'), findsOneWidget);
      expect(find.text('Ended on 9 Mar 2020.'), findsOneWidget);
      expect(find.text('Manage in Google Play'), findsNothing);
    });

    testWidgets('no prices or refund terms on the screen', (tester) async {
      await pump(tester, plan: () async => sub(SubStatus.active, end: DateTime(2026, 12, 27)));
      final all = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join(' ').toLowerCase();
      expect(all, isNot(contains('₹')));
      expect(all, isNot(contains('refund')));
    });

    testWidgets('loading shows a placeholder, not Free plan', (tester) async {
      calls.clear();
      tester.view.physicalSize = const Size(420, 4200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final never = Future<Subscription?>.delayed(const Duration(days: 1));
      await tester.pumpWidget(ProviderScope(
        overrides: [
          supabaseProvider.overrideWithValue(_Client()),
          authRepositoryProvider.overrideWithValue(_AuthRepo()),
          myPhotoUrlProvider.overrideWith((ref) async => null),
          myBusinessProvider.overrideWith((ref) async => business()),
          subscriptionProvider.overrideWith((ref) => never),
          gbpProfileProvider.overrideWith((ref) async => gbp()),
        ],
        child: const MaterialApp(home: AccountScreen()),
      ));
      await tester.pump();
      expect(find.text('Loading your plan…'), findsOneWidget);
      expect(find.text('Free plan'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(days: 2));
    });

    testWidgets('load error shows Try again, never Free plan, and retry reloads', (tester) async {
      var n = 0;
      await pump(tester, plan: () async {
        n++;
        if (n == 1) throw Exception('offline');
        return sub(SubStatus.pending);
      });
      expect(find.text("Couldn't load your plan."), findsOneWidget);
      expect(find.text('Free plan'), findsNothing);
      await tester.ensureVisible(find.text('Try again'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(n, 2);
      expect(find.text("Couldn't load your plan."), findsNothing);
      expect(find.text('Confirming'), findsOneWidget);
    });
  });

  group('preferences', () {
    testWidgets('review page counter from real data: 3/3', (tester) async {
      await pump(tester);
      expect(find.text('3/3 filled'), findsOneWidget);
    });

    testWidgets('review page counter from real data: 1/3', (tester) async {
      await pump(tester, biz: business(products: const [], tone: ''));
      expect(find.text('1/3 filled'), findsOneWidget);
    });

    testWidgets('missing review page items show Not added yet', (tester) async {
      await pump(tester, biz: business(products: const []));
      await open(tester, 'Review page');
      expect(find.text('Not added yet'), findsOneWidget);
      expect(find.text('Products or services'), findsOneWidget);
      expect(find.text('Friendly'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Edit products, tone & languages'), findsOneWidget);
    });

    testWidgets('Google basics hidden when Google is not linked', (tester) async {
      await pump(tester);
      expect(find.text('Google profile basics'), findsNothing);
      expect(find.text('Loading your Google profile…'), findsNothing);
    });

    testWidgets('Google basics counted from the real profile, missing rows say Not added yet', (tester) async {
      await pump(tester, biz: business(verified: true), profile: () async => gbp(description: '', website: '', hours: false, category: null));
      expect(find.text('1/5 filled'), findsOneWidget);
      await open(tester, 'Google profile basics');
      expect(find.text('Not added yet'), findsNWidgets(4));
      expect(find.text('+91 1'), findsOneWidget);
      expect(find.text('Edit on the Google profile page'), findsOneWidget);
    });

    testWidgets('Google basics complete is 5/5', (tester) async {
      await pump(tester, biz: business(verified: true));
      expect(find.text('5/5 filled'), findsOneWidget);
    });

    testWidgets('Google profile load error is reported', (tester) async {
      await pump(tester, biz: business(verified: true), profile: () async => throw Exception('x'));
      expect(find.text("Couldn't load your Google profile."), findsOneWidget);
    });

    testWidgets('AI reply length & language row is there', (tester) async {
      await pump(tester);
      expect(find.text('AI reply length & language'), findsOneWidget);
    });
  });

  group('delete account', () {
    testWidgets('shows exactly what is removed, and the Google line, before the button', (tester) async {
      await pump(tester);
      expect(find.text('Deleting your account removes:'), findsOneWidget);
      for (final t in [
        'your RevYne account and profile photo',
        'your business, review page and QR link (the QR stops working)',
        'review page visits and private messages',
        'review requests, scheduled posts, reply templates and notifications',
        'photos stored in RevYne',
        "RevYne's access to your Google profile",
      ]) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      expect(find.text("Reviews, posts and photos already on Google stay on Google; RevYne can't remove them."), findsOneWidget);
      expect(tester.getTopLeft(find.text('Deleting your account removes:')).dy, lessThan(tester.getTopLeft(find.text('Delete account')).dy));
    });

    testWidgets('confirm dialog repeats the line and starts on Cancel; cancelling deletes nothing', (tester) async {
      await pump(tester);
      await tester.ensureVisible(find.text('Delete account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
      expect(find.text('Delete your account?'), findsOneWidget);
      // The line is on the screen and again inside the dialog.
      expect(find.text("Reviews, posts and photos already on Google stay on Google; RevYne can't remove them."), findsNWidgets(2));
      expect(find.descendant(of: find.byType(AlertDialog), matching: find.text("Reviews, posts and photos already on Google stay on Google; RevYne can't remove them.")), findsOneWidget);
      // Cancel is the primary (filled) button and holds the focus.
      final cancel = find.widgetWithText(FilledButton, 'Cancel');
      expect(cancel, findsOneWidget);
      expect(tester.widget<FilledButton>(cancel).autofocus, isTrue);
      expect(find.widgetWithText(TextButton, 'Delete forever'), findsOneWidget);
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(find.descendant(of: cancel, matching: find.byWidget(focused.widget)), findsOneWidget);

      await tester.tap(cancel);
      await tester.pumpAndSettle();
      expect(find.text('Delete your account?'), findsNothing);
      expect(calls, isEmpty);
    });
  });
}
