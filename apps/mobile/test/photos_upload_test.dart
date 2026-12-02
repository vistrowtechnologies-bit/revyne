import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/business/business.dart';
import 'package:revyne_app/features/business/business_repository.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';
import 'package:revyne_app/features/photos/add_photo_sheet.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _client = SupabaseClient('http://localhost:54321', 'test-anon-key', authOptions: const AuthClientOptions(autoRefreshToken: false));

class _ThrowingRepo extends ContentRepository {
  _ThrowingRepo(this.error) : super(_client);
  final Object error;
  @override
  Future<String> upload(String businessId, Uint8List bytes, {required bool png}) async => throw error;
}

Future<void> _run(WidgetTester t, {required Object error, required Future<Business?> Function() business}) async {
  await t.pumpWidget(ProviderScope(
    overrides: [
      contentRepositoryProvider.overrideWithValue(_ThrowingRepo(error)),
      myBusinessProvider.overrideWith((ref) => business()),
    ],
    child: MaterialApp(
      home: Consumer(
        builder: (context, ref, _) => Scaffold(
          body: TextButton(
            onPressed: () => uploadPhotoToGoogle(ref, ScaffoldMessenger.of(context), Uint8List(3), true, PhotoCategory.values.first),
            child: const Text('go'),
          ),
        ),
      ),
    ),
  ));
  await t.tap(find.text('go'));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('a storage-style error clears the Uploading snackbar and says so', (t) async {
    await _run(t, error: StateError('boom'), business: () async => throw StateError('no business'));
    expect(find.text('Uploading photo…'), findsNothing);
    expect(find.text('Could not add the photo. Please try again.'), findsOneWidget);
  });

  testWidgets('a missing business does not leave the snackbar up', (t) async {
    await _run(t, error: StateError('boom'), business: () async => null);
    expect(find.text('Uploading photo…'), findsNothing);
    expect(find.text('Could not add the photo. Please try again.'), findsOneWidget);
  });
}
