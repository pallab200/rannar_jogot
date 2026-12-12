import 'video_model.dart';

/// An admin change to one video, stored in `videos/{youtubeVideoId}`.
///
/// `source` is `manual` for a video the admin added by hand, and `override`
/// for a video from the automatic feed that was pinned, moved or hidden.
class VideoOverride {
  static const String sourceManual = 'manual';
  static const String sourceOverride = 'override';

  final String id;
  final String categoryId;
  final String source;
  final bool pinned;
  final bool hidden;
  final int order;

  // A copy of the video's details, so pinned and manual videos can be shown
  // even when the feed doesn't contain them.
  final String title;
  final String description;
  final String thumbnailUrl;
  final String channelTitle;
  final String channelId;
  final String publishedAt;
  final String duration;

  const VideoOverride({
    required this.id,
    required this.categoryId,
    required this.source,
    this.pinned = false,
    this.hidden = false,
    this.order = 0,
    this.title = '',
    this.description = '',
    this.thumbnailUrl = '',
    this.channelTitle = '',
    this.channelId = '',
    this.publishedAt = '',
    this.duration = '',
  });

  factory VideoOverride.fromVideo(
    VideoModel video, {
    required String categoryId,
    required String source,
    bool pinned = false,
    bool hidden = false,
    int order = 0,
  }) {
    return VideoOverride(
      id: video.id,
      categoryId: categoryId,
      source: source,
      pinned: pinned,
      hidden: hidden,
      order: order,
      title: video.title,
      description: video.description,
      thumbnailUrl: video.thumbnailUrl,
      channelTitle: video.channelTitle,
      channelId: video.channelId,
      publishedAt: video.publishedAt,
      duration: video.duration,
    );
  }

  factory VideoOverride.fromMap(String id, Map<String, dynamic> map) {
    String text(String key) => map[key] as String? ?? '';
    return VideoOverride(
      id: id,
      categoryId: text('categoryId'),
      source: map['source'] as String? ?? sourceOverride,
      pinned: map['pinned'] as bool? ?? false,
      hidden: map['hidden'] as bool? ?? false,
      order: (map['order'] as num?)?.toInt() ?? 0,
      title: text('title'),
      description: text('description'),
      thumbnailUrl: text('thumbnailUrl'),
      channelTitle: text('channelTitle'),
      channelId: text('channelId'),
      publishedAt: text('publishedAt'),
      duration: text('duration'),
    );
  }

  bool get isManual => source == sourceManual;

  /// Fields for Firestore, without the timestamps AdminRepository adds.
  Map<String, dynamic> toFirestoreFields() {
    return {
      'categoryId': categoryId,
      'source': source,
      'pinned': pinned,
      'hidden': hidden,
      'order': order,
      'title': title,
      'description': description,
      'thumbnailUrl': thumbnailUrl,
      'channelTitle': channelTitle,
      'channelId': channelId,
      'publishedAt': publishedAt,
      'duration': duration,
    };
  }

  VideoOverride copyWith({
    String? categoryId,
    String? source,
    bool? pinned,
    bool? hidden,
    int? order,
    VideoModel? details,
  }) {
    return VideoOverride(
      id: id,
      categoryId: categoryId ?? this.categoryId,
      source: source ?? this.source,
      pinned: pinned ?? this.pinned,
      hidden: hidden ?? this.hidden,
      order: order ?? this.order,
      title: details?.title ?? title,
      description: details?.description ?? description,
      thumbnailUrl: details?.thumbnailUrl ?? thumbnailUrl,
      channelTitle: details?.channelTitle ?? channelTitle,
      channelId: details?.channelId ?? channelId,
      publishedAt: details?.publishedAt ?? publishedAt,
      duration: details?.duration ?? duration,
    );
  }

  VideoModel toVideoModel() {
    return VideoModel(
      id: id,
      title: title,
      description: description,
      thumbnailUrl: thumbnailUrl,
      channelTitle: channelTitle,
      channelId: channelId,
      publishedAt: publishedAt,
      duration: duration,
      category: categoryId,
    );
  }
}

/// All admin overrides, applied on top of the automatic feed.
///
/// Pure Dart with no Firebase types, so it is easy to unit test.
class VideoOverrideSet {
  VideoOverrideSet(Iterable<VideoOverride> overrides)
    : _byId = {for (final o in overrides) o.id: o};

  VideoOverrideSet.empty() : _byId = const {};

  final Map<String, VideoOverride> _byId;

  bool get isEmpty => _byId.isEmpty;

  Iterable<VideoOverride> get all => _byId.values;

  VideoOverride? operator [](String videoId) => _byId[videoId];

  bool isHidden(String videoId) => _byId[videoId]?.hidden ?? false;

  /// Drops hidden videos and moves videos to the category the admin chose.
  List<VideoModel> apply(List<VideoModel> videos) {
    if (_byId.isEmpty) return videos;
    final result = <VideoModel>[];
    for (final video in videos) {
      final override = _byId[video.id];
      if (override == null) {
        result.add(video);
      } else if (!override.hidden) {
        result.add(
          override.categoryId.isEmpty
              ? video
              : video.copyWith(category: override.categoryId),
        );
      }
    }
    return result;
  }

  /// Builds one category's feed: pinned videos first (by `order`), then the
  /// other admin videos for this category (newest first), then the automatic
  /// feed without hidden or moved-away videos. Each video appears once.
  List<VideoModel> buildCategoryFeed(
    String categoryId,
    List<VideoModel> feed,
  ) {
    if (_byId.isEmpty) return feed;
    if (categoryId == 'all') return apply(feed);

    final mine = _byId.values
        .where((o) => !o.hidden && o.categoryId == categoryId)
        .toList();
    final pinned = mine.where((o) => o.pinned).toList()
      ..sort((a, b) => a.order.compareTo(b.order));
    final extras = mine.where((o) => !o.pinned).toList()
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));

    final seen = <String>{};
    final result = <VideoModel>[];
    void add(VideoModel video) {
      if (seen.add(video.id)) result.add(video);
    }

    for (final o in pinned) {
      add(o.toVideoModel());
    }
    for (final o in extras) {
      add(o.toVideoModel());
    }
    for (final video in apply(feed)) {
      // CategoryService already matched the feed to this category, and a
      // dish can belong to two (chicken biryani: rice and meat). Only an
      // admin move takes a video out.
      final movedTo = _byId[video.id]?.categoryId ?? '';
      if (movedTo.isEmpty || movedTo == categoryId) add(video);
    }
    return result;
  }

  /// The next free `order` value for a newly pinned video in [categoryId].
  int nextPinnedOrder(String categoryId) {
    var maxOrder = -10;
    for (final o in _byId.values) {
      if (o.pinned && o.categoryId == categoryId && o.order > maxOrder) {
        maxOrder = o.order;
      }
    }
    return maxOrder + 10;
  }
}
