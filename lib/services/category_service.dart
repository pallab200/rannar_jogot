import '../models/category_model.dart';
import '../models/video_model.dart';
import '../utils/constants.dart';

class CategoryService {
  static final CategoryService _instance = CategoryService._internal();
  factory CategoryService() => _instance;
  CategoryService._internal();

  List<CategoryModel> _categories = const [];
  bool _initialized = false;

  List<CategoryModel> get categories {
    _ensureInitialized();
    return _categories;
  }

  void _ensureInitialized() {
    if (!_initialized) {
      _categories = builtInCategories();
      _initialized = true;
    }
  }

  /// The categories shipped in the app ([CategoryData]). Used until
  /// Firestore answers, and whenever Firestore has no active categories.
  static List<CategoryModel> builtInCategories() {
    final categories = <CategoryModel>[];
    for (var i = 0; i < CategoryData.categories.length; i++) {
      final data = CategoryData.categories[i];
      categories.add(CategoryModel.fromMap({...data, 'order': i * 10}));
    }
    return categories;
  }

  /// Swaps in the active categories from Firestore. An empty list puts the
  /// built-in categories back, so the app never ends up with none.
  void replaceCategories(List<CategoryModel> remoteCategories) {
    final counts = {for (final c in categories) c.id: c.videoCount};
    final next = remoteCategories.isEmpty
        ? builtInCategories()
        : List<CategoryModel>.from(remoteCategories);
    for (final category in next) {
      category.videoCount = counts[category.id] ?? 0;
    }
    _categories = next;
    _initialized = true;
  }

  /// Normalizes Bengali characters for robust search and matching.
  static String normalizeBengali(String input) {
    if (input.isEmpty) return '';
    return input
        .replaceAll('ড়', 'র')
        .replaceAll('ঢ়', 'র')
        .replaceAll('ী', 'ি')
        .replaceAll('ূ', 'ু')
        .replaceAll('ষ', 'শ')
        .replaceAll('স', 'শ')
        .replaceAll('ণ', 'ন')
        .replaceAll('য়', 'য')
        .replaceAll('ৎ', 'ত')
        .replaceAll('\u09BC', '')
        .replaceAll('\u200C', '')
        .replaceAll('\u200D', '')
        .trim();
  }

  /// Calculates Levenshtein edit distance between two strings.
  static int levenshtein(String s, String t) {
    if (s == t) return 0;
    if (s.isEmpty) return t.length;
    if (t.isEmpty) return s.length;

    List<int> v0 = List<int>.generate(t.length + 1, (i) => i);
    List<int> v1 = List<int>.filled(t.length + 1, 0);

    for (int i = 0; i < s.length; i++) {
      v1[0] = i + 1;
      for (int j = 0; j < t.length; j++) {
        int cost = (s.codeUnitAt(i) == t.codeUnitAt(j)) ? 0 : 1;
        v1[j + 1] = [
          v1[j] + 1,
          v0[j + 1] + 1,
          v0[j] + cost,
        ].reduce((a, b) => a < b ? a : b);
      }
      for (int j = 0; j <= t.length; j++) {
        v0[j] = v1[j];
      }
    }
    return v1[t.length];
  }

  /// Checks if two words match fuzzily with typo tolerance.
  static bool isFuzzyMatch(String word1, String word2) {
    final w1 = word1.trim().toLowerCase();
    final w2 = word2.trim().toLowerCase();
    if (w1 == w2) return true;
    if (w1.isEmpty || w2.isEmpty) return false;

    // Check Bengali normalization match
    final norm1 = normalizeBengali(w1);
    final norm2 = normalizeBengali(w2);
    if (norm1 == norm2) return true;

    // Substring match for longer words
    if (w1.length >= 4 && w2.contains(w1)) return true;
    if (w2.length >= 4 && w1.contains(w2)) return true;

    final dist = levenshtein(w1, w2);
    final minLen = w1.length < w2.length ? w1.length : w2.length;

    if (minLen >= 6) {
      return dist <= 2;
    } else if (minLen >= 4) {
      return dist <= 1;
    }
    return false;
  }

  /// Comprehensive culinary dictionary for English, Bengali, and Banglish transliteration.
  static const Map<String, List<String>> culinaryBilingualMap = {
    // Rice & Biryani
    'biryani': [
      'বিরিয়ানি',
      'biriyani',
      'briyani',
      'biyani',
      'birani',
      'কাচ্চি',
      'kacchi',
      'পোলাও',
      'pulao',
      'tehari',
      'তেহারি',
    ],
    'বিরিয়ানি': [
      'biryani',
      'biriyani',
      'briyani',
      'কাচ্চি',
      'পোলাও',
      'pulao',
      'tehari',
      'তেহারি',
    ],
    'briyani': [
      'biryani',
      'biriyani',
      'বিরিয়ানি',
      'কাচ্চি',
      'পোলাও',
      'tehari',
    ],
    'biriyani': [
      'biryani',
      'বিরিয়ানি',
      'কাচ্চি',
      'পোলাও',
      'tehari',
    ],
    'kacchi': [
      'কাচ্চি',
      'কাচ্চি বিরিয়ানি',
      'biryani',
      'বিরিয়ানি',
    ],
    'কাচ্চি': [
      'kacchi',
      'kacchi biryani',
      'বিরিয়ানি',
      'biryani',
    ],
    'khichuri': [
      'খিচুড়ি',
      'খিচুড়ি',
      'khicuri',
      'khechuri',
      'khichdi',
      'ভুনা খিচুড়ি',
    ],
    'খিচুড়ি': [
      'khichuri',
      'khicuri',
      'khichdi',
      'ভুনা খিচুড়ি',
      'খিচুড়ি',
    ],
    'khicuri': [
      'khichuri',
      'খিচুড়ি',
      'খিচুড়ি',
      'khichdi',
    ],
    'khichdi': [
      'খিচুড়ি',
      'khichuri',
      'khicuri',
    ],
    'pulao': [
      'পোলাও',
      'polao',
      'morog polao',
      'rice',
      'ভাত',
    ],
    'পোলাও': [
      'pulao',
      'polao',
      'মোরগ পোলাও',
      'rice',
    ],
    'polao': [
      'পোলাও',
      'pulao',
      'rice',
    ],
    'tehari': [
      'তেহারি',
      'teheri',
      'tahari',
      'biryani',
    ],
    'তেহারি': [
      'tehari',
      'teheri',
      'biryani',
    ],
    'rice': [
      'ভাত',
      'পোলাও',
      'pulao',
      'খিচুড়ি',
      'khichuri',
      'বিরিয়ানি',
      'biryani',
    ],
    'ভাত': [
      'rice',
      'পোলাও',
      'খিচুড়ি',
      'বিরিয়ানি',
    ],

    // Meat & Poultry
    'chicken': [
      'মুরগি',
      'মুরগির',
      'চিকেন',
      'দেশি মুরগি',
      'chiken',
      'roast',
      'রোস্ট',
    ],
    'মুরগি': [
      'chicken',
      'চিকেন',
      'chiken',
      'মুরগির',
      'roast',
      'রোস্ট',
      'মুরগী',
    ],
    'চিকেন': [
      'chicken',
      'chiken',
      'মুরগি',
      'মুরগির',
      'roast',
    ],
    'chiken': [
      'chicken',
      'মুরগি',
      'চিকেন',
      'মুরগির',
      'roast',
    ],
    'beef': [
      'গরু',
      'গরুর',
      'গরুর মাংস',
      'beef curry',
      'goru',
      'gorur',
    ],
    'গরু': [
      'beef',
      'গরুর',
      'গরুর মাংস',
      'beef curry',
      'goru',
    ],
    'goru': [
      'beef',
      'গরু',
      'গরুর',
      'গরুর মাংস',
    ],
    'gorur': [
      'beef',
      'গরু',
      'গরুর মাংস',
    ],
    'mutton': [
      'খাসি',
      'খাসির',
      'খাসির মাংস',
      'khasi',
      'khasir',
      'গোশত',
    ],
    'খাসি': [
      'mutton',
      'খাসির',
      'খাসির মাংস',
      'khasi',
      'গোশত',
    ],
    'khasi': [
      'mutton',
      'খাসি',
      'খাসির মাংস',
    ],
    'meat': [
      'মাংস',
      'গরু',
      'beef',
      'মুরগি',
      'chicken',
      'খাসি',
      'mutton',
      'kebab',
    ],
    'মাংস': [
      'meat',
      'গরু',
      'beef',
      'মুরগি',
      'chicken',
      'খাসি',
      'mutton',
      'গোশত',
    ],
    'kebab': [
      'কাবাব',
      'টিক্কা',
      'tikka',
      'শিক কাবাব',
    ],
    'কাবাব': [
      'kebab',
      'kabab',
      'টিক্কা',
    ],
    'roast': [
      'রোস্ট',
      'chicken roast',
      'মুরগির রোস্ট',
    ],
    'রোস্ট': [
      'roast',
      'chicken roast',
      'মুরগির রোস্ট',
    ],

    // Eggs & Poultry
    'egg': [
      'ডিম',
      'ডিমের',
      'dim',
      'dim bhuna',
      'ডিম ভুনা',
    ],
    'ডিম': [
      'egg',
      'dim',
      'ডিমের',
      'egg curry',
      'ডিম ভুনা',
    ],
    'dim': [
      'ডিম',
      'egg',
      'ডিমের',
      'dim bhuna',
      'ডিম ভুনা',
    ],

    // Fish
    'fish': [
      'মাছ',
      'mach',
      'মাছের',
      'ilish',
      'elish',
      'ইলিশ',
      'rui',
      'রুই',
      'chingri',
      'চিংড়ি',
      'katla',
      'কাতলা',
    ],
    'মাছ': [
      'fish',
      'mach',
      'মাছের',
      'ilish',
      'elish',
      'ইলিশ',
      'rui',
      'রুই',
      'chingri',
      'চিংড়ি',
      'katla',
      'কাতলা',
    ],
    'mach': [
      'মাছ',
      'fish',
      'মাছের',
    ],
    'ilish': [
      'ইলিশ',
      'elish',
      'hilsa',
      'hilsha',
      'মাছ',
      'fish',
    ],
    'ইলিশ': [
      'ilish',
      'elish',
      'hilsa',
      'মাছ',
      'fish',
    ],
    'elish': [
      'ilish',
      'ইলিশ',
      'hilsa',
      'মাছ',
      'fish',
    ],
    'hilsa': [
      'ইলিশ',
      'elish',
      'ilish',
      'মাছ',
      'fish',
    ],
    'chingri': [
      'চিংড়ি',
      'prawn',
      'shrimp',
      'chingri malai curry',
    ],
    'চিংড়ি': [
      'chingri',
      'prawn',
      'shrimp',
      'মালাইকারি',
    ],
    'prawn': [
      'চিংড়ি',
      'chingri',
      'shrimp',
    ],
    'shrimp': [
      'চিংড়ি',
      'chingri',
      'prawn',
    ],
    'rui': [
      'রুই',
      'রুই মাছ',
      'rui mach',
    ],
    'রুই': [
      'rui',
      'রুই মাছ',
      'rui mach',
    ],
    'shutki': [
      'শুঁটকি',
      'shutki bhorta',
      'শুঁটকি ভুনা',
    ],
    'শুঁটকি': [
      'shutki',
      'শুটকি',
    ],

    // Vegetables
    'vegetable': [
      'সবজি',
      'sobji',
      'শাক',
      'ভর্তা',
      'আলু',
      'বেগুন',
    ],
    'vegetables': [
      'সবজি',
      'sobji',
      'শাক',
      'ভর্তা',
      'আলু',
      'বেগুন',
    ],
    'সবজি': [
      'vegetable',
      'vegetables',
      'sobji',
      'শাক',
      'ভর্তা',
      'আলু',
      'বেগুন',
    ],
    'sobji': [
      'সবজি',
      'vegetable',
      'vegetables',
    ],
    'alu': [
      'আলু',
      'আলুর',
      'potato',
      'aloo',
      'আলুর চপ',
    ],
    'aloo': [
      'আলু',
      'আলুর',
      'potato',
      'alu',
    ],
    'potato': [
      'আলু',
      'আলুর',
      'alu',
      'aloo',
      'alur chop',
    ],
    'আলু': [
      'alu',
      'potato',
      'aloo',
      'আলুর চপ',
    ],
    'বেগুন': [
      'begun',
      'eggplant',
      'brinjal',
      'বেগুনি',
    ],
    'begun': [
      'বেগুন',
      'eggplant',
      'brinjal',
      'beguni',
    ],
    'শাক': [
      'spinach',
      'পালং শাক',
      'লাল শাক',
      'শাক ভাজি',
    ],
    'ভর্তা': [
      'bhorta',
      'vorta',
      'আলু ভর্তা',
      'বেগুন ভর্তা',
    ],

    // Snacks & Street Food
    'snack': [
      'নাস্তা',
      'বিকেলের নাস্তা',
      'সমুচা',
      'সিঙ্গারা',
      'পকোড়া',
      'চপ',
      'ফুচকা',
      'পিঠা',
    ],
    'snacks': [
      'নাস্তা',
      'বিকেলের নাস্তা',
      'সমুচা',
      'সিঙ্গারা',
      'পকোড়া',
      'চপ',
      'ফুচকা',
      'পিঠা',
    ],
    'নাস্তা': [
      'snack',
      'snacks',
      'বিকেলের নাস্তা',
      'সমুচা',
      'সিঙ্গারা',
      'পকোড়া',
      'চপ',
      'ফুচকা',
      'পিঠা',
    ],
    'singara': [
      'সিঙ্গারা',
      'shingara',
      'সমুচা',
      'samosa',
      'নাস্তা',
    ],
    'shingara': [
      'সিঙ্গারা',
      'singara',
      'সমুচা',
      'samosa',
    ],
    'সিঙ্গারা': [
      'singara',
      'shingara',
      'সমুচা',
      'samosa',
    ],
    'samosa': [
      'সমুচা',
      'somuca',
      'সিঙ্গারা',
      'নাস্তা',
    ],
    'সমুচা': [
      'samosa',
      'somuca',
      'সিঙ্গারা',
    ],
    'fuchka': [
      'ফুচকা',
      'phuchka',
      'চটপটি',
      'chotpoti',
      'street food',
    ],
    'ফুচকা': [
      'fuchka',
      'phuchka',
      'চটপটি',
    ],
    'chotpoti': [
      'চটপটি',
      'ফুচকা',
      'fuchka',
    ],
    'চটপটি': [
      'chotpoti',
      'ফুচকা',
    ],
    'pitha': [
      'পিঠা',
      'ভাপা পিঠা',
      'চিতই পিঠা',
      'পাটিসাপটা',
    ],
    'পিঠা': [
      'pitha',
      'ভাপা পিঠা',
      'চিতই পিঠা',
      'পাটিসাপটা',
    ],
    'chop': [
      'চপ',
      'আলুর চপ',
      'ডিম চপ',
    ],
    'চপ': [
      'chop',
      'alur chop',
      'আলুর চপ',
      'ডিম চপ',
    ],
    'paratha': [
      'পরোটা',
      'porota',
      'ruti',
    ],
    'পরোটা': [
      'paratha',
      'porota',
      'রুটি',
    ],
    'porota': [
      'পরোটা',
      'paratha',
    ],
    'roti': [
      'রুটি',
      'ruti',
      'পরোটা',
    ],
    'রুটি': [
      'roti',
      'ruti',
      'পরোটা',
    ],

    // Sweets & Desserts
    'sweet': [
      'মিষ্টি',
      'mishti',
      'misti',
      'sweets',
      'রসগোল্লা',
      'পায়েস',
      'হালুয়া',
      'সেমাই',
    ],
    'sweets': [
      'মিষ্টি',
      'mishti',
      'misti',
      'sweet',
      'রসগোল্লা',
      'পায়েস',
      'হালুয়া',
      'সেমাই',
    ],
    'মিষ্টি': [
      'sweet',
      'sweets',
      'mishti',
      'misti',
      'dessert',
      'রসগোল্লা',
      'পায়েস',
      'হালুয়া',
      'সেমাই',
    ],
    'mishti': [
      'মিষ্টি',
      'sweet',
      'sweets',
      'রসগোল্লা',
      'পায়েস',
    ],
    'misti': [
      'মিষ্টি',
      'sweet',
      'sweets',
      'রসগোল্লা',
    ],
    'roshogolla': [
      'রসগোল্লা',
      'rasgulla',
      'rosogolla',
      'মিষ্টি',
    ],
    'রসগোল্লা': [
      'roshogolla',
      'rasgulla',
      'মিষ্টি',
    ],
    'payesh': [
      'পায়েস',
      'kheer',
      'firni',
      'ফিরনি',
    ],
    'পায়েস': [
      'payesh',
      'kheer',
      'firni',
    ],
    'halwa': [
      'হালুয়া',
      'halua',
      'গাজরের হালুয়া',
    ],
    'হালুয়া': [
      'halwa',
      'halua',
    ],
    'semai': [
      'সেমাই',
      'লাচ্ছা সেমাই',
    ],
    'সেমাই': [
      'semai',
    ],

    // Dal
    'dal': [
      'ডাল',
      'daal',
      'ডালের',
      'মসুর ডাল',
      'মুগ ডাল',
      'ছোলা',
    ],
    'daal': [
      'ডাল',
      'dal',
      'ডালের',
      'মসুর ডাল',
      'মুগ ডাল',
    ],
    'ডাল': [
      'dal',
      'daal',
      'মসুর ডাল',
      'মুগ ডাল',
      'ছোলা',
    ],

    // Baking
    'cake': [
      'কেক',
      'baking',
      'বিস্কুট',
      'পেস্ট্রি',
      'cupcake',
    ],
    'কেক': [
      'cake',
      'baking',
      'বিস্কুট',
      'পেস্ট্রি',
    ],
    'baking': [
      'বেকিং',
      'cake',
      'কেক',
      'cookies',
    ],
    'বেকিং': [
      'baking',
      'cake',
      'কেক',
    ],

    // Drinks
    'tea': [
      'চা',
      'cha',
      'দুধ চা',
      'লেবু চা',
      'মসলা চা',
    ],
    'চা': [
      'tea',
      'cha',
      'দুধ চা',
      'লেবু চা',
      'মসলা চা',
    ],
    'cha': [
      'চা',
      'tea',
    ],
    'coffee': [
      'কফি',
      'cold coffee',
    ],
    'কফি': [
      'coffee',
      'cold coffee',
    ],
    'juice': [
      'জুস',
      'শরবত',
      'শরবত রেসিপি',
      'drink',
    ],
    'জুস': [
      'juice',
      'শরবত',
    ],
    'sharbat': [
      'শরবত',
      'জুস',
      'juice',
    ],
    'শরবত': [
      'sharbat',
      'sherbet',
      'জুস',
      'juice',
    ],
    'lassi': [
      'লাচ্ছি',
      'doi lassi',
    ],
    'লাচ্ছি': [
      'lassi',
    ],
    'borhani': [
      'বোরহানি',
    ],
    'বোরহানি': [
      'borhani',
    ],

    // General cooking
    'recipe': [
      'রেসিপি',
      'রান্না',
      'cooking',
    ],
    'রেসিপি': [
      'recipe',
      'রান্না',
      'cooking',
    ],
    'ranna': [
      'রান্না',
      'cooking',
      'recipe',
      'রেসিপি',
    ],
    'রান্না': [
      'cooking',
      'ranna',
      'recipe',
      'রেসিপি',
    ],
    'cooking': [
      'রান্না',
      'রেসিপি',
      'recipe',
    ],
    'bhuna': [
      'ভুনা',
      'কষা',
      'curry',
    ],
    'ভুনা': [
      'bhuna',
      'কষা',
    ],
  };

  /// Auto-categorize a video based on title, description, and tags
  /// Uses weighted keyword matching with hero ingredient prioritization:
  /// - Title matches: weight 10x
  /// - Channel title matches: weight 1.5x
  /// - Description matches: weight 0.2x (never overrides title)
  String categorizeVideo(VideoModel video) {
    _ensureInitialized();

    final title = video.title.toLowerCase();
    final description = video.description.toLowerCase();
    final channel = video.channelTitle.toLowerCase();

    Map<String, double> scores = {};

    for (final category in _categories) {
      double score = 0;

      for (final keyword in category.keywords) {
        final kw = keyword.toLowerCase();

        // Title match has dominant weight
        if (title.contains(kw)) {
          score += 10.0;
        }

        // Channel name match
        if (channel.contains(kw)) {
          score += 1.5;
        }

        // Description match has very light weight
        if (description.contains(kw)) {
          score += 0.2;
        }
      }

      // Domain Prioritization for Hero Ingredients
      if (category.id == 'rice' &&
          (title.contains('biryani') ||
              title.contains('বিরিয়ানি') ||
              title.contains('khichuri') ||
              title.contains('খিচুড়ি') ||
              title.contains('পোলাও') ||
              title.contains('pulao') ||
              title.contains('tehari') ||
              title.contains('তেহারি'))) {
        score += 8.0;
      }

      if (category.id == 'fish' &&
          (title.contains('মাছ') ||
              title.contains('fish') ||
              title.contains('ilish') ||
              title.contains('ইলিশ') ||
              title.contains('chingri') ||
              title.contains('চিংড়ি'))) {
        score += 8.0;
      }

      if (category.id == 'meat' &&
          (title.contains('মাংস') ||
              title.contains('chicken') ||
              title.contains('চিকেন') ||
              title.contains('মুরগি') ||
              title.contains('beef') ||
              title.contains('গরু') ||
              title.contains('mutton') ||
              title.contains('খাসি'))) {
        score += 8.0;
      }

      scores[category.id] = score;
    }

    // Find the category with the highest score
    String bestCategory = 'general';
    double bestScore = 0;

    scores.forEach((categoryId, score) {
      if (score > bestScore) {
        bestScore = score;
        bestCategory = categoryId;
      }
    });

    // Minimum threshold to assign a category
    if (bestScore < 2.0) {
      return 'general';
    }

    return bestCategory;
  }

  /// Categorize a list of videos
  List<VideoModel> categorizeVideos(List<VideoModel> videos) {
    return videos.map((video) {
      final category = categorizeVideo(video);
      return video.copyWith(category: category);
    }).toList();
  }

  /// Checks if a video matches a category.
  /// Strict category isolation: prevents unrelated cross-category pollution
  /// while supporting legitimate dual-nature dishes (e.g. Chicken Biryani in Rice & Biryani).
  bool isVideoMatchingCategory(VideoModel video, CategoryModel category) {
    if (video.category == category.id) return true;

    // Strict Category Isolation rules:
    // 1. Meat or Fish dishes must NEVER pollute Vegetables, Sweets, Drinks, or Dal.
    if ((video.category == 'meat' || video.category == 'fish') &&
        (category.id == 'vegetables' ||
            category.id == 'sweets' ||
            category.id == 'drinks' ||
            category.id == 'dal')) {
      return false;
    }

    // 2. Sweets, Drinks, Dal, Baking must never cross into Meat, Fish, or Rice.
    if ((video.category == 'sweets' ||
            video.category == 'drinks' ||
            video.category == 'dal' ||
            video.category == 'baking') &&
        (category.id == 'meat' ||
            category.id == 'fish' ||
            category.id == 'rice')) {
      return false;
    }

    // 3. For legitimate dual-nature or unassigned videos, match ONLY if TITLE
    // contains an explicit primary keyword of this category.
    final title = video.title.toLowerCase();
    final normTitle = normalizeBengali(title);

    for (final kw in category.keywords) {
      final lowerKw = kw.toLowerCase();
      final normKw = normalizeBengali(lowerKw);
      if (title.contains(lowerKw) || normTitle.contains(normKw)) {
        return true;
      }
    }
    return false;
  }

  /// Get videos filtered by category with strict isolation
  List<VideoModel> getVideosByCategory(
    List<VideoModel> allVideos,
    String categoryId,
  ) {
    if (categoryId == 'all') return allVideos;
    final category = getCategoryById(categoryId);
    if (category == null) {
      return allVideos.where((v) => v.category == categoryId).toList();
    }

    final seenIds = <String>{};
    final matching = <VideoModel>[];

    // 1. Direct category assignment matches first
    for (final video in allVideos) {
      if (video.category == categoryId && seenIds.add(video.id)) {
        matching.add(video);
      }
    }

    // 2. Additional title-based matches (satisfying strict isolation rules)
    for (final video in allVideos) {
      if (seenIds.add(video.id) && isVideoMatchingCategory(video, category)) {
        matching.add(video);
      }
    }

    return matching;
  }

  /// Finds a matching category for a given search query (by ID, English name, Bengali name, or keyword)
  CategoryModel? findMatchingCategory(String query) {
    _ensureInitialized();
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return null;

    // 1. Direct ID match
    for (final cat in _categories) {
      if (cat.id.toLowerCase() == clean) return cat;
    }

    // 2. Name match (English or Bengali)
    for (final cat in _categories) {
      final nameEn = cat.nameEn.toLowerCase();
      final nameBn = cat.nameBn.toLowerCase();
      if (clean == nameEn ||
          clean == nameBn ||
          nameEn.contains(clean) ||
          clean.contains(nameEn) ||
          nameBn.contains(clean) ||
          clean.contains(nameBn)) {
        return cat;
      }
    }

    // 3. Keyword match
    for (final cat in _categories) {
      for (final kw in cat.keywords) {
        final lowerKw = kw.toLowerCase();
        if (clean == lowerKw ||
            clean.contains(lowerKw) ||
            lowerKw.contains(clean)) {
          return cat;
        }
      }
    }

    return null;
  }

  /// Expands a search query into synonymous keywords across Bengali and English,
  /// including phonetic Banglish transliteration and typo tolerance.
  List<String> getSearchKeywords(String query) {
    _ensureInitialized();
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return const [];

    final terms =
        clean.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toSet();
    terms.add(clean);

    // Add normalized Bengali form
    final normClean = normalizeBengali(clean);
    if (normClean.isNotEmpty && normClean != clean) {
      terms.add(normClean);
    }

    // Check if query corresponds to a category
    final matchedCategory = findMatchingCategory(clean);
    if (matchedCategory != null) {
      terms.addAll(matchedCategory.keywords.map((k) => k.toLowerCase()));
      terms.add(matchedCategory.id.toLowerCase());
      terms.add(matchedCategory.nameEn.toLowerCase());
      terms.add(matchedCategory.nameBn.toLowerCase());
    }

    for (final term in terms.toList()) {
      // 1. Direct dictionary match
      final synList = culinaryBilingualMap[term];
      if (synList != null) {
        terms.addAll(synList.map((s) => s.toLowerCase()));
      }

      // 2. Fuzzy match against dictionary keys for words >= 4 chars
      if (term.length >= 4) {
        for (final entry in culinaryBilingualMap.entries) {
          if (isFuzzyMatch(term, entry.key)) {
            terms.add(entry.key);
            terms.addAll(entry.value.map((s) => s.toLowerCase()));
          }
        }
      }
    }

    return terms.toList();
  }

  /// Searches local video list with scoring, bilingual expansion, and fuzzy typo tolerance.
  List<VideoModel> searchLocalVideos(List<VideoModel> videos, String query) {
    _ensureInitialized();
    final clean = query.trim().toLowerCase();
    if (clean.isEmpty) return const [];

    final searchKeywords = getSearchKeywords(query);
    final queryWords =
        clean.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    final normQuery = normalizeBengali(clean);

    final scoredVideos = <MapEntry<VideoModel, double>>[];

    for (final video in videos) {
      final title = video.title.toLowerCase();
      final normTitle = normalizeBengali(title);
      final desc = video.description.toLowerCase();
      final channel = video.channelTitle.toLowerCase();
      final cat = video.category.toLowerCase();

      double score = 0;

      // 1. Exact query match bonus
      if (title.contains(clean)) {
        score += 30.0;
      } else if (normTitle.contains(normQuery)) {
        score += 25.0;
      }

      if (channel.contains(clean)) {
        score += 15.0;
      }
      if (desc.contains(clean)) {
        score += 4.0;
      }

      // 2. Keyword matches
      for (final kw in searchKeywords) {
        final lowerKw = kw.toLowerCase();
        final normKw = normalizeBengali(lowerKw);

        if (title.contains(lowerKw)) {
          score += 10.0;
        } else if (normTitle.contains(normKw)) {
          score += 8.0;
        }

        if (channel.contains(lowerKw)) {
          score += 3.0;
        }
        if (cat == lowerKw) {
          score += 5.0;
        }
        if (desc.contains(lowerKw)) {
          score += 1.0;
        }
      }

      // 3. Word-level fuzzy matches against title words
      final titleWords = title
          .split(RegExp(r'[\s|–—,\.\-\(\)\[\]]+'))
          .where((w) => w.isNotEmpty);
      for (final qWord in queryWords) {
        if (qWord.length >= 4) {
          for (final tWord in titleWords) {
            if (isFuzzyMatch(qWord, tWord)) {
              score += 8.0;
              break;
            }
          }
        }
      }

      if (score > 0) {
        scoredVideos.add(MapEntry(video, score));
      }
    }

    // Sort by score descending
    scoredVideos.sort((a, b) => b.value.compareTo(a.value));

    final seenIds = <String>{};
    final results = <VideoModel>[];
    for (final entry in scoredVideos) {
      if (seenIds.add(entry.key.id)) {
        results.add(entry.key);
      }
    }

    return results;
  }

  /// Get category by ID
  CategoryModel? getCategoryById(String id) {
    _ensureInitialized();
    try {
      return _categories.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }

  /// Update video counts for each category
  void updateCategoryCounts(List<VideoModel> videos) {
    _ensureInitialized();
    for (final category in _categories) {
      category.videoCount = getVideosByCategory(videos, category.id).length;
    }
  }
}
