import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/account/posting_time.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  raceTests();
  group('defaultScheduleTime', () {
    test('before the slot: the slot start today', () {
      expect(defaultScheduleTime(PostingSlot.morning, DateTime(2026, 11, 28, 7, 30)), DateTime(2026, 11, 28, 9));
      expect(defaultScheduleTime(PostingSlot.afternoon, DateTime(2026, 11, 28, 9, 5)), DateTime(2026, 11, 28, 12));
      expect(defaultScheduleTime(PostingSlot.evening, DateTime(2026, 11, 28, 8)), DateTime(2026, 11, 28, 17));
    });

    test('slot start less than 10 minutes away: now + 10 minutes', () {
      expect(defaultScheduleTime(PostingSlot.morning, DateTime(2026, 11, 28, 8, 55)), DateTime(2026, 11, 28, 9, 5));
    });

    test('exactly 10 minutes before the start: the start', () {
      expect(defaultScheduleTime(PostingSlot.morning, DateTime(2026, 11, 28, 8, 50)), DateTime(2026, 11, 28, 9));
    });

    test('inside the window: now + 10 minutes', () {
      expect(defaultScheduleTime(PostingSlot.morning, DateTime(2026, 11, 28, 9, 30)), DateTime(2026, 11, 28, 9, 40));
    });

    test('window over: tomorrow at the start hour', () {
      expect(defaultScheduleTime(PostingSlot.morning, DateTime(2026, 11, 28, 14)), DateTime(2026, 11, 29, 9));
      expect(defaultScheduleTime(PostingSlot.afternoon, DateTime(2026, 11, 28, 15)), DateTime(2026, 11, 29, 12));
      // Less than 10 minutes before the window closes also rolls over.
      expect(defaultScheduleTime(PostingSlot.evening, DateTime(2026, 11, 28, 19, 55)), DateTime(2026, 11, 29, 17));
    });

    test('near midnight and month end', () {
      expect(defaultScheduleTime(PostingSlot.morning, DateTime(2026, 11, 30, 23, 55)), DateTime(2026, 12, 1, 9));
      expect(defaultScheduleTime(PostingSlot.evening, DateTime(2026, 12, 31, 23, 59)), DateTime(2027, 1, 1, 17));
    });

    test('never earlier than now + 10 minutes', () {
      for (final slot in PostingSlot.values) {
        for (var h = 0; h < 24; h++) {
          for (final m in [0, 25, 50, 59]) {
            final now = DateTime(2026, 11, 28, h, m);
            expect(defaultScheduleTime(slot, now).isBefore(now.add(const Duration(minutes: 10))), isFalse, reason: '$slot $h:$m');
          }
        }
      }
    });
  });

  group('postingTimeSlotProvider', () {
    test('starts unset, saves under posting_time_slot and loads it back', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(postingTimeSlotProvider), isNull);
      await c.read(postingTimeSlotProvider.notifier).set(PostingSlot.afternoon);
      expect(c.read(postingTimeSlotProvider), PostingSlot.afternoon);
      expect((await SharedPreferences.getInstance()).getString('posting_time_slot'), 'afternoon');

      final c2 = ProviderContainer();
      addTearDown(c2.dispose);
      c2.read(postingTimeSlotProvider);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(c2.read(postingTimeSlotProvider), PostingSlot.afternoon);
    });

    test('an unknown stored value reads as unset', () async {
      SharedPreferences.setMockInitialValues({'posting_time_slot': 'midnight'});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(postingTimeSlotProvider);
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(c.read(postingTimeSlotProvider), isNull);
    });

    test('clearing removes the stored value', () async {
      SharedPreferences.setMockInitialValues({'posting_time_slot': 'evening'});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(postingTimeSlotProvider.notifier).set(null);
      expect((await SharedPreferences.getInstance()).getString('posting_time_slot'), isNull);
    });
  });
}

class _SlowGateway implements AccountSettingsGateway {
  final gate = Completer<void>();

  @override
  Future<Business?> mine() async {
    await gate.future;
    return const Business(id: 'b', ownerId: 'o', name: 'n', publicSlug: 's', postingTime: 'morning');
  }

  @override
  Future<void> setPostingTime(String businessId, String postingTime) async {}

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void raceTests() {
  test('a choice made while the account load is in flight survives, in state and on the device', () async {
    SharedPreferences.setMockInitialValues({});
    final gw = _SlowGateway();
    final c = ProviderContainer(overrides: [accountSettingsGatewayProvider.overrideWithValue(gw)]);
    addTearDown(c.dispose);
    c.read(postingTimeSlotProvider);
    final setting = c.read(postingTimeSlotProvider.notifier).set(PostingSlot.evening);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    gw.gate.complete(); // stale 'morning' arrives late
    await setting;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.read(postingTimeSlotProvider), PostingSlot.evening);
    expect((await SharedPreferences.getInstance()).getString(postingTimePrefsKey), 'evening');
  });
}
