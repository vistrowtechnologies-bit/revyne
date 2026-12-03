import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_profile/profile_panel.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';

Widget host(Object error, {VoidCallback? onReconnect, bool reconnecting = false}) => ProviderScope(
      overrides: [
        gbpProfileProvider.overrideWith((ref) => Future<ProfileView>.error(error)),
        myBusinessProvider.overrideWith((ref) async => null),
      ],
      child: MaterialApp(home: Scaffold(body: ListView(children: [GoogleProfilePanel(onReconnect: onReconnect, reconnecting: reconnecting)]))),
    );

void main() {
  testWidgets('expired Google access shows a Reconnect button that calls back', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(const ProfileException('Google access expired. Please connect your Google profile again.', blocked: true), onReconnect: () => taps++));
    await tester.pumpAndSettle();
    expect(find.text("Couldn't load your profile"), findsOneWidget);
    await tester.tap(find.byKey(const Key('reconnect-google')));
    expect(taps, 1);
  });

  testWidgets('an ordinary error has no Reconnect button', (tester) async {
    await tester.pumpWidget(host(const ProfileException('Something went wrong.'), onReconnect: () {}));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reconnect-google')), findsNothing);
  });

  testWidgets('while reconnecting the button does not fire', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(const ProfileException('expired', blocked: true), onReconnect: () => taps++, reconnecting: true));
    await tester.pump();
    await tester.tap(find.byKey(const Key('reconnect-google')), warnIfMissed: false);
    expect(taps, 0);
  });
}
