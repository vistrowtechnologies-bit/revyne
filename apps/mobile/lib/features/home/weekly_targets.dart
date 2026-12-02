// The owner's weekly targets. Synced with the account (businesses.weekly_targets)
// with a device copy (shared_preferences, key 'weekly_targets', JSON) as the
// fallback. Everything goes through [WeeklyTargetsRepository].
import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../business/business_repository.dart';
import 'weekly.dart';

const weeklyTargetsPrefsKey = 'weekly_targets';

abstract class WeeklyTargetsRepository {
  /// Never throws: anything missing or odd gives the defaults.
  Future<WeeklyTargets> load();

  /// Never throws: without storage the targets last for this session.
  Future<void> save(WeeklyTargets targets);
}

class LocalWeeklyTargetsRepository implements WeeklyTargetsRepository {
  const LocalWeeklyTargetsRepository();

  @override
  Future<WeeklyTargets> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(weeklyTargetsPrefsKey);
      if (raw == null) return WeeklyTargets.defaults;
      return WeeklyTargets.fromJson(jsonDecode(raw));
    } catch (_) {
      return WeeklyTargets.defaults;
    }
  }

  @override
  Future<void> save(WeeklyTargets targets) async {
    try {
      await (await SharedPreferences.getInstance()).setString(weeklyTargetsPrefsKey, jsonEncode(targets.normalized().toJson()));
    } catch (_) {
      // Fine: the new numbers still apply until the app closes.
    }
  }
}

/// Account first, device copy as the fallback. Load: the account value when
/// the business row has one (and the local copy is refreshed), else the local
/// copy, else defaults. Save: the local copy always, plus the account column;
/// if the account write fails (offline, migration not applied) nothing is
/// shown and the next save retries. A missing key means that row's default.
class AccountWeeklyTargetsRepository implements WeeklyTargetsRepository {
  AccountWeeklyTargetsRepository(this._gateway, {WeeklyTargetsRepository local = const LocalWeeklyTargetsRepository()}) : _local = local; // ignore: prefer_initializing_formals

  final AccountSettingsGateway Function() _gateway;
  final WeeklyTargetsRepository _local;

  /// Counts saves, so a load that was in flight while the owner saved does not
  /// overwrite the newer device copy with the older account value.
  int _saves = 0;

  @override
  Future<WeeklyTargets> load() async {
    final savesAtStart = _saves;
    try {
      final mine = await _gateway().mine();
      final account = mine?.weeklyTargets;
      if (account != null) {
        final t = WeeklyTargets.fromJson(account);
        if (_saves == savesAtStart) await _local.save(t);
        return t;
      }
    } catch (_) {
      // Offline or columns missing: use the device copy.
    }
    return _local.load();
  }

  @override
  Future<void> save(WeeklyTargets targets) async {
    _saves++;
    final clean = targets.normalized();
    await _local.save(clean);
    try {
      final gateway = _gateway();
      final mine = await gateway.mine();
      if (mine == null) return;
      await gateway.setWeeklyTargets(mine.id, clean.toJson());
    } catch (_) {
      // Kept on this phone; the next save tries the account again.
    }
  }
}

final weeklyTargetsRepositoryProvider =
    Provider<WeeklyTargetsRepository>((ref) => AccountWeeklyTargetsRepository(() => ref.read(accountSettingsGatewayProvider)));

/// The current targets. Starts at the defaults and switches to the stored
/// numbers as soon as they are read (unless the owner already saved new ones).
class WeeklyTargetsNotifier extends Notifier<WeeklyTargets> {
  bool _touched = false;
  final Completer<void> _ready = Completer<void>();

  /// Completes once the stored numbers have been read (or the load failed), so
  /// a screen that edits the numbers can wait instead of editing the defaults.
  Future<void> get ready => _ready.future;

  @override
  WeeklyTargets build() {
    final repo = ref.read(weeklyTargetsRepositoryProvider);
    repo.load().then((t) {
      if (!_touched && ref.mounted) state = t;
    }).catchError((Object _) {}).whenComplete(() {
      if (!_ready.isCompleted) _ready.complete();
    });
    return WeeklyTargets.defaults;
  }

  Future<void> save(WeeklyTargets targets) async {
    _touched = true;
    if (!_ready.isCompleted) _ready.complete();
    final clean = targets.normalized();
    state = clean;
    await ref.read(weeklyTargetsRepositoryProvider).save(clean);
  }
}

final weeklyTargetsProvider = NotifierProvider<WeeklyTargetsNotifier, WeeklyTargets>(WeeklyTargetsNotifier.new);

/// Resolves when the stored targets are loaded; the Targets sheet waits for it.
final weeklyTargetsReadyProvider = FutureProvider<void>((ref) {
  return ref.read(weeklyTargetsProvider.notifier).ready;
});
