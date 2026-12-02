import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../business/business.dart';
import '../business/business_repository.dart';

/// Whose festivals the owner celebrates. Only used to choose the weekly
/// greeting draft; the owner edits and confirms every post.
enum FestivalReligion {
  hindu('hindu', 'Hindu'),
  muslim('muslim', 'Muslim'),
  christian('christian', 'Christian'),
  sikh('sikh', 'Sikh'),
  jain('jain', 'Jain'),
  buddhist('buddhist', 'Buddhist');

  const FestivalReligion(this.id, this.label);

  final String id;
  final String label;

  static FestivalReligion? fromId(Object? id) {
    for (final r in values) {
      if (r.id == id) return r;
    }
    return null;
  }
}

const festivalReligionsPrefsKey = 'festival_religions';

/// The owner's picks; empty (the default) means none, so only national days.
/// Synced with the account when possible, with a device copy as the fallback.
/// Reads and writes never throw.
class FestivalReligionsNotifier extends Notifier<Set<FestivalReligion>> {
  bool _alive = true;
  bool _touched = false;

  @override
  Set<FestivalReligion> build() {
    ref.onDispose(() => _alive = false);
    _load();
    return const {};
  }

  Future<void> _load() async {
    try {
      final mine = await ref.read(accountSettingsGatewayProvider).mine();
      final account = mine?.festivalReligions;
      if (account != null) {
        final picks = _fromIds(account);
        if (_alive && !_touched) state = picks;
        await _saveLocal(picks);
        return;
      }
    } catch (_) {
      // Offline or column missing: use the device copy.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(festivalReligionsPrefsKey);
      if (raw == null) return;
      final decoded = jsonDecode(raw);
      final picks = _fromIds(Business.parseFestivalReligions(decoded) ?? const []);
      if (_alive && !_touched) state = picks;
    } catch (_) {
      // No storage or odd data: stay empty.
    }
  }

  Set<FestivalReligion> _fromIds(List<String> ids) => {for (final id in ids) ?FestivalReligion.fromId(id)};

  /// Flips one religion, remembers it on this phone, then tries the account.
  Future<void> toggle(FestivalReligion religion) async {
    _touched = true;
    final next = {...state};
    if (!next.remove(religion)) next.add(religion);
    state = next;
    await _saveLocal(next);
    try {
      final gateway = ref.read(accountSettingsGatewayProvider);
      final mine = await gateway.mine();
      if (mine != null) await gateway.setFestivalReligions(mine.id, _ids(next));
    } catch (_) {
      // Kept on this phone; the account gets it on the next change.
    }
  }

  List<String> _ids(Set<FestivalReligion> s) => [for (final r in FestivalReligion.values) if (s.contains(r)) r.id];

  Future<void> _saveLocal(Set<FestivalReligion> s) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(festivalReligionsPrefsKey, jsonEncode(_ids(s)));
    } catch (_) {
      // Not saved on this device; still applies until the app closes.
    }
  }
}

final festivalReligionsProvider = NotifierProvider<FestivalReligionsNotifier, Set<FestivalReligion>>(FestivalReligionsNotifier.new, retry: (_, _) => null);
