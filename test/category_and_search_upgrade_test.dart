import 'package:flutter_test/flutter_test.dart';
import 'package:rannar_jogot/models/video_model.dart';
import 'package:rannar_jogot/services/category_service.dart';

void main() {
  group('Search Engine and Typo Tolerance Tests', () {
    final categoryService = CategoryService();

    final testVideos = [
      VideoModel(
        id: 'v1',
        title: 'ইলিশ মাছের পাতুরি রেসিপি | Ilish Macher Paturi',
        description: 'Traditional Bengali hilsa fish',
        thumbnailUrl: '',
        channelTitle: 'Spice Bangla',
        channelId: 'c1',
        publishedAt: '2026-10-10',
        category: 'fish',
      ),
      VideoModel(
        id: 'v2',
        title: 'স্পেশাল চিকেন বিরিয়ানি রেসিপি | Chicken Dum Biryani',
        description: 'Tasty homemade biryani',
        thumbnailUrl: '',
        channelTitle: 'Atanur Rannaghar',
        channelId: 'c2',
        publishedAt: '2026-10-10',
        category: 'rice',
      ),
      VideoModel(
        id: 'v3',
        title: 'মজাদার ডিম ভুনা রেসিপি | Dim Bhuna Recipe',
        description: 'Easy egg curry for lunch',
        thumbnailUrl: '',
        channelTitle: 'Cooking Studio by Umme',
        channelId: 'c3',
        publishedAt: '2026-10-10',
        category: 'meat',
      ),
      VideoModel(
        id: 'v4',
        title: 'গরুর মাংসের ভুনা | Traditional Beef Bhuna Recipe',
        description: 'Gorur mangsho bhuna recipe',
        thumbnailUrl: '',
        channelTitle: 'Villfood',
        channelId: 'c4',
        publishedAt: '2026-10-10',
        category: 'meat',
      ),
      VideoModel(
        id: 'v5',
        title: 'মুচমুচে আলুর চপ তৈরির রেসিপি | Alur Chop',
        description: 'Evening snack recipe with potato',
        thumbnailUrl: '',
        channelTitle: 'Popi Kitchen with Village Food',
        channelId: 'c5',
        publishedAt: '2026-10-10',
        category: 'snacks',
      ),
      VideoModel(
        id: 'v6',
        title: 'রসগোল্লা রেসিপি | Soft Spongy Roshogolla',
        description: 'Traditional Bengali sweet mishti',
        thumbnailUrl: '',
        channelTitle: 'Banglar Rannaghor',
        channelId: 'c6',
        publishedAt: '2026-10-10',
        category: 'sweets',
      ),
      VideoModel(
        id: 'v7',
        title: 'ঝরঝরে ভুনা খিচুড়ি রেসিপি | Bhuna Khichuri',
        description: 'Rainy day special khichdi',
        thumbnailUrl: '',
        channelTitle: 'Selinas Kitchen',
        channelId: 'c7',
        publishedAt: '2026-10-10',
        category: 'rice',
      ),
      VideoModel(
        id: 'v8',
        title: 'মিক্সড সবজি রান্না | Mixed Vegetable Labra',
        description: 'Healthy seasonal vegetables',
        thumbnailUrl: '',
        channelTitle: 'Shampas Kitchen',
        channelId: 'c8',
        publishedAt: '2026-10-10',
        category: 'vegetables',
      ),
    ];

    test('finds correct videos with English typos', () {
      // "briyani" should find chicken biryani
      final r1 = categoryService.searchLocalVideos(testVideos, 'briyani');
      expect(r1.map((v) => v.id), contains('v2'));

      // "chiken" should find chicken biryani
      final r2 = categoryService.searchLocalVideos(testVideos, 'chiken');
      expect(r2.map((v) => v.id), contains('v2'));

      // "elish" should find ilish mach
      final r3 = categoryService.searchLocalVideos(testVideos, 'elish');
      expect(r3.map((v) => v.id), contains('v1'));

      // "khicuri" should find khichuri
      final r4 = categoryService.searchLocalVideos(testVideos, 'khicuri');
      expect(r4.map((v) => v.id), contains('v7'));
    });

    test('finds correct videos with English-to-Bengali transliteration', () {
      // Searching "dim" finds "ডিম ভুনা"
      final r1 = categoryService.searchLocalVideos(testVideos, 'dim');
      expect(r1.map((v) => v.id), contains('v3'));

      // Searching "egg" finds "ডিম ভুনা"
      final r2 = categoryService.searchLocalVideos(testVideos, 'egg');
      expect(r2.map((v) => v.id), contains('v3'));

      // Searching "beef" finds "গরুর মাংস"
      final r3 = categoryService.searchLocalVideos(testVideos, 'beef');
      expect(r3.map((v) => v.id), contains('v4'));

      // Searching "goru" finds "গরুর মাংস"
      final r4 = categoryService.searchLocalVideos(testVideos, 'goru');
      expect(r4.map((v) => v.id), contains('v4'));

      // Searching "alu" finds "আলুর চপ"
      final r5 = categoryService.searchLocalVideos(testVideos, 'alu');
      expect(r5.map((v) => v.id), contains('v5'));

      // Searching "potato" finds "আলুর চপ"
      final r6 = categoryService.searchLocalVideos(testVideos, 'potato');
      expect(r6.map((v) => v.id), contains('v5'));

      // Searching "sweet" finds "রসগোল্লা"
      final r7 = categoryService.searchLocalVideos(testVideos, 'sweet');
      expect(r7.map((v) => v.id), contains('v6'));
    });

    test('finds correct videos with Bengali queries and phonetic variants', () {
      // Searching "ইলিশ" finds ilish video
      final r1 = categoryService.searchLocalVideos(testVideos, 'ইলিশ');
      expect(r1.map((v) => v.id), contains('v1'));

      // Searching "মুরগি" finds chicken video
      final r2 = categoryService.searchLocalVideos(testVideos, 'মুরগি');
      expect(r2.map((v) => v.id), contains('v2'));

      // Searching phonetic "মুরগী" also finds chicken video
      final r2b = categoryService.searchLocalVideos(testVideos, 'মুরগী');
      expect(r2b.map((v) => v.id), contains('v2'));

      // Searching "মাংস" finds beef video
      final r3 = categoryService.searchLocalVideos(testVideos, 'মাংস');
      expect(r3.map((v) => v.id), contains('v4'));

      // Searching phonetic "খিচুরি" (with র) finds "খিচুড়ি" (with ড়)
      final r4 = categoryService.searchLocalVideos(testVideos, 'খিচুরি');
      expect(r4.map((v) => v.id), contains('v7'));
    });
  });

  group('Category Isolation Tests (No Cross-Pollution)', () {
    final categoryService = CategoryService();

    final testVideos = [
      VideoModel(
        id: 'fish1',
        title: 'রুই মাছের সর্ষে ঝোল রেসিপি | Rui Macher Shorshe Jhol',
        description: 'Made with mustard and served with hot rice and potato',
        thumbnailUrl: '',
        channelTitle: 'Spice Bangla',
        channelId: 'c1',
        publishedAt: '2026-10-10',
        category: 'fish',
      ),
      VideoModel(
        id: 'meat1',
        title: 'আলু দিয়ে খাসির মাংসের কষা ঝোল | Mutton Kasha with Potato',
        description: 'Tender mutton with potatoes and spices',
        thumbnailUrl: '',
        channelTitle: 'Atanur Rannaghar',
        channelId: 'c2',
        publishedAt: '2026-10-10',
        category: 'meat',
      ),
      VideoModel(
        id: 'sweet1',
        title: 'গুঁড়ো দুধের রসমালাই রেসিপি | Rasmalai Recipe',
        description: 'Dessert made with milk and sugar',
        thumbnailUrl: '',
        channelTitle: 'Banglar Rannaghor',
        channelId: 'c3',
        publishedAt: '2026-10-10',
        category: 'sweets',
      ),
      VideoModel(
        id: 'veg1',
        title: 'পাঁচমিশালি নিরামিষ সবজি লাবড়া | Niramish Sobji Labra',
        description: 'Authentic Bengali vegetable dish without onion or garlic',
        thumbnailUrl: '',
        channelTitle: 'Shampas Kitchen',
        channelId: 'c4',
        publishedAt: '2026-10-10',
        category: 'vegetables',
      ),
    ];

    test('Fish category contains only fish, never meat or vegetables', () {
      final fishVideos = categoryService.getVideosByCategory(testVideos, 'fish');
      final ids = fishVideos.map((v) => v.id).toList();

      expect(ids, contains('fish1'));
      expect(ids, isNot(contains('meat1')));
      expect(ids, isNot(contains('sweet1')));
      expect(ids, isNot(contains('veg1')));
    });

    test('Meat category contains only meat, never fish or sweets', () {
      final meatVideos = categoryService.getVideosByCategory(testVideos, 'meat');
      final ids = meatVideos.map((v) => v.id).toList();

      expect(ids, contains('meat1'));
      expect(ids, isNot(contains('fish1')));
      expect(ids, isNot(contains('sweet1')));
      expect(ids, isNot(contains('veg1')));
    });

    test('Vegetables category contains only vegetables, never meat with potato', () {
      final vegVideos = categoryService.getVideosByCategory(testVideos, 'vegetables');
      final ids = vegVideos.map((v) => v.id).toList();

      expect(ids, contains('veg1'));
      // Mutton with potato must NOT pollute vegetables!
      expect(ids, isNot(contains('meat1')));
      // Fish with potato in description must NOT pollute vegetables!
      expect(ids, isNot(contains('fish1')));
    });

    test('categorizeVideo correctly prioritizes hero ingredients', () {
      final biryaniVideo = VideoModel(
        id: 'cat_b',
        title: 'চিকেন বিরিয়ানি রেসিপি | Chicken Dum Biryani',
        description: 'Delicious rice dish',
        thumbnailUrl: '',
        channelTitle: 'Villfood',
        channelId: 'c5',
        publishedAt: '2026-10-10',
      );
      expect(categoryService.categorizeVideo(biryaniVideo), equals('rice'));

      final fishVideo = VideoModel(
        id: 'cat_f',
        title: 'আলু দিয়ে পাবদা মাছের ঝোল রেসিপি',
        description: 'Fish curry with potato',
        thumbnailUrl: '',
        channelTitle: 'Popi Kitchen',
        channelId: 'c6',
        publishedAt: '2026-10-10',
      );
      // Hero ingredient is fish, not vegetables
      expect(categoryService.categorizeVideo(fishVideo), equals('fish'));

      final meatVideo = VideoModel(
        id: 'cat_m',
        title: 'গরুর মাংসের ভুনা কষা রেসিপি',
        description: 'Special beef curry',
        thumbnailUrl: '',
        channelTitle: 'Selinas Kitchen',
        channelId: 'c7',
        publishedAt: '2026-10-10',
      );
      expect(categoryService.categorizeVideo(meatVideo), equals('meat'));
    });
  });

  group('Non-Cooking Video Filter Tests', () {
    test('isCookingVideo rejects vlogs, Q&A, income, celebrations, and life events', () {
      final nonCookingVideos = [
        VideoModel(
          id: 'nc1',
          title: 'Daily Vlog: গ্রামের মেলায় ঘুরতে গেলাম | Family Vlog',
          description: 'Fun day out at village mela',
          thumbnailUrl: '',
          channelTitle: 'Popi Kitchen',
          channelId: 'c1',
          publishedAt: '2026-10-10',
        ),
        VideoModel(
          id: 'nc2',
          title: 'প্রশ্ন উত্তর পর্ব | Q&A Session with Umme | প্রথম ইনকাম',
          description: 'Answering subscriber questions and first income',
          thumbnailUrl: '',
          channelTitle: 'Cooking Studio by Umme',
          channelId: 'c2',
          publishedAt: '2026-10-10',
        ),
        VideoModel(
          id: 'nc3',
          title: 'Gold Play Button Unboxing & 1 Million Subscriber Celebration',
          description: 'Thank you all subscribers celebration',
          thumbnailUrl: '',
          channelTitle: 'Atanur Rannaghar',
          channelId: 'c3',
          publishedAt: '2026-10-10',
        ),
        VideoModel(
          id: 'nc4',
          title: 'ঈদের শপিং করলাম | Shopping Vlog from Dhaka New Market',
          description: 'Shopping for eid clothes',
          thumbnailUrl: '',
          channelTitle: 'Spice Bangla',
          channelId: 'c4',
          publishedAt: '2026-10-10',
        ),
        VideoModel(
          id: 'nc5',
          title: 'বাগান পরিষ্কার করলাম ও পুকুর সেচ | Village Life',
          description: 'Cleaning the backyard and village pond',
          thumbnailUrl: '',
          channelTitle: 'Villfood',
          channelId: 'c5',
          publishedAt: '2026-10-10',
        ),
        VideoModel(
          id: 'nc6',
          title: 'হাসপাতালে চিকিৎসা নিতে গেলাম | অসুস্থ হয়ে পড়েছিলাম',
          description: 'Hospital visit update',
          thumbnailUrl: '',
          channelTitle: 'Mehek Kitchen',
          channelId: 'c6',
          publishedAt: '2026-10-10',
        ),
      ];

      for (final video in nonCookingVideos) {
        expect(
          VideoModel.isCookingVideo(video),
          isFalse,
          reason: 'Expected "${video.title}" to be identified as non-cooking',
        );
      }
    });

    test('isCookingVideo accepts legitimate cooking recipes', () {
      final legitimateVideos = [
        VideoModel(
          id: 'cook1',
          title: 'ইলিশ মাছের পাতুরি রেসিপি | Authentic Ilish Paturi',
          description: 'Fish wrapped in banana leaves',
          thumbnailUrl: '',
          channelTitle: 'Spice Bangla',
          channelId: 'c1',
          publishedAt: '2026-10-10',
        ),
        VideoModel(
          id: 'cook2',
          title: 'কাচ্চি বিরিয়ানি তৈরির সহজ রেসিপি | Mutton Kacchi Biryani',
          description: 'Dhaka style kacchi biryani',
          thumbnailUrl: '',
          channelTitle: 'Atanur Rannaghar',
          channelId: 'c2',
          publishedAt: '2026-10-10',
        ),
        VideoModel(
          id: 'cook3',
          title: 'স্পঞ্জ রসগোল্লা তৈরির সহজ নিয়ম | Roshogolla Recipe',
          description: 'Homemade soft sweets',
          thumbnailUrl: '',
          channelTitle: 'Banglar Rannaghor',
          channelId: 'c3',
          publishedAt: '2026-10-10',
        ),
        VideoModel(
          id: 'cook4',
          title: 'মুচমুচে আলুর চপ তৈরির রেসিপি | Alur Chop',
          description: 'Crispy evening snack',
          thumbnailUrl: '',
          channelTitle: 'Popi Kitchen',
          channelId: 'c4',
          publishedAt: '2026-10-10',
        ),
      ];

      for (final video in legitimateVideos) {
        expect(
          VideoModel.isCookingVideo(video),
          isTrue,
          reason: 'Expected "${video.title}" to be identified as cooking',
        );
      }
    });
  });
}
