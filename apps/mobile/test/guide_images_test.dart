import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_content/photo_rules.dart';

void main() {
  test('every guide category has a bundled example image on disk', () {
    for (final c in photoGuideCategories) {
      expect(c.image, isNotNull, reason: '${c.name} has no image');
      final f = File(c.image!);
      expect(f.existsSync(), isTrue, reason: '${c.image} is missing');
      expect(f.lengthSync(), greaterThan(10 * 1024), reason: '${c.image} looks empty');
    }
  });

  test('the images are declared in the pubspec', () {
    expect(File('pubspec.yaml').readAsStringSync(), contains('- assets/guide/'));
  });
}
