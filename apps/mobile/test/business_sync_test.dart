import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/account/posting_time.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/home/weekly.dart';
import 'package:revyne_app/features/home/weekly_targets.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> row([Map<String, dynamic> extra = const {}]) =>
    {'id': 'b1', 'owner_id': 'u1', 'name': 'Shop', 'public_slug': 'shop', ...extra};

class FakeGateway implements AccountSettingsGateway {
  FakeGateway(this.business, {this.failWrites = false, this.failRead = false});

  Business? business;
  bool failWrites;
  bool failRead;
  final targetWrites = <Map<String, int>>[];
  final timeWrites = <String>[];

  @override
  Future<Business?> mine() async {
    if (failRead) throw Exception('offline');
    return business;
  }

  @override
  Future<void> setWeeklyTargets(String businessId, Map<String, int> targets) async {
    if (failWrites) throw Exception('column "weekly_targets" does not exist');
    targetWrites.add(targets);
  }

  @override
  Future<void> setPostingTime(String businessId, String postingTime) async {
    if (failWrites) throw Exception('column "posting_time" does not exist');
    timeWrites.add(postingTime);
  }
}

Future<void> settle() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Business parsing', () {
    test('columns absent: both null', () {
      final b = Business.fromJson(row());
      expect(b.weeklyTargets, isNull);
      expect(b.postingTime, isNull);
    });

    test('empty object and junk give null', () {
      for (final v in [<String, dynamic>{}, 'x', 5, [1], {'other': 3}, {'reply': 'a'}, null]) {
        expect(Business.fromJson(row({'weekly_targets': v})).weeklyTargets, isNull, reason: '$v');
      }
    });

    test('keeps ints, clamps to 1..50, ignores wrong types and unknown keys', () {
      final b = Business.fromJson(row({
        'weekly_targets': {'reply': 0, 'ask': 99, 'photo': '4', 'post': 7.0, 'extra': 3},
      }));
      expect(b.weeklyTargets, {'reply': 1, 'ask': 50, 'post': 7});
      expect(Business.fromJson(row({'weekly_targets': {'reply': 2.5}})).weeklyTargets, isNull);
    });

    test('posting_time accepts only the four values', () {
      for (final v in ['none', 'morning', 'afternoon', 'evening']) {
        expect(Business.fromJson(row({'posting_time': v})).postingTime, v);
      }
      for (final v in ['midnight', '', 3, null]) {
        expect(Business.fromJson(row({'posting_time': v})).postingTime, isNull, reason: '$v');
      }
    });
  });

  group('weekly targets sync', () {
    Business withTargets(Map<String, dynamic>? t) => Business.fromJson(row({'weekly_targets': ?t}));

    test('account value wins over local and refreshes the local copy; missing key = default', () async {
      SharedPreferences.setMockInitialValues({'weekly_targets': '{"reply":9,"ask":9,"photo":9,"post":9}'});
      final repo = AccountWeeklyTargetsRepository(() => FakeGateway(withTargets({'reply': 7, 'photo': 2})));
      expect(await repo.load(), const WeeklyTargets(reply: 7, ask: 5, photo: 2, post: 1));
      expect(await const LocalWeeklyTargetsRepository().load(), const WeeklyTargets(reply: 7, ask: 5, photo: 2, post: 1));
    });

    test('falls back to local when the account has none (empty or columns absent)', () async {
      SharedPreferences.setMockInitialValues({'weekly_targets': '{"reply":4,"ask":6,"photo":2,"post":3}'});
      for (final b in [withTargets({}), withTargets(null), null]) {
        final repo = AccountWeeklyTargetsRepository(() => FakeGateway(b));
        expect(await repo.load(), const WeeklyTargets(reply: 4, ask: 6, photo: 2, post: 3));
      }
    });

    test('falls back to local, then defaults, when the account cannot be read', () async {
      final repo = AccountWeeklyTargetsRepository(() => FakeGateway(null, failRead: true));
      expect(await repo.load(), WeeklyTargets.defaults);
      await const LocalWeeklyTargetsRepository().save(const WeeklyTargets(reply: 8));
      expect(await repo.load(), const WeeklyTargets(reply: 8));
    });

    test('save writes the account and the local copy', () async {
      final gw = FakeGateway(withTargets(null));
      await AccountWeeklyTargetsRepository(() => gw).save(const WeeklyTargets(reply: 6, ask: 60, photo: 2, post: 3));
      expect(gw.targetWrites, [
        {'reply': 6, 'ask': 50, 'photo': 2, 'post': 3}
      ]);
      expect(await const LocalWeeklyTargetsRepository().load(), const WeeklyTargets(reply: 6, ask: 50, photo: 2, post: 3));
    });

    test('an account write failure keeps the local value and throws nothing', () async {
      final gw = FakeGateway(withTargets(null), failWrites: true);
      final repo = AccountWeeklyTargetsRepository(() => gw);
      await repo.save(const WeeklyTargets(reply: 6));
      expect(await const LocalWeeklyTargetsRepository().load(), const WeeklyTargets(reply: 6));
      gw.failWrites = false; // the next save retries
      await repo.save(const WeeklyTargets(reply: 6));
      expect(gw.targetWrites.length, 1);
    });

    test('the provider uses the account value and saves through the gateway', () async {
      final gw = FakeGateway(withTargets({'reply': 11, 'ask': 12, 'photo': 3, 'post': 4}));
      final c = ProviderContainer(overrides: [accountSettingsGatewayProvider.overrideWithValue(gw)]);
      addTearDown(c.dispose);
      c.read(weeklyTargetsProvider);
      await settle();
      expect(c.read(weeklyTargetsProvider).reply, 11);
      await c.read(weeklyTargetsProvider.notifier).save(const WeeklyTargets(reply: 2));
      expect(c.read(weeklyTargetsProvider).reply, 2);
      expect(gw.targetWrites.single['reply'], 2);
    });
  });

  group('posting time sync', () {
    Business withTime(String? t) => Business.fromJson(row({'posting_time': ?t}));

    ProviderContainer make(FakeGateway gw) {
      final c = ProviderContainer(overrides: [accountSettingsGatewayProvider.overrideWithValue(gw)]);
      addTearDown(c.dispose);
      return c;
    }

    test('account slots map to the enum and refresh the local copy', () async {
      for (final slot in PostingSlot.values) {
        SharedPreferences.setMockInitialValues({'posting_time_slot': 'evening'});
        final c = make(FakeGateway(withTime(slot.id)));
        c.read(postingTimeSlotProvider);
        await settle();
        expect(c.read(postingTimeSlotProvider), slot);
        expect((await SharedPreferences.getInstance()).getString('posting_time_slot'), slot.id);
      }
    });

    test("account 'none' means no preference and clears the local copy", () async {
      SharedPreferences.setMockInitialValues({'posting_time_slot': 'morning'});
      final c = make(FakeGateway(withTime('none')));
      c.read(postingTimeSlotProvider);
      await settle();
      expect(c.read(postingTimeSlotProvider), isNull);
      expect((await SharedPreferences.getInstance()).getString('posting_time_slot'), isNull);
    });

    test('local fallback when the account has none, an unknown value, or no column', () async {
      for (final b in [withTime(null), withTime('midnight'), null]) {
        SharedPreferences.setMockInitialValues({'posting_time_slot': 'afternoon'});
        final c = make(FakeGateway(b));
        c.read(postingTimeSlotProvider);
        await settle();
        expect(c.read(postingTimeSlotProvider), PostingSlot.afternoon);
      }
    });

    test('changing writes the account (none for null); a failed write keeps the local value', () async {
      final gw = FakeGateway(withTime(null));
      final c = make(gw);
      await c.read(postingTimeSlotProvider.notifier).set(PostingSlot.morning);
      await c.read(postingTimeSlotProvider.notifier).set(null);
      expect(gw.timeWrites, ['morning', 'none']);

      gw.failWrites = true;
      await c.read(postingTimeSlotProvider.notifier).set(PostingSlot.evening);
      expect(c.read(postingTimeSlotProvider), PostingSlot.evening);
      expect((await SharedPreferences.getInstance()).getString('posting_time_slot'), 'evening');
    });
  });
}
