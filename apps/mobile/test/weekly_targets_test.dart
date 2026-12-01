import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/home/weekly.dart';
import 'package:revyne_app/features/home/weekly_targets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('stored under weekly_targets as JSON and read back', () async {
    SharedPreferences.setMockInitialValues({});
    const repo = LocalWeeklyTargetsRepository();
    expect(await repo.load(), WeeklyTargets.defaults);
    await repo.save(const WeeklyTargets(reply: 4, ask: 9, photo: 2, post: 3));
    expect(await repo.load(), const WeeklyTargets(reply: 4, ask: 9, photo: 2, post: 3));
    final raw = (await SharedPreferences.getInstance()).getString('weekly_targets');
    expect(raw, contains('"ask":9'));
  });

  test('odd stored values fall back or clamp; broken JSON gives the defaults', () async {
    SharedPreferences.setMockInitialValues({'weekly_targets': '{"reply":0,"ask":200,"photo":"x"}'});
    final t = await const LocalWeeklyTargetsRepository().load();
    expect([t.reply, t.ask, t.photo, t.post], [1, 50, 1, 1]);
    SharedPreferences.setMockInitialValues({'weekly_targets': 'not json'});
    expect(await const LocalWeeklyTargetsRepository().load(), WeeklyTargets.defaults);
  });

  test('save clamps what it stores', () async {
    SharedPreferences.setMockInitialValues({});
    await const LocalWeeklyTargetsRepository().save(const WeeklyTargets(reply: 99, ask: 0));
    expect(await const LocalWeeklyTargetsRepository().load(), const WeeklyTargets(reply: 50, ask: 1));
  });

  test('provider starts at the defaults, then shows the stored numbers; save updates it and the store', () async {
    SharedPreferences.setMockInitialValues({'weekly_targets': '{"reply":7,"ask":8,"photo":2,"post":2}'});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(weeklyTargetsProvider), WeeklyTargets.defaults);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.read(weeklyTargetsProvider).reply, 7);
    await c.read(weeklyTargetsProvider.notifier).save(const WeeklyTargets(reply: 6, ask: 60, photo: 1, post: 1));
    expect(c.read(weeklyTargetsProvider), const WeeklyTargets(reply: 6, ask: 50, photo: 1, post: 1));
    expect(await const LocalWeeklyTargetsRepository().load(), const WeeklyTargets(reply: 6, ask: 50, photo: 1, post: 1));
  });

  test('the repository can be swapped for another one', () async {
    final fake = _Fake();
    final c = ProviderContainer(overrides: [weeklyTargetsRepositoryProvider.overrideWithValue(fake)]);
    addTearDown(c.dispose);
    c.read(weeklyTargetsProvider);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.read(weeklyTargetsProvider).photo, 4);
    await c.read(weeklyTargetsProvider.notifier).save(const WeeklyTargets(post: 5));
    expect(fake.saved?.post, 5);
  });
}

class _Fake implements WeeklyTargetsRepository {
  WeeklyTargets? saved;

  @override
  Future<WeeklyTargets> load() async => const WeeklyTargets(photo: 4);

  @override
  Future<void> save(WeeklyTargets targets) async => saved = targets;
}
