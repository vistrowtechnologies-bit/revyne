import 'package:flutter_test/flutter_test.dart';
import 'package:revyne_app/features/google_content/content_repository.dart';

Map<String, dynamic> row({Object? media}) => {
      'id': 's1',
      'post': {'type': 'STANDARD', 'summary': 'Hello', 'title': ''},
      'publish_at': '2026-12-03T11:00:00Z',
      'status': 'pending',
      'error': null,
      'media_path': media,
    };

void main() {
  test('a scheduled post keeps its media path', () {
    expect(ScheduledPost.fromJson(row(media: 'b1/poster.png')).mediaPath, 'b1/poster.png');
  });
  test('no media or an empty path means no image', () {
    expect(ScheduledPost.fromJson(row()).mediaPath, isNull);
    expect(ScheduledPost.fromJson(row(media: '')).mediaPath, isNull);
  });
}
