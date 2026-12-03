import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/account/preferences_screen.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_profile/profile_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'preferences_screen_test.dart' show biz, tapTip;

/// A repository with real state, like the database: each save changes the row the provider returns next.
class StatefulRepo extends FakeStateRepo {}

class FakeStateRepo extends Fake implements BusinessRepository {
  Business current = biz();
  final saves = <Map<String, Object?>>[];

  @override
  Future<Business> updatePreferences(String id, {required List<String> products, required List<String> reviewLanguages, required String replyTone}) async {
    saves.add({'products': products, 'languages': reviewLanguages, 'tone': replyTone});
    current = biz(products: products, languages: reviewLanguages, tone: replyTone);
    return current;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('saving Tone right after Products keeps the new products (no stale overwrite)', (tester) async {
    final repo = StatefulRepo();
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        businessRepositoryProvider.overrideWithValue(repo),
        myBusinessProvider.overrideWith((ref) async => repo.current),
        gbpProfileProvider.overrideWith((ref) => Future<ProfileView>.error(const ProfileException('none'))),
      ],
      child: const MaterialApp(home: PreferencesScreen()),
    ));
    await tester.pumpAndSettle();

    await tapTip(tester, 'Edit Products or services');
    await tester.enterText(find.byType(TextField), 'Haircut, Facial');
    await tapTip(tester, 'Save');
    await tester.pumpAndSettle();

    await tapTip(tester, 'Edit Reply tone');
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Formal').last);
    await tester.pumpAndSettle();
    await tapTip(tester, 'Save');
    await tester.pumpAndSettle();

    expect(repo.saves.length, 2);
    expect(repo.saves.last['products'], ['Haircut', 'Facial'], reason: 'the second save must not write the old products back');
    expect(repo.saves.last['tone'], 'formal');
  });
}
