import 'package:flutter_test/flutter_test.dart';
import 'package:rannar_jogot/models/video_model.dart';
import 'package:rannar_jogot/services/category_service.dart';

void main() {
  group('CategoryService and Search Enhancement Tests', () {
    late CategoryService categoryService;

    setUp(() {
      categoryService = CategoryService();
    });

    test('findMatchingCategory matches English and Bengali category names', () {
      final fishCat = categoryService.findMatchingCategory('fish');
      expect(fishCat?.id, 'fish');

      final fishBnCat = categoryService.findMatchingCategory('মাছের রেসিপি');
      expect(fishBnCat?.id, 'fish');

      final biryaniCat = categoryService.findMatchingCategory('biryani');
      expect(biryaniCat?.id, 'rice');

      final snacksCat = categoryService.findMatchingCategory('নাস্তা');
      expect(snacksCat?.id, 'snacks');

      final sweetsCat = categoryService.findMatchingCategory('মিষ্টি');
      expect(sweetsCat?.id, 'sweets');
    });

    test('getSearchKeywords expands synonyms across Bengali and English', () {
      final fishKeywords = categoryService.getSearchKeywords('fish');
      expect(fishKeywords, contains('মাছ'));
      expect(fishKeywords, contains('ilish'));

      final chickenKeywords = categoryService.getSearchKeywords('chicken');
      expect(chickenKeywords, contains('মুরগি'));
      expect(chickenKeywords, contains('চিকেন'));

      final sweetsKeywords = categoryService.getSearchKeywords('মিষ্টি');
      expect(sweetsKeywords, contains('sweet'));
      expect(sweetsKeywords, contains('রসগোল্লা'));
    });

    test('searchLocalVideos ranks exact title matches and category keyword matches', () {
      final List<VideoModel> videos = [
        VideoModel(
          id: 'v1',
          title: 'ইলিশ মাছের পাতুড়ি রেসিপি',
          description: 'ঐতিহ্যবাহী বাঙালি রান্না',
          thumbnailUrl: 'http://thumb.jpg',
          channelTitle: 'Spice Bangla',
          channelId: 'c1',
          publishedAt: '2026-01-01',
          category: 'fish',
        ),
        VideoModel(
          id: 'v2',
          title: 'চিকেন বিরিয়ানি রেসিপি',
          description: 'সুস্বাদু বিরিয়ানি',
          thumbnailUrl: 'http://thumb.jpg',
          channelTitle: 'Atanur Rannaghar',
          channelId: 'c2',
          publishedAt: '2026-01-02',
          category: 'rice',
        ),
        VideoModel(
          id: 'v3',
          title: 'বিকেলের মুচমুচে নাস্তা ও চপ',
          description: 'সহজ নাস্তা তৈরি',
          thumbnailUrl: 'http://thumb.jpg',
          channelTitle: 'Popi Kitchen',
          channelId: 'c3',
          publishedAt: '2026-01-03',
          category: 'snacks',
        ),
      ];

      // Search in English for 'fish' -> should find 'ইলিশ মাছের পাতুড়ি'
      final fishResults = categoryService.searchLocalVideos(videos, 'fish');
      expect(fishResults.map((v) => v.id), contains('v1'));
      expect(fishResults.first.id, 'v1');

      // Search in English for 'biryani' -> should find 'চিকেন বিরিয়ানি'
      final biryaniResults = categoryService.searchLocalVideos(videos, 'biryani');
      expect(biryaniResults.map((v) => v.id), contains('v2'));
      expect(biryaniResults.first.id, 'v2');

      // Search in English for 'snacks' -> should find 'বিকেলের মুচমুচে নাস্তা'
      final snacksResults = categoryService.searchLocalVideos(videos, 'snacks');
      expect(snacksResults.map((v) => v.id), contains('v3'));
      expect(snacksResults.first.id, 'v3');
    });

    test('getVideosByCategory retrieves all keyword-relevant videos without omitting dual-nature dishes', () {
      final List<VideoModel> videos = [
        VideoModel(
          id: 'v-chicken-biryani',
          title: 'চিকেন বিরিয়ানি রেসিপি',
          description: 'মাংস ও বাসমতী চালের বিরিয়ানি',
          thumbnailUrl: 'http://thumb.jpg',
          channelTitle: 'Banglar Rannaghor',
          channelId: 'c1',
          publishedAt: '2026-01-01',
          category: 'meat', // Classified primarily as meat
        ),
        VideoModel(
          id: 'v-plain-rice',
          title: 'বাসমতী চালের ঝরঝরে ভাত রান্না',
          description: 'রাইস রেসিপি',
          thumbnailUrl: 'http://thumb.jpg',
          channelTitle: 'AroundMeBD',
          channelId: 'c2',
          publishedAt: '2026-01-02',
          category: 'rice',
        ),
      ];

      // Even though v-chicken-biryani has category 'meat', clicking 'rice' should include it!
      final riceVideos = categoryService.getVideosByCategory(videos, 'rice');
      expect(riceVideos.map((v) => v.id), contains('v-chicken-biryani'));
      expect(riceVideos.map((v) => v.id), contains('v-plain-rice'));
    });
  });
}
