class VideoModel {
  static final RegExp _isoDurationPattern = RegExp(
    r'PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?',
  );
  static final RegExp _clockDurationPattern = RegExp(
    r'^(?:(\d+):)?(\d{1,2}):(\d{2})$',
  );
  static final RegExp _shortsMarkerPattern = RegExp(
    r'(^|[^a-z0-9])#?shorts([^a-z0-9]|$)',
    caseSensitive: false,
  );
  static final RegExp _nonCookingMarkerPattern = RegExp(
    r'(?:^|[\s_\-#|–—\[(\/:])(?:'
    r'q\s*&?\s*a|'
    r'qna|'
    r'প্রশ্ন\s*উত্তর|'
    r'প্রশ্নোত্তর|'
    r'unboxing|'
    r'আনবক্সিং|'
    r'play\s*button|'
    r'গোল্ড\s*বাটন|'
    r'সিলভার\s*বাটন|'
    r'subscribers?|'
    r'সাবস্ক্রাইবার|'
    r'income|'
    r'ইনকাম|'
    r'উপার্জন|'
    r'shopping\s*vlog|'
    r'শপিং\s*vlog|'
    r'কেনাকাটা\s*করলাম|'
    r'মার্কেট\s*করলাম|'
    r'tour\s*vlog|'
    r'ভ্রমণ\s*ব্লগ|'
    r'daily\s*vlog|'
    r'ডেইলি\s*ভ্লগ|'
    r'ডেইলি\s*ব্লগ|'
    r'বাগান\s*পরিষ্কার|'
    r'পুকুর\s*সেচ|'
    r'হাসপাতাল|'
    r'hospital|'
    r'চিকিৎসা|'
    r'জীবনের\s*গল্প|'
    r'আমার\s*পরিচয়'
    r')(?:$|[\s_\-#|–—\])\/:])',
    caseSensitive: false,
  );
  static final RegExp _cookingSignalPattern = RegExp(
    r'(?:'
    r'রান্না|রেসিপি|recipe|cooking|cook|food|dish|kitchen|bengali|bangla|traditional|village|'
    r'curry|ঝোল|jhol|ভুনা|bhuna|কষা|kosha|ভাজা|bhaji|vaji|রোস্ট|roast|fry|fried|'
    r'মাছ|mach|macher|fish|ইলিশ|ilish|hilsa|রুই|rui|কাতলা|katla|চিংড়ি|chingri|prawn|shrimp|'
    r'মাংস|meat|মুরগি|চিকেন|chicken|গরু|গরুর|beef|খাসি|mutton|'
    r'বিরিয়ানি|biryani|biriyani|পোলাও|pulao|খিচুড়ি|khichuri|ভাত|rice|tehari|তেহারি|কাচ্চি|'
    r'সবজি|vegetable|শাক|ভর্তা|আলু|aloo|potato|বেগুন|ডাল|dal|daal|'
    r'নাস্তা|snack|ফুচকা|চটপটি|সমুচা|সিঙ্গারা|পিঠা|pitha|চপ|chop|পকোড়া|pakora|'
    r'মিষ্টি|sweet|sweets|mishti|পায়েস|payesh|হালুয়া|halwa|সেমাই|রসগোল্লা|roshogolla|pudding|custard|'
    r'কেক|cake|বিস্কুট|biscuit|baking|pizza|bread|পাউরুটি|পরোটা|paratha|রুটি|roti|naan|'
    r'চা|tea|শরবত|sharbat|sherbet|জুস|juice|লাচ্ছি|lassi|বোরহানি|borhani|coffee|কফি|'
    r'মশলা|মসলা|spices|উপকরণ|টেস্টি|tasty|yummy|delicious|মজাদার|স্বাদে|'
    r'how\s*to\s*make|how\s*to\s*cook|bananor\s*niyom|banano'
    r')',
    caseSensitive: false,
  );

  final String id;
  final String title;
  final String description;
  final String thumbnailUrl;
  final String channelTitle;
  final String channelId;
  final String publishedAt;
  final String duration;
  final String viewCount;
  final String likeCount;
  final String category;
  final String? feedSource;
  bool isFavorite;

  VideoModel({
    required this.id,
    required this.title,
    required this.description,
    required this.thumbnailUrl,
    required this.channelTitle,
    required this.channelId,
    required this.publishedAt,
    this.duration = '',
    this.viewCount = '0',
    this.likeCount = '0',
    this.category = 'general',
    this.feedSource,
    this.isFavorite = false,
  });

  factory VideoModel.fromSearchJson(Map<String, dynamic> json) {
    final snippet = json['snippet'] ?? {};
    final thumbnails = snippet['thumbnails'] ?? {};
    final high =
        thumbnails['high'] ??
        thumbnails['medium'] ??
        thumbnails['default'] ??
        {};

    return VideoModel(
      id: json['id']?['videoId'] ?? '',
      title: snippet['title'] ?? '',
      description: snippet['description'] ?? '',
      thumbnailUrl: high['url'] ?? '',
      channelTitle: snippet['channelTitle'] ?? '',
      channelId: snippet['channelId'] ?? '',
      publishedAt: snippet['publishedAt'] ?? '',
    );
  }

  factory VideoModel.fromVideoJson(Map<String, dynamic> json) {
    final snippet = json['snippet'] ?? {};
    final statistics = json['statistics'] ?? {};
    final contentDetails = json['contentDetails'] ?? {};
    final thumbnails = snippet['thumbnails'] ?? {};
    final high =
        thumbnails['high'] ??
        thumbnails['medium'] ??
        thumbnails['default'] ??
        {};

    return VideoModel(
      id: json['id'] ?? '',
      title: snippet['title'] ?? '',
      description: snippet['description'] ?? '',
      thumbnailUrl: high['url'] ?? '',
      channelTitle: snippet['channelTitle'] ?? '',
      channelId: snippet['channelId'] ?? '',
      publishedAt: snippet['publishedAt'] ?? '',
      duration: _parseDuration(contentDetails['duration'] ?? ''),
      viewCount: statistics['viewCount'] ?? '0',
      likeCount: statistics['likeCount'] ?? '0',
    );
  }

  static String _parseDuration(String isoDuration) {
    final totalSeconds = _durationToSeconds(isoDuration);
    if (totalSeconds == null) return '';

    final hours = totalSeconds ~/ 3600;
    final minutes = (totalSeconds % 3600) ~/ 60;
    final seconds = totalSeconds % 60;

    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'thumbnailUrl': thumbnailUrl,
      'channelTitle': channelTitle,
      'channelId': channelId,
      'publishedAt': publishedAt,
      'duration': duration,
      'viewCount': viewCount,
      'likeCount': likeCount,
      'category': category,
      'isFavorite': isFavorite,
    };
  }

  factory VideoModel.fromJson(Map<String, dynamic> json) {
    return VideoModel(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      thumbnailUrl: json['thumbnailUrl'] ?? '',
      channelTitle: json['channelTitle'] ?? '',
      channelId: json['channelId'] ?? '',
      publishedAt: json['publishedAt'] ?? '',
      duration: json['duration'] ?? '',
      viewCount: json['viewCount'] ?? '0',
      likeCount: json['likeCount'] ?? '0',
      category: json['category'] ?? 'general',
      isFavorite: json['isFavorite'] ?? false,
    );
  }

  VideoModel copyWith({
    String? id,
    String? title,
    String? description,
    String? thumbnailUrl,
    String? channelTitle,
    String? channelId,
    String? publishedAt,
    String? duration,
    String? viewCount,
    String? likeCount,
    String? category,
    String? feedSource,
    bool? isFavorite,
  }) {
    return VideoModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      channelTitle: channelTitle ?? this.channelTitle,
      channelId: channelId ?? this.channelId,
      publishedAt: publishedAt ?? this.publishedAt,
      duration: duration ?? this.duration,
      viewCount: viewCount ?? this.viewCount,
      likeCount: likeCount ?? this.likeCount,
      category: category ?? this.category,
      feedSource: feedSource ?? this.feedSource,
      isFavorite: isFavorite ?? this.isFavorite,
    );
  }

  bool get isShortForm {
    if (_containsShortsMarker(title) || _containsShortsMarker(description)) {
      return true;
    }

    final durationSeconds = _durationToSeconds(duration);
    return durationSeconds != null && durationSeconds <= 60;
  }

  static bool isCookingVideo(VideoModel video) {
    final title = video.title.trim();
    if (title.isEmpty) return false;

    // Reject non-cooking markers (Q&A, unboxing, play button, income, vlogs, hospital, etc.)
    if (_nonCookingMarkerPattern.hasMatch(title)) {
      return false;
    }

    // Must have at least one cooking signal in title, description, or category
    if (_cookingSignalPattern.hasMatch(title)) {
      return true;
    }

    final hasDescSignal = video.description.isNotEmpty &&
        _cookingSignalPattern.hasMatch(video.description);
    final hasCategorySignal =
        video.category != 'general' && video.category.isNotEmpty;

    return hasDescSignal || hasCategorySignal;
  }

  static List<VideoModel> filterSupportedFeedVideos(
    Iterable<VideoModel> videos,
  ) {
    return videos
        .where((video) => !video.isShortForm && isCookingVideo(video))
        .toList(growable: false);
  }

  static bool _containsShortsMarker(String value) {
    if (value.isEmpty) {
      return false;
    }

    return _shortsMarkerPattern.hasMatch(value);
  }

  static int? _durationToSeconds(String value) {
    if (value.isEmpty) {
      return null;
    }

    final normalized = value.trim();
    final clockMatch = _clockDurationPattern.firstMatch(normalized);
    if (clockMatch != null) {
      final hours = int.tryParse(clockMatch.group(1) ?? '0') ?? 0;
      final minutes = int.tryParse(clockMatch.group(2) ?? '0') ?? 0;
      final seconds = int.tryParse(clockMatch.group(3) ?? '0') ?? 0;
      return hours * 3600 + minutes * 60 + seconds;
    }

    final isoMatch = _isoDurationPattern.firstMatch(normalized);
    if (isoMatch == null) {
      return null;
    }

    final hours = int.tryParse(isoMatch.group(1) ?? '0') ?? 0;
    final minutes = int.tryParse(isoMatch.group(2) ?? '0') ?? 0;
    final seconds = int.tryParse(isoMatch.group(3) ?? '0') ?? 0;
    return hours * 3600 + minutes * 60 + seconds;
  }

  String get formattedViewCount {
    final count = int.tryParse(viewCount) ?? 0;
    if (count >= 1000000) {
      return '${(count / 1000000).toStringAsFixed(1)}M';
    } else if (count >= 1000) {
      return '${(count / 1000).toStringAsFixed(1)}K';
    }
    return count.toString();
  }

  String get timeAgo {
    try {
      final published = DateTime.parse(publishedAt);
      final now = DateTime.now();
      final diff = now.difference(published);

      if (diff.inDays > 365) {
        return '${(diff.inDays / 365).floor()}y ago';
      } else if (diff.inDays > 30) {
        return '${(diff.inDays / 30).floor()}mo ago';
      } else if (diff.inDays > 0) {
        return '${diff.inDays}d ago';
      } else if (diff.inHours > 0) {
        return '${diff.inHours}h ago';
      } else {
        return '${diff.inMinutes}m ago';
      }
    } catch (_) {
      return '';
    }
  }
}
