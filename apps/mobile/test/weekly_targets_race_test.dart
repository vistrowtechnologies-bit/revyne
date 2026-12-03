import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/home/weekly.dart';
import 'package:revyne_app/features/home/weekly_sheet.dart';
import 'package:revyne_app/features/home/weekly_targets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Gateway implements AccountSettingsGateway {
  _Gateway(this.account);
  final Map<String, int> account;
  final loadGate = Completer<void>();
  Map<String, int>? written;

  @override
  Future<Business?> mine() async {
    await loadGate.future;
    return Business(id: 'b1', ownerId: 'o', name: 'n', publicSlug: 's', weeklyTargets: account);
  }

  @override
  Future<void> setWeeklyTargets(String businessId, Map<String, int> targets) async => written = targets;

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

const mine4 = {'reply': 10, 'ask': 20, 'photo': 3, 'post': 2};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a user save made while the account load is in flight is not overwritten locally', () async {
    final gw = _Gateway(mine4);
    final c = ProviderContainer(overrides: [accountSettingsGatewayProvider.overrideWithValue(gw)]);
    addTearDown(c.dispose);
    c.read(weeklyTargetsProvider); // starts the load, which waits on the gateway
    final saving = c.read(weeklyTargetsProvider.notifier).save(const WeeklyTargets(reply: 7, ask: 1, photo: 1, post: 1));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    gw.loadGate.complete(); // stale account value arrives after the save
    await saving;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.read(weeklyTargetsProvider).reply, 7);
    expect((await const LocalWeeklyTargetsRepository().load()).reply, 7);
  });

  testWidgets('Targets sheet waits for the load; saving one change keeps the other stored numbers', (tester) async {
    final gw = _Gateway(mine4);
    await tester.pumpWidget(ProviderScope(
      overrides: [accountSettingsGatewayProvider.overrideWithValue(gw)],
      child: MaterialApp(
        home: Scaffold(body: Consumer(builder: (c, ref, _) {
          ref.watch(weeklyTargetsProvider);
          return TextButton(onPressed: () => showWeeklyTargetsSheet(c), child: const Text('open'));
        })),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 400));
    // Account value not here yet: no steppers, no Save to tap.
    expect(find.byKey(const Key('targets-loading')), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    gw.loadGate.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More photos'));
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(gw.written, {'reply': 10, 'ask': 20, 'photo': 4, 'post': 2});
    expect(find.text('Weekly targets'), findsNothing);
  });

  testWidgets('Save closes the sheet without waiting for the network', (tester) async {
    final gw = _Gateway(mine4)..loadGate.complete();
    await tester.pumpWidget(ProviderScope(
      overrides: [accountSettingsGatewayProvider.overrideWithValue(gw)],
      child: MaterialApp(home: Scaffold(body: Builder(builder: (c) => TextButton(onPressed: () => showWeeklyTargetsSheet(c), child: const Text('open'))))),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Weekly targets'), findsNothing);
  });
}
