import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../business/business.dart';
import '../business/business_repository.dart';

/// Preferred time of day for scheduled posts. Synced with the account when possible, with a device copy as the fallback.
enum PostingSlot {
  morning('morning', 'Morning', '9 to 11', 9, 11),
  afternoon('afternoon', 'Afternoon', '12 to 3', 12, 15),
  evening('evening', 'Evening', '5 to 8', 17, 20);

  const PostingSlot(this.id, this.label, this.range, this.startHour, this.endHour);

  final String id;
  final String label;

  /// Window as shown to the owner, e.g. "9 to 11".
  final String range;

  /// 24-hour clock; the window runs from [startHour] to [endHour].
  final int startHour;
  final int endHour;

  String get display => '$label ($range)';

  static PostingSlot? fromId(String? id) {
    for (final s in values) {
      if (s.id == id) return s;
    }
    return null;
  }
}

const postingTimePrefsKey = 'posting_time_slot';

/// Suggested time to schedule a post for [slot]: the slot's start hour today
/// if that is still at least 10 minutes away; inside the slot's window, 10
/// minutes from now; otherwise tomorrow at the start hour. Never earlier than
/// [now] plus 10 minutes.
DateTime defaultScheduleTime(PostingSlot slot, DateTime now) {
  final earliest = now.add(const Duration(minutes: 10));
  final start = DateTime(now.year, now.month, now.day, slot.startHour);
  final end = DateTime(now.year, now.month, now.day, slot.endHour);
  if (!earliest.isAfter(start)) return start;
  if (earliest.isBefore(end)) return earliest;
  return DateTime(now.year, now.month, now.day + 1, slot.startHour);
}

/// The owner's posting-time slot, or null when none is chosen (or storage is
/// unavailable). Reads and writes never throw.
class PostingTimeNotifier extends Notifier<PostingSlot?> {
  bool _alive = true;
  bool _touched = false;

  @override
  PostingSlot? build() {
    ref.onDispose(() => _alive = false);
    _load();
    return null;
  }

  Future<void> _load() async {
    try {
      final mine = await ref.read(accountSettingsGatewayProvider).mine();
      final account = mine?.postingTime;
      if (account != null && Business.postingTimeValues.contains(account)) {
        final slot = PostingSlot.fromId(account); // 'none' gives null
        // The owner already chose something while this was loading: keep that.
        if (_alive && !_touched) {
          state = slot;
          await _saveLocal(slot);
        }
        return;
      }
    } catch (_) {
      // Offline or column missing: use the device copy.
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      final slot = PostingSlot.fromId(prefs.getString(postingTimePrefsKey));
      if (_alive && !_touched && slot != null) state = slot;
    } catch (_) {
      // No storage: stay unset.
    }
  }

  /// Sets the slot now and tries to remember it; a storage failure keeps the
  /// choice for this session only.
  Future<void> set(PostingSlot? slot) async {
    _touched = true;
    state = slot;
    await _saveLocal(slot);
    try {
      final gateway = ref.read(accountSettingsGatewayProvider);
      final mine = await gateway.mine();
      if (mine != null) await gateway.setPostingTime(mine.id, slot?.id ?? 'none');
    } catch (_) {
      // Kept on this phone; the account gets it on the next change.
    }
  }

  Future<void> _saveLocal(PostingSlot? slot) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (slot == null) {
        await prefs.remove(postingTimePrefsKey);
      } else {
        await prefs.setString(postingTimePrefsKey, slot.id);
      }
    } catch (_) {
      // Not saved on this device; still applies until the app closes.
    }
  }
}

final postingTimeSlotProvider = NotifierProvider<PostingTimeNotifier, PostingSlot?>(PostingTimeNotifier.new);
