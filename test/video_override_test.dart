import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rannar_jogot/admin/youtube_link.dart';
import 'package:rannar_jogot/models/category_model.dart';
import 'package:rannar_jogot/models/video_model.dart';
import 'package:rannar_jogot/models/video_override.dart';
import 'package:rannar_jogot/services/category_service.dart';

VideoModel _video(String id, {String category = 'fish', String date = ''}) {
  return VideoModel(
    id: id,
    title: 'Video $id',
    description: '',
    thumbnailUrl: '',
    channelTitle: 'Channel',
    channelId: 'c1',
    publishedAt: date,
    category: category,
  );
}

VideoOverride _override(
  String id, {
  String categoryId = 'fish',
  String source = VideoOverride.sourceOverride,
  bool pinned = false,
  bool hidden = false,
  int order = 0,
  String date = '',
}) {
  return VideoOverride(
    id: id,
    categoryId: categoryId,
    source: source,
    pinned: pinned,
    hidden: hidden,
    order: order,
    title: 'Video $id',
    publishedAt: date,
  );
}

void main() {
  group('VideoOverrideSet', () {
    test('empty set returns the same list', () {
      final feed = [_video('aaaaaaaaaaa')];
      expect(identical(VideoOverrideSet.empty().apply(feed), feed), isTrue);
      expect(
        identical(
          VideoOverrideSet.empty().buildCategoryFeed('fish', feed),
          feed,
        ),
        isTrue,
      );
    });

    test('apply drops hidden videos and applies moves', () {
      final set = VideoOverrideSet([
        _override('hidden00001', hidden: true),
        _override('moved000001', categoryId: 'rice'),
      ]);
      final result = set.apply([
        _video('hidden00001'),
        _video('moved000001'),
        _video('plain000001'),
      ]);
      expect(result.map((v) => v.id), ['moved000001', 'plain000001']);
      expect(result.first.category, 'rice');
    });

    test('category feed puts pinned first, then admin videos, then feed', () {
      final set = VideoOverrideSet([
        _override('pinnedB0001', pinned: true, order: 20),
        _override('pinnedA0001', pinned: true, order: 10),
        _override(
          'manualOld01',
          source: VideoOverride.sourceManual,
          date: '2024-01-01T00:00:00Z',
        ),
        _override(
          'manualNew01',
          source: VideoOverride.sourceManual,
          date: '2025-01-01T00:00:00Z',
        ),
        _override('movedAway01', categoryId: 'rice'),
        _override('hiddenFeed1', hidden: true),
        _override('pinnedRice1', categoryId: 'rice', pinned: true),
      ]);
      final feed = [
        _video('feed0000001'),
        _video('movedAway01'),
        _video('hiddenFeed1'),
        _video('pinnedA0001'),
      ];

      final result = set.buildCategoryFeed('fish', feed);

      expect(result.map((v) => v.id), [
        'pinnedA0001',
        'pinnedB0001',
        'manualNew01',
        'manualOld01',
        'feed0000001',
      ]);
    });

    test('a dish in two categories stays in both when admin changes exist', () {
      // Chicken biryani is categorised as rice but also matches meat.
      final feed = [_video('biryani0001', category: 'rice')];
      final unrelated = VideoOverrideSet([_override('other000001')]);
      expect(unrelated.buildCategoryFeed('meat', feed).map((v) => v.id), [
        'biryani0001',
      ]);

      final moved = VideoOverrideSet([
        _override('biryani0001', categoryId: 'rice'),
      ]);
      expect(moved.buildCategoryFeed('meat', feed), isEmpty);
    });

    test('a video moved in appears in its new category', () {
      final set = VideoOverrideSet([
        _override('movedIn0001', categoryId: 'rice'),
      ]);
      final result = set.buildCategoryFeed('rice', [
        _video('other000001', category: 'rice'),
      ]);
      expect(result.map((v) => v.id), ['movedIn0001', 'other000001']);
    });

    test('nextPinnedOrder continues after the last pinned video', () {
      final set = VideoOverrideSet([
        _override('pinnedA0001', pinned: true, order: 10),
        _override('pinnedB0001', pinned: true, order: 30),
        _override('pinnedRice1', categoryId: 'rice', pinned: true, order: 90),
      ]);
      expect(set.nextPinnedOrder('fish'), 40);
      expect(set.nextPinnedOrder('dal'), 0);
    });

    test('fromMap and toFirestoreFields round-trip', () {
      final original = _override(
        'roundTrip01',
        source: VideoOverride.sourceManual,
        pinned: true,
        order: 30,
        date: '2025-05-01T00:00:00Z',
      );
      final copy = VideoOverride.fromMap(
        original.id,
        original.toFirestoreFields(),
      );
      expect(copy.toFirestoreFields(), original.toFirestoreFields());
      expect(copy.toVideoModel().category, 'fish');
    });
  });

  group('CategoryModel', () {
    test('Firestore fields parse back to the same category', () {
      final category = CategoryService.builtInCategories().first;
      final copy = CategoryModel.fromMap({
        ...category.toFirestoreFields(),
        'id': category.id,
      });
      expect(copy.toFirestoreFields(), category.toFirestoreFields());
      expect(copy.active, isTrue);
    });

    test('colorToHex matches the CategoryData format', () {
      expect(CategoryModel.colorToHex(const Color(0xFFFF6B35)), '0xFFFF6B35');
    });

    test('built-in categories get orders in steps of 10', () {
      final orders = CategoryService.builtInCategories().map((c) => c.order);
      expect(orders.take(3), [0, 10, 20]);
    });
  });

  group('CategoryService.replaceCategories', () {
    test('an empty list falls back to the built-in categories', () {
      final service = CategoryService();
      service.replaceCategories([
        CategoryModel(
          id: 'only',
          nameEn: 'Only',
          nameBn: 'Only',
          icon: 'x',
          gradientColors: const [Color(0xFF000000), Color(0xFFFFFFFF)],
          keywords: const ['only'],
        ),
      ]);
      expect(service.categories.map((c) => c.id), ['only']);

      service.replaceCategories(const []);
      expect(
        service.categories.length,
        CategoryService.builtInCategories().length,
      );
    });
  });

  group('parseYouTubeVideoId', () {
    test('reads common link shapes', () {
      const id = 'dQw4w9WgXcQ';
      for (final input in [
        id,
        'https://www.youtube.com/watch?v=$id',
        'https://m.youtube.com/watch?v=$id&t=30s',
        'https://youtu.be/$id?si=abc',
        'youtube.com/shorts/$id',
        'https://www.youtube.com/embed/$id',
      ]) {
        expect(parseYouTubeVideoId(input), id, reason: input);
      }
    });

    test('rejects other links', () {
      expect(
        parseYouTubeVideoId('https://example.com/watch?v=dQw4w9WgXcQ'),
        isNull,
      );
      expect(parseYouTubeVideoId('not a link'), isNull);
    });
  });
}
