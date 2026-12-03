import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/core/theme/tokens.dart';
import 'package:revyne_app/features/google_profile/hours.dart';
import 'package:revyne_app/features/google_profile/profile_editors.dart';
import 'package:revyne_app/features/google_profile/profile_panel.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';

/// Any call to Google through this repository fails the test: nothing here may touch the network.
class _NoNetworkRepo implements ProfileRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError('network call in a test: ${invocation.memberName}');
}

final friday = DateTime(2026, 11, 27, 11, 0); // Friday 11:00

GbpProfile profile({
  String title = 'Swamy Kripa',
  String description = 'Quality metal fabrication.',
  List<DayHours>? hours,
  List<SpecialDay> special = const [],
  String? mapsUri = 'https://maps.google.com/?cid=1',
  String? category = 'Metal fabricator',
}) => GbpProfile(
  title: title,
  description: description,
  phone: '+91 88559 67773',
  website: '',
  hours: hours ?? [for (final d in ['MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY']) DayHours(d, '10:00', '19:00')],
  specialHours: special,
  primaryCategory: category,
  mapsUri: mapsUri,
);

Future<void> pump(WidgetTester tester, Widget child, {double width = 360}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [profileRepositoryProvider.overrideWithValue(_NoNetworkRepo())],
      child: MaterialApp(
        home: Scaffold(body: ListView(padding: const EdgeInsets.all(16), children: [child])),
      ),
    ),
  );
}

Widget header(GbpProfile p, {String? city = 'Hyderabad'}) => ProfileHeader(profile: p, fallbackName: 'Fallback', city: city);

Color? pillColor(WidgetTester tester) => ((tester.widget<Container>(find.byKey(const Key('open-pill'))).decoration) as BoxDecoration).color;

bool tappableAncestor(WidgetTester tester, Finder of) {
  for (final w in tester.widgetList(find.ancestor(of: of, matching: find.byWidgetPredicate((_) => true)))) {
    if (w is InkWell && w.onTap != null) return true;
    if (w is ListTile && w.onTap != null) return true;
    if (w is ButtonStyleButton) return true;
  }
  return false;
}

void main() {
  group('header', () {
    testWidgets('shows name, On Google pill, link, category and city, and the AI note', (tester) async {
      await pump(tester, header(profile()));
      expect(find.text('Swamy Kripa'), findsOneWidget);
      expect(find.text('On Google'), findsOneWidget);
      expect(find.text('Open in Google'), findsOneWidget);
      expect(find.text('Metal fabricator · Hyderabad'), findsOneWidget);
      expect(find.text('Quality metal fabrication.'), findsOneWidget);
      expect(find.text('Rewrite with AI'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('AI writes a draft; you review it, and nothing changes on Google until you confirm.'), findsOneWidget);
      expect(find.byKey(const Key('profile-logo')), findsOneWidget);
    });

    testWidgets('no Open in Google link without a maps URI; falls back to the RevYne name', (tester) async {
      await pump(tester, header(profile(mapsUri: null, title: '')));
      expect(find.text('Open in Google'), findsNothing);
      expect(find.text('Fallback'), findsOneWidget);
    });

    testWidgets('On Google is deliberately not a verified tick', (tester) async {
      await pump(tester, header(profile()));
      for (final icon in [Icons.verified, Icons.verified_outlined, Icons.verified_rounded, Icons.check_circle, Icons.check_circle_outline, Icons.done]) {
        expect(find.byIcon(icon), findsNothing, reason: '$icon');
      }
      expect(find.textContaining('erified'), findsNothing);
    });

    for (final width in [360.0, 390.0]) {
      testWidgets('a long name wraps and is never covered by the pill at ${width.toInt()} dp', (tester) async {
        final name = 'Sri Venkateswara Swamy Kripa Metal Fabrication and Engineering Works Private Limited';
        await pump(tester, header(profile(title: name)), width: width);
        expect(tester.takeException(), isNull);
        final nameBox = tester.getRect(find.byKey(const Key('profile-name')));
        final pillBox = tester.getRect(find.text('On Google'));
        expect(nameBox.height, greaterThan(40), reason: 'name wraps onto several lines');
        expect(nameBox.overlaps(pillBox), isFalse);
        expect(nameBox.right, lessThanOrEqualTo(width));
      });
    }

    testWidgets('Show more only past 240 characters, and it expands and collapses', (tester) async {
      await pump(tester, header(profile(description: 'a' * 240)));
      expect(find.text('Show more'), findsNothing);

      final long = List.filled(60, 'word').join(' '); // 299 characters
      expect(long.length, greaterThan(240));
      await pump(tester, header(profile(description: long)));
      expect(tester.widget<Text>(find.byKey(const Key('profile-description'))).maxLines, 4);
      await tester.tap(find.text('Show more'));
      await tester.pump();
      expect(find.text('Show less'), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('profile-description'))).maxLines, isNull);
      await tester.tap(find.text('Show less'));
      await tester.pump();
      expect(find.text('Show more'), findsOneWidget);
    });

    testWidgets('241 characters is long enough for Show more', (tester) async {
      await pump(tester, header(profile(description: 'a' * 241)));
      expect(find.text('Show more'), findsOneWidget);
    });

    testWidgets('no description: prompts to write one', (tester) async {
      await pump(tester, header(profile(description: '')));
      expect(find.text('Write with AI'), findsOneWidget);
      expect(find.textContaining('No description yet'), findsOneWidget);
    });

    testWidgets('Rewrite with AI and Edit both open the existing description editor', (tester) async {
      await pump(tester, header(profile()));
      await tester.tap(find.text('Rewrite with AI'));
      await tester.pumpAndSettle();
      expect(find.byType(DescriptionEditor), findsOneWidget);
      Navigator.of(tester.element(find.byType(DescriptionEditor)), rootNavigator: true).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byType(DescriptionEditor), findsOneWidget);
    });
  });

  group('opening hours card', () {
    testWidgets('open: green pill, text, today highlighted, closed days muted', (tester) async {
      await pump(tester, OpeningHoursCard(profile: profile(), now: friday));
      expect(find.text('Open now · closes 7 pm'), findsOneWidget);
      expect(pillColor(tester), AppColors.successSoft);
      expect(find.text('Mon'), findsOneWidget);
      expect(find.text('10 am – 7 pm'), findsNWidgets(5));
      // Friday is today: highlighted and bold.
      final today = find.byKey(const Key('hours-today'));
      expect(today, findsOneWidget);
      expect(find.descendant(of: today, matching: find.text('Fri')), findsOneWidget);
      expect(((tester.widget<Container>(today)).decoration as BoxDecoration).color, AppColors.violet50);
      expect(tester.widget<Text>(find.descendant(of: today, matching: find.text('Fri'))).style!.fontWeight, FontWeight.w800);
      // Saturday and Sunday are closed and muted.
      final closed = tester.widgetList<Text>(find.text('Closed')).toList();
      expect(closed, hasLength(2));
      expect(closed.every((t) => t.style!.color == AppColors.muted), isTrue);
    });

    testWidgets('a different day highlights that day', (tester) async {
      await pump(tester, OpeningHoursCard(profile: profile(), now: DateTime(2026, 11, 29, 12))); // Sunday
      expect(find.descendant(of: find.byKey(const Key('hours-today')), matching: find.text('Sun')), findsOneWidget);
    });

    testWidgets('closed: grey pill, different from open and unknown', (tester) async {
      await pump(tester, OpeningHoursCard(profile: profile(), now: DateTime(2026, 11, 27, 21)));
      expect(find.text('Closed · opens tomorrow 10 am'.replaceAll('tomorrow ', 'Mon ')), findsOneWidget);
      final grey = pillColor(tester);
      expect(grey, openPillColors(OpenState.closed).background);
      expect(grey, isNot(AppColors.successSoft));
      expect(grey, isNot(openPillColors(OpenState.unknown).background));
      // Grey means no hue: red, green and blue channels are close together.
      final c = grey!;
      expect((c.r - c.g).abs() < 0.03 && (c.g - c.b).abs() < 0.03, isTrue);
    });

    testWidgets('unknown: neutral pill, "Hours not set", no week rows', (tester) async {
      await pump(tester, OpeningHoursCard(profile: profile(hours: const []), now: friday));
      expect(find.text('Hours not set'), findsOneWidget);
      expect(pillColor(tester), openPillColors(OpenState.unknown).background);
      expect(find.text('Mon'), findsNothing);
    });

    testWidgets('open 24 hours', (tester) async {
      await pump(tester, OpeningHoursCard(profile: profile(hours: [for (final d in weekDays) DayHours(d, '00:00', '24:00')]), now: friday));
      expect(find.text('Open 24 hours'), findsOneWidget);
      expect(find.text('24 hours'), findsNWidgets(7));
    });

    testWidgets('Holiday hours row: "None coming up", "1 date set", "3 dates set"', (tester) async {
      await pump(tester, OpeningHoursCard(profile: profile(), now: friday));
      expect(find.text('Holiday hours'), findsOneWidget);
      expect(find.text('None coming up'), findsOneWidget);

      SpecialDay d(int n) => SpecialDay(date: '2026-12-0$n', closed: true);
      await pump(tester, OpeningHoursCard(profile: profile(special: [d(1)]), now: friday));
      expect(find.text('1 date set'), findsOneWidget);
      await pump(tester, OpeningHoursCard(profile: profile(special: [d(1), d(2), d(3)]), now: friday));
      expect(find.text('3 dates set'), findsOneWidget);
    });

    testWidgets('a holiday today replaces the weekly hours in the status', (tester) async {
      final p = profile(special: const [SpecialDay(date: '2026-11-27', closed: true)]);
      await pump(tester, OpeningHoursCard(profile: p, now: friday));
      expect(find.text('Closed · opens Mon 10 am'), findsOneWidget);
    });

    testWidgets('Holiday hours row opens the existing holiday-hours editor', (tester) async {
      await pump(tester, OpeningHoursCard(profile: profile(), now: friday));
      await tester.tap(find.text('Holiday hours'));
      await tester.pumpAndSettle();
      expect(find.byType(HolidayHoursEditor), findsOneWidget);
    });
  });

  group('contact & address card', () {
    testWidgets('Phone and Website open their editors', (tester) async {
      await pump(tester, ProfileDetails(profile: profile(), address: '12 MG Road, Hyderabad', now: friday));
      await tester.tap(find.text('Phone'));
      await tester.pumpAndSettle();
      expect(find.byType(TextValueEditor), findsOneWidget);
      Navigator.of(tester.element(find.byType(TextValueEditor)), rootNavigator: true).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Website'));
      await tester.pumpAndSettle();
      expect(find.byType(TextValueEditor), findsOneWidget);
    });

    testWidgets('Edit next to Opening hours opens the hours editor', (tester) async {
      // Wider view: the existing hours editor overflows by a few px at 360 dp with the test font (Ahem).
      await pump(tester, ProfileDetails(profile: profile(), now: friday), width: 600);
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(find.byType(HoursEditor), findsOneWidget);
    });

    testWidgets('Address and Category are plain read-only rows, not buttons', (tester) async {
      await pump(tester, ProfileDetails(profile: profile(), address: '12 MG Road, Hyderabad', now: friday));
      expect(find.text('12 MG Road, Hyderabad'), findsOneWidget);
      expect(find.text('Metal fabricator'), findsOneWidget);
      for (final label in ['Address', 'Category']) {
        expect(tappableAncestor(tester, find.text(label)), isFalse, reason: label);
        expect(find.ancestor(of: find.text(label), matching: find.byType(ListTile)), findsNothing, reason: label);
      }
      // Editable rows, for contrast, are tappable.
      expect(tappableAncestor(tester, find.text('Phone')), isTrue);
      // Tapping a read-only row opens nothing.
      await tester.tap(find.text('Address'));
      await tester.pumpAndSettle();
      expect(find.byType(BottomSheet), findsNothing);
    });

    testWidgets('the address note appears exactly once under the address', (tester) async {
      await pump(tester, ProfileDetails(profile: profile(), address: '12 MG Road, Hyderabad', now: friday));
      expect(find.text('Change your address on Google Maps; Google verifies address changes.'), findsOneWidget);
    });

    testWidgets('no address on file', (tester) async {
      await pump(tester, ProfileDetails(profile: profile(), now: friday));
      expect(find.text('Not on file in RevYne'), findsOneWidget);
    });

    testWidgets('no category row when Google has none', (tester) async {
      await pump(tester, ProfileDetails(profile: profile(category: null), now: friday));
      expect(find.text('Category'), findsNothing);
    });
  });
}
