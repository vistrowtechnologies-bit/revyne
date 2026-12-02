// "Complete your profile": six real checks on the linked Google profile, worked
// out from the Google Score items the app already loads (no extra Google calls).
import '../../app/router.dart';
import '../google_profile/profile_repository.dart';

class CompletionStep {
  const CompletionStep({required this.key, required this.label, required this.reason, required this.done, required this.route});
  final String key;
  final String label; // short, shown as "Next: <label>"
  final String reason; // one true line on why it matters, shown in the steps sheet
  final bool done;
  final String route; // where the missing item is fixed
}

class ProfileCompletion {
  const ProfileCompletion(this.steps);
  final List<CompletionStep> steps;

  int get total => steps.length;
  int get doneCount => steps.where((s) => s.done).length;
  bool get complete => doneCount == total;

  /// First step still missing, or null when everything is done.
  CompletionStep? get next {
    for (final s in steps) {
      if (!s.done) return s;
    }
    return null;
  }
}

/// Score item key, step label, reason, route, and the points that count as done.
/// Same six steps, order and wording as the web app (web-preview lib/profileSteps.ts),
/// except the post step: here it counts a post in the last 30 days, so it says so.
/// Photos: 6 of 10 points means at least 3 photos. Posts: 3 of 6 means a post in the last 30 days.
const _checks = <(String, String, String, String, int?)>[
  ('description', 'Add a description', 'Tells customers what you do.', Routes.google, null),
  ('hours', 'Add opening hours', 'Customers check if you are open.', Routes.google, null),
  ('photos', 'Add 3 photos', 'Customers like to see the place first.', Routes.photos, 6),
  ('phone', 'Add your phone number', 'Lets customers call you.', Routes.google, null),
  ('website', 'Add your website', 'Gives customers somewhere to learn more.', Routes.google, null),
  ('posts', 'Post an update this month', 'Shows customers your business is active.', Routes.posts, 3),
];

/// Null when any of the six score items is missing from the data, so the
/// card never shows a made-up count.
ProfileCompletion? profileCompletion(ProfileView? view) {
  if (view == null) return null;
  final steps = <CompletionStep>[];
  for (final (key, label, reason, route, need) in _checks) {
    final matches = view.items.where((i) => i.key == key);
    if (matches.isEmpty) return null;
    final item = matches.first;
    steps.add(CompletionStep(key: key, label: label, reason: reason, done: item.earned >= (need ?? item.max), route: route));
  }
  return ProfileCompletion(steps);
}
