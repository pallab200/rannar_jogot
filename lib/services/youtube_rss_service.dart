import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/category_model.dart';
import '../models/video_model.dart';
import '../utils/constants.dart';
import 'category_service.dart';

/// Holds web scrape results including parsed videos and continuation token.
class ChannelWebResult {
  final List<VideoModel> videos;
  final String? continuationToken;

  const ChannelWebResult({
    required this.videos,
    this.continuationToken,
  });
}

/// Zero-quota YouTube Service.
///
/// Combines YouTube's official Atom/RSS feed endpoint (for immediate real-time
/// uploads) with YouTube's Web scraper and continuation browse endpoint to
/// fetch unlimited videos across all featured channels without requiring any
/// API key or consuming Google Cloud quota.
class YoutubeRssService {
  YoutubeRssService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  List<VideoModel> _cachedRssVideos = [];

  List<VideoModel> get cachedRssVideos => List.unmodifiable(_cachedRssVideos);
  List<VideoModel> get cachedVideos => List.unmodifiable(_cachedRssVideos);

  /// Stores active continuation tokens per channel (channelId -> continuationToken).
  final Map<String, String> _channelContinuations = {};
  bool get hasMoreContinuations => _channelContinuations.isNotEmpty;

  bool _isFetchingMore = false;
  bool _isBackgroundLoading = false;

  static final RegExp _entryPattern = RegExp(
    r'<entry>(.*?)</entry>',
    dotAll: true,
  );
  static final RegExp _videoIdPattern = RegExp(r'<yt:videoId>(.*?)</yt:videoId>');
  static final RegExp _channelIdPattern = RegExp(
    r'<yt:channelId>(.*?)</yt:channelId>',
  );
  static final RegExp _titlePattern = RegExp(r'<title>(.*?)</title>');
  static final RegExp _authorPattern = RegExp(
    r'<author>\s*<name>(.*?)</name>',
    dotAll: true,
  );
  static final RegExp _publishedPattern = RegExp(
    r'<published>(.*?)</published>',
  );
  static final RegExp _thumbnailPattern = RegExp(
    r'<media:thumbnail\s+url="([^"]+)"',
  );
  static final RegExp _descriptionPattern = RegExp(
    r'<media:description>(.*?)</media:description>',
    dotAll: true,
  );
  static final RegExp _viewsPattern = RegExp(r'views="(\d+)"');

  /// Fetches videos for a single channel from its public YouTube RSS feed.
  Future<List<VideoModel>> fetchFeedOnly(
    String channelId, {
    String? channelName,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final trimmedId = channelId.trim();
    if (trimmedId.isEmpty) return const [];

    final url = Uri.parse(
      'https://www.youtube.com/feeds/videos.xml?channel_id=$trimmedId',
    );

    try {
      final response = await _client
          .get(
            url,
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (compatible; RannarJogot/1.0; +https://github.com)',
              'Accept': 'application/atom+xml, application/xml, text/xml',
            },
          )
          .timeout(timeout);

      if (response.statusCode != 200) {
        return const [];
      }

      return parseFeedXml(
        response.body,
        fallbackChannelId: trimmedId,
        fallbackChannelName: channelName,
      );
    } catch (_) {
      return const [];
    }
  }

  /// Fetches videos from YouTube Web / Browse endpoint for a channel.
  ///
  /// If [continuationToken] is null, fetches the channel's initial /videos tab.
  /// If [continuationToken] is provided, calls YouTube internal browse endpoint
  /// to fetch the next batch of 30 videos.
  Future<ChannelWebResult> fetchChannelWebVideos(
    String channelId, {
    String? channelName,
    String? continuationToken,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final trimmedId = channelId.trim();
    if (trimmedId.isEmpty) {
      return const ChannelWebResult(videos: []);
    }

    try {
      if (continuationToken == null || continuationToken.isEmpty) {
        final url = Uri.parse('https://www.youtube.com/channel/$trimmedId/videos');
        final response = await _client.get(
          url,
          headers: {
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
            'Accept-Language': 'en-US,en;q=0.9',
          },
        ).timeout(timeout);

        if (response.statusCode != 200) {
          return const ChannelWebResult(videos: []);
        }

        final match = RegExp(
          r'var ytInitialData\s*=\s*(\{.*?\});</script>',
        ).firstMatch(response.body);
        if (match == null) {
          return const ChannelWebResult(videos: []);
        }

        final Map<String, dynamic> jsonData = jsonDecode(match.group(1)!);
        final result = parseVideosFromWebJson(
          jsonData,
          fallbackChannelId: trimmedId,
          fallbackChannelName: channelName,
        );

        if (result.continuationToken != null) {
          _channelContinuations[trimmedId] = result.continuationToken!;
        } else {
          _channelContinuations.remove(trimmedId);
        }
        return result;
      } else {
        final url = Uri.parse(
          'https://www.youtube.com/youtubei/v1/browse?prettyPrint=false',
        );
        final response = await _client.post(
          url,
          headers: {
            'Content-Type': 'application/json',
            'User-Agent':
                'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
            'Accept-Language': 'en-US,en;q=0.9',
          },
          body: jsonEncode({
            'context': {
              'client': {
                'clientName': 'WEB',
                'clientVersion': '2.20240101.00.00',
                'hl': 'en',
                'gl': 'US',
              }
            },
            'continuation': continuationToken,
          }),
        ).timeout(timeout);

        if (response.statusCode != 200) {
          return const ChannelWebResult(videos: []);
        }

        final Map<String, dynamic> jsonData = jsonDecode(response.body);
        final result = parseVideosFromWebJson(
          jsonData,
          fallbackChannelId: trimmedId,
          fallbackChannelName: channelName,
        );

        if (result.continuationToken != null) {
          _channelContinuations[trimmedId] = result.continuationToken!;
        } else {
          _channelContinuations.remove(trimmedId);
        }
        return result;
      }
    } catch (_) {
      return const ChannelWebResult(videos: []);
    }
  }

  /// Fetch videos for a single channel combining Atom RSS with Web scrape.
  ///
  /// Retrieves ~60 to 90 videos per channel on startup with zero quota.
  Future<List<VideoModel>> fetchChannelVideos(
    String channelId, {
    String? channelName,
    Duration timeout = const Duration(seconds: 10),
    int initialWebPages = 1,
  }) async {
    final trimmedId = channelId.trim();
    if (trimmedId.isEmpty) return const [];

    final Map<String, VideoModel> channelMap = {};

    // 1. Atom RSS feed (real-time latest items)
    final rssVideos = await fetchFeedOnly(
      trimmedId,
      channelName: channelName,
      timeout: timeout,
    );
    for (final v in rssVideos) {
      channelMap[v.id] = v;
    }

    // 2. YouTube Web /videos page (initial 30 videos + continuation token)
    final webResult = await fetchChannelWebVideos(
      trimmedId,
      channelName: channelName,
      timeout: timeout,
    );
    for (final v in webResult.videos) {
      channelMap.putIfAbsent(v.id, () => v);
    }

    // 3. Optional continuation batches (another 30+ videos)
    String? token = webResult.continuationToken;
    int pagesFetched = 1;
    while (token != null && pagesFetched < initialWebPages) {
      pagesFetched++;
      final nextResult = await fetchChannelWebVideos(
        trimmedId,
        channelName: channelName,
        continuationToken: token,
        timeout: timeout,
      );
      for (final v in nextResult.videos) {
        channelMap.putIfAbsent(v.id, () => v);
      }
      token = nextResult.continuationToken;
    }

    final list = channelMap.values.toList();
    return VideoModel.filterSupportedFeedVideos(list);
  }

  /// Concurrently fetch videos from all featured cooking channels.
  ///
  /// Across 16 channels, this immediately loads 600+ to 700+ videos.
  Future<List<VideoModel>> fetchAllFeaturedChannels({
    List<Map<String, String>>? channels,
    Duration channelTimeout = const Duration(seconds: 10),
    int initialPagesPerChannel = 1,
  }) async {
    final targetChannels =
        channels ?? AppConstants.featuredCookingChannels;
    if (targetChannels.isEmpty) return const [];

    final tasks = targetChannels.map((c) {
      final channelId = c['channelId'] ?? '';
      final channelName = c['name'] ?? '';
      return fetchChannelVideos(
        channelId,
        channelName: channelName,
        timeout: channelTimeout,
        initialWebPages: initialPagesPerChannel,
      );
    });

    final results = await Future.wait(tasks);

    final Map<String, VideoModel> uniqueVideos = {};
    for (final video in _cachedRssVideos) {
      uniqueVideos[video.id] = video;
    }
    for (final list in results) {
      for (final video in list) {
        uniqueVideos.putIfAbsent(video.id, () => video);
      }
    }

    final sortedVideos = uniqueVideos.values.toList();
    _cachedRssVideos = sortedVideos;
    _sortCachedVideos();

    return _cachedRssVideos;
  }

  /// Fetches the next continuation batches for active channels.
  ///
  /// Appends newly retrieved videos into [_cachedRssVideos].
  Future<int> fetchMoreFromChannels({
    int maxChannels = 4,
    int pagesPerChannel = 1,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    if (_isFetchingMore) return 0;
    if (_channelContinuations.isEmpty) return 0;

    _isFetchingMore = true;
    int addedCount = 0;

    try {
      final eligibleChannels =
          _channelContinuations.entries.take(maxChannels).toList();
      for (final entry in eligibleChannels) {
        final channelId = entry.key;
        String? token = entry.value;

        String? channelName;
        for (final c in AppConstants.featuredCookingChannels) {
          if (c['channelId'] == channelId) {
            channelName = c['name'];
            break;
          }
        }

        for (int p = 0; p < pagesPerChannel && token != null; p++) {
          final res = await fetchChannelWebVideos(
            channelId,
            channelName: channelName,
            continuationToken: token,
            timeout: timeout,
          );
          token = res.continuationToken;

          final existingIds = _cachedRssVideos.map((v) => v.id).toSet();
          final newVideos =
              res.videos.where((v) => !existingIds.contains(v.id)).toList();
          if (newVideos.isNotEmpty) {
            _cachedRssVideos.addAll(newVideos);
            addedCount += newVideos.length;
          }
        }
      }

      if (addedCount > 0) {
        _sortCachedVideos();
      }
    } finally {
      _isFetchingMore = false;
    }

    return addedCount;
  }

  /// Gently loads remaining videos in the background without blocking the UI.
  void startProgressiveBackgroundLoading({
    void Function(List<VideoModel> newBatch)? onBatchLoaded,
    int targetTotal = 3000,
    Duration batchDelay = const Duration(milliseconds: 500),
  }) {
    if (_isBackgroundLoading) return;
    _isBackgroundLoading = true;

    Future.microtask(() async {
      try {
        while (_cachedRssVideos.length < targetTotal &&
            _channelContinuations.isNotEmpty) {
          final beforeCount = _cachedRssVideos.length;
          final added = await fetchMoreFromChannels(
            maxChannels: 2,
            pagesPerChannel: 1,
          );
          if (added == 0) {
            break;
          }
          if (onBatchLoaded != null && _cachedRssVideos.length > beforeCount) {
            final newBatch = _cachedRssVideos.sublist(beforeCount);
            onBatchLoaded(newBatch);
          }
          await Future.delayed(batchDelay);
        }
      } catch (_) {
        // Non-fatal background progressive load
      } finally {
        _isBackgroundLoading = false;
      }
    });
  }

  void _sortCachedVideos() {
    _cachedRssVideos.sort((a, b) {
      final aDate = DateTime.tryParse(a.publishedAt) ?? DateTime(1970);
      final bDate = DateTime.tryParse(b.publishedAt) ?? DateTime(1970);
      return bDate.compareTo(aDate);
    });
  }

  /// Returns a paginated slice of latest videos with continuation support.
  Future<Map<String, dynamic>> getLatestVideos({
    String? pageToken,
    int pageSize = 20,
  }) async {
    if (_cachedRssVideos.isEmpty) {
      await fetchAllFeaturedChannels();
    }

    final pageIndex = _parsePageToken(pageToken, prefix: 'rss:');
    final start = pageIndex * pageSize;

    if (start + pageSize >= _cachedRssVideos.length &&
        _channelContinuations.isNotEmpty) {
      await fetchMoreFromChannels();
    }

    if (start >= _cachedRssVideos.length) {
      return {
        'videos': const <VideoModel>[],
        'nextPageToken': null,
        'totalResults': _cachedRssVideos.length,
        'source': 'rss',
      };
    }

    final end = (start + pageSize).clamp(0, _cachedRssVideos.length);
    final pageVideos = _cachedRssVideos.sublist(start, end);
    final hasMore =
        end < _cachedRssVideos.length || _channelContinuations.isNotEmpty;

    return {
      'videos': pageVideos,
      'nextPageToken': hasMore ? 'rss:${pageIndex + 1}' : null,
      'totalResults': _cachedRssVideos.length,
      'source': 'rss',
    };
  }

  /// Returns trending RSS videos sorted by view count with continuation support.
  Future<Map<String, dynamic>> getTrendingVideos({
    String? pageToken,
    int pageSize = 20,
  }) async {
    if (_cachedRssVideos.isEmpty) {
      await fetchAllFeaturedChannels();
    }

    final pageIndex = _parsePageToken(pageToken, prefix: 'rss_trend:');
    final start = pageIndex * pageSize;

    if (start + pageSize >= _cachedRssVideos.length &&
        _channelContinuations.isNotEmpty) {
      await fetchMoreFromChannels();
    }

    final trendingList = List<VideoModel>.from(_cachedRssVideos)
      ..sort((a, b) {
        final aViews = int.tryParse(a.viewCount) ?? 0;
        final bViews = int.tryParse(b.viewCount) ?? 0;
        return bViews.compareTo(aViews);
      });

    if (start >= trendingList.length) {
      return {
        'videos': const <VideoModel>[],
        'nextPageToken': null,
        'totalResults': trendingList.length,
        'source': 'rss',
      };
    }

    final end = (start + pageSize).clamp(0, trendingList.length);
    final pageVideos = trendingList.sublist(start, end);
    final hasMore =
        end < trendingList.length || _channelContinuations.isNotEmpty;

    return {
      'videos': pageVideos,
      'nextPageToken': hasMore ? 'rss_trend:${pageIndex + 1}' : null,
      'totalResults': trendingList.length,
      'source': 'rss',
    };
  }

  /// Returns category videos with proper continuation-backed pagination.
  Future<Map<String, dynamic>> getCategoryVideos(
    CategoryModel category, {
    String? pageToken,
    int pageSize = 20,
  }) async {
    if (_cachedRssVideos.isEmpty) {
      await fetchAllFeaturedChannels();
    }

    List<VideoModel> matching() => CategoryService().getVideosByCategory(
          _cachedRssVideos,
          category.id,
        );

    final pageIndex =
        _parsePageToken(pageToken, prefix: 'rss_cat_${category.id}:');
    final start = pageIndex * pageSize;

    var currentMatches = matching();
    if (start + pageSize >= currentMatches.length &&
        _channelContinuations.isNotEmpty) {
      await fetchMoreFromChannels();
      currentMatches = matching();
    }

    if (start >= currentMatches.length) {
      return {
        'videos': const <VideoModel>[],
        'nextPageToken': null,
        'totalResults': currentMatches.length,
        'source': 'rss',
      };
    }

    final end = (start + pageSize).clamp(0, currentMatches.length);
    final pageVideos = currentMatches.sublist(start, end);
    final hasMore =
        end < currentMatches.length || _channelContinuations.isNotEmpty;

    return {
      'videos': pageVideos,
      'nextPageToken':
          hasMore ? 'rss_cat_${category.id}:${pageIndex + 1}' : null,
      'totalResults': currentMatches.length,
      'source': 'rss',
    };
  }

  /// Search RSS videos locally with automatic expansion if needed.
  Future<Map<String, dynamic>> searchVideos({
    required String query,
    String? pageToken,
    int pageSize = 20,
  }) async {
    if (_cachedRssVideos.isEmpty) {
      await fetchAllFeaturedChannels();
    }

    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) {
      return {
        'videos': const <VideoModel>[],
        'nextPageToken': null,
        'totalResults': 0,
        'source': 'rss',
      };
    }

    List<VideoModel> matching() => CategoryService().searchLocalVideos(
          _cachedRssVideos,
          query,
        );

    final pageIndex = _parsePageToken(pageToken, prefix: 'rss_search:');
    final start = pageIndex * pageSize;

    var currentMatches = matching();
    if (start + pageSize >= currentMatches.length &&
        _channelContinuations.isNotEmpty) {
      await fetchMoreFromChannels();
      currentMatches = matching();
    }

    if (start >= currentMatches.length) {
      return {
        'videos': const <VideoModel>[],
        'nextPageToken': null,
        'totalResults': currentMatches.length,
        'source': 'rss',
      };
    }

    final end = (start + pageSize).clamp(0, currentMatches.length);
    final pageVideos = currentMatches.sublist(start, end);
    final hasMore =
        end < currentMatches.length || _channelContinuations.isNotEmpty;

    return {
      'videos': pageVideos,
      'nextPageToken': hasMore ? 'rss_search:${pageIndex + 1}' : null,
      'totalResults': currentMatches.length,
      'source': 'rss',
    };
  }

  /// Parses YouTube Web JSON (from initial /videos tab or continuation endpoint).
  static ChannelWebResult parseVideosFromWebJson(
    Map<String, dynamic> data, {
    String? fallbackChannelId,
    String? fallbackChannelName,
  }) {
    final List<VideoModel> videos = [];
    String? continuationToken;

    void parseItems(List? items) {
      if (items == null) return;
      for (final item in items) {
        if (item is! Map) continue;
        final richItem = item['richItemRenderer']?['content'];
        if (richItem != null) {
          final lockup = richItem['lockupViewModel'];
          if (lockup != null) {
            final videoId = lockup['contentId'] as String?;
            if (videoId == null || videoId.isEmpty) continue;

            final metadata = lockup['metadata']?['lockupMetadataViewModel'];
            final title = metadata?['title']?['content'] as String? ?? '';

            String viewCount = '0';
            String publishedAt = '';
            final rows = metadata?['metadata']?['contentMetadataViewModel']
                ?['metadataRows'] as List?;
            if (rows != null && rows.isNotEmpty) {
              final parts = rows[0]?['metadataParts'] as List?;
              if (parts != null) {
                if (parts.isNotEmpty) {
                  viewCount = parseViewCountString(
                    parts[0]?['text']?['content'] ?? '0',
                  );
                }
                if (parts.length > 1) {
                  publishedAt = parseRelativeTime(
                    parts[1]?['text']?['content'] ?? '',
                  );
                }
              }
            }
            if (publishedAt.isEmpty) {
              publishedAt = DateTime.now().toUtc().toIso8601String();
            }

            videos.add(VideoModel(
              id: videoId,
              title: title,
              description: title,
              thumbnailUrl: 'https://img.youtube.com/vi/$videoId/hqdefault.jpg',
              channelTitle: fallbackChannelName ?? '',
              channelId: fallbackChannelId ?? '',
              publishedAt: publishedAt,
              viewCount: viewCount,
              category: 'general',
              feedSource: 'rss',
            ));
          } else if (richItem['videoRenderer'] != null) {
            final vr = richItem['videoRenderer'];
            final videoId = vr['videoId'] as String?;
            if (videoId == null || videoId.isEmpty) continue;
            final title = vr['title']?['runs']?[0]?['text'] as String? ?? '';
            final viewCount = parseViewCountString(
              vr['viewCountText']?['simpleText'] as String? ?? '0',
            );
            final rawTime =
                vr['publishedTimeText']?['simpleText'] as String? ?? '';
            final publishedAt = parseRelativeTime(rawTime);

            videos.add(VideoModel(
              id: videoId,
              title: title,
              description: title,
              thumbnailUrl: 'https://img.youtube.com/vi/$videoId/hqdefault.jpg',
              channelTitle: fallbackChannelName ?? '',
              channelId: fallbackChannelId ?? '',
              publishedAt: publishedAt,
              viewCount: viewCount,
              category: 'general',
              feedSource: 'rss',
            ));
          }
        }

        final continuationItem = item['continuationItemRenderer'];
        if (continuationItem != null) {
          continuationToken = continuationItem['continuationEndpoint']
              ?['continuationCommand']?['token'] as String?;
        }
      }
    }

    // 1. Initial /videos tab structure
    final tabs =
        data['contents']?['twoColumnBrowseResultsRenderer']?['tabs'] as List?;
    if (tabs != null) {
      for (final t in tabs) {
        final tabRenderer = t['tabRenderer'];
        if (tabRenderer != null &&
            (tabRenderer['title'] == 'Videos' ||
                tabRenderer['selected'] == true)) {
          final contents =
              tabRenderer['content']?['richGridRenderer']?['contents'] as List?;
          parseItems(contents);
          break;
        }
      }
    }

    // 2. Continuation browse endpoint response
    final actions = data['onResponseReceivedActions'] as List?;
    if (actions != null && actions.isNotEmpty) {
      final continuationItems = actions[0]?['appendContinuationItemsAction']
          ?['continuationItems'] as List?;
      parseItems(continuationItems);
    }

    return ChannelWebResult(
      videos: VideoModel.filterSupportedFeedVideos(videos),
      continuationToken: continuationToken,
    );
  }

  /// Parses YouTube Atom XML string into a list of [VideoModel].
  static List<VideoModel> parseFeedXml(
    String xml, {
    String? fallbackChannelId,
    String? fallbackChannelName,
  }) {
    if (xml.isEmpty) return const [];

    final matches = _entryPattern.allMatches(xml);
    final List<VideoModel> videos = [];

    for (final match in matches) {
      final entryXml = match.group(1);
      if (entryXml == null || entryXml.isEmpty) continue;

      final videoIdMatch = _videoIdPattern.firstMatch(entryXml);
      final videoId = videoIdMatch?.group(1)?.trim();
      if (videoId == null || videoId.isEmpty) continue;

      final channelIdMatch = _channelIdPattern.firstMatch(entryXml);
      final channelId = channelIdMatch?.group(1)?.trim() ??
          fallbackChannelId ??
          '';

      final titleMatch = _titlePattern.firstMatch(entryXml);
      final rawTitle = titleMatch?.group(1)?.trim() ?? '';
      final title = decodeXmlEntities(rawTitle);

      final authorMatch = _authorPattern.firstMatch(entryXml);
      final rawAuthor = authorMatch?.group(1)?.trim();
      final channelTitle = rawAuthor != null && rawAuthor.isNotEmpty
          ? decodeXmlEntities(rawAuthor)
          : (fallbackChannelName ?? '');

      final publishedMatch = _publishedPattern.firstMatch(entryXml);
      final publishedAt = publishedMatch?.group(1)?.trim() ??
          DateTime.now().toUtc().toIso8601String();

      final thumbMatch = _thumbnailPattern.firstMatch(entryXml);
      final thumbnailUrl = thumbMatch?.group(1)?.trim() ??
          'https://img.youtube.com/vi/$videoId/hqdefault.jpg';

      final descMatch = _descriptionPattern.firstMatch(entryXml);
      final rawDesc = descMatch?.group(1)?.trim() ?? '';
      final description = decodeXmlEntities(rawDesc);

      final viewsMatch = _viewsPattern.firstMatch(entryXml);
      final rawViews = viewsMatch?.group(1)?.trim() ?? '0';
      final viewCount = parseViewCountString(rawViews);

      final video = VideoModel(
        id: videoId,
        title: title,
        description: description,
        thumbnailUrl: thumbnailUrl,
        channelTitle: channelTitle,
        channelId: channelId,
        publishedAt: publishedAt,
        viewCount: viewCount,
        category: 'general',
        feedSource: 'rss',
      );

      videos.add(video);
    }

    return VideoModel.filterSupportedFeedVideos(videos);
  }

  /// Normalizes view count representations (e.g. '19K', '1.5M', '10,989') into numeric strings.
  static String parseViewCountString(String raw) {
    if (raw.isEmpty) return '0';
    final cleaned = raw
        .replaceAll(',', '')
        .replaceAll('views', '')
        .replaceAll('view', '')
        .trim();
    final numMatch = RegExp(r'^([\d\.]+)\s*([KkMmBb])?').firstMatch(cleaned);
    if (numMatch != null) {
      final numVal = double.tryParse(numMatch.group(1) ?? '0') ?? 0;
      final suffix = numMatch.group(2)?.toUpperCase();
      if (suffix == 'K') return (numVal * 1000).toInt().toString();
      if (suffix == 'M') return (numVal * 1000000).toInt().toString();
      if (suffix == 'B') return (numVal * 1000000000).toInt().toString();
      return numVal.toInt().toString();
    }
    return '0';
  }

  /// Converts relative time text (e.g., '5 hours ago', '3 days ago') to ISO 8601 string.
  static String parseRelativeTime(String relative) {
    if (relative.isEmpty) return DateTime.now().toUtc().toIso8601String();
    if (relative.contains('T') ||
        RegExp(r'^\d{4}-\d{2}-\d{2}').hasMatch(relative)) {
      return relative;
    }
    final match = RegExp(
      r'(\d+)\s*(second|minute|hour|day|week|month|year)s?\s*ago',
      caseSensitive: false,
    ).firstMatch(relative);
    if (match != null) {
      final amount = int.tryParse(match.group(1) ?? '0') ?? 0;
      final unit = match.group(2)?.toLowerCase() ?? '';
      final now = DateTime.now().toUtc();
      if (unit.startsWith('second')) {
        return now.subtract(Duration(seconds: amount)).toIso8601String();
      }
      if (unit.startsWith('minute')) {
        return now.subtract(Duration(minutes: amount)).toIso8601String();
      }
      if (unit.startsWith('hour')) {
        return now.subtract(Duration(hours: amount)).toIso8601String();
      }
      if (unit.startsWith('day')) {
        return now.subtract(Duration(days: amount)).toIso8601String();
      }
      if (unit.startsWith('week')) {
        return now.subtract(Duration(days: amount * 7)).toIso8601String();
      }
      if (unit.startsWith('month')) {
        return now.subtract(Duration(days: amount * 30)).toIso8601String();
      }
      if (unit.startsWith('year')) {
        return now.subtract(Duration(days: amount * 365)).toIso8601String();
      }
    }
    return DateTime.now().toUtc().toIso8601String();
  }

  /// Decodes XML / HTML character entity references into plain text.
  static String decodeXmlEntities(String input) {
    if (input.isEmpty) return input;
    return input
        .replaceAll('&amp;', '&')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'")
        .replaceAll('&#39;', "'")
        .replaceAll('&#x27;', "'")
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ');
  }

  int _parsePageToken(String? pageToken, {required String prefix}) {
    if (pageToken == null || !pageToken.startsWith(prefix)) {
      return 0;
    }
    final rawIndex = pageToken.substring(prefix.length);
    return int.tryParse(rawIndex) ?? 0;
  }
}
