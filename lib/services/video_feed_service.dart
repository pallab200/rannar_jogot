import '../models/category_model.dart';
import '../utils/constants.dart';
import 'feed_api_service.dart';
import 'youtube_service.dart';
import 'youtube_rss_service.dart';

class VideoFeedService {
  VideoFeedService({
    FeedApiService? feedApiService,
    YouTubeService? youTubeService,
    YoutubeRssService? youtubeRssService,
  }) : _feedApiService = feedApiService ?? FeedApiService(),
       _youTubeService = youTubeService ?? YouTubeService(),
       _youtubeRssService = youtubeRssService ?? YoutubeRssService();

  final FeedApiService _feedApiService;
  final YouTubeService _youTubeService;
  final YoutubeRssService _youtubeRssService;

  YoutubeRssService get youtubeRssService => _youtubeRssService;

  bool get _canUseDirectYouTube => AppConstants.youtubeApiKey.trim().isNotEmpty;

  Future<Map<String, dynamic>> getLatestVideos({String? pageToken}) async {
    if (_isRssSourceToken(pageToken)) {
      return _youtubeRssService.getLatestVideos(pageToken: pageToken);
    }

    if (_isDirectSourceToken(pageToken)) {
      if (!_canUseDirectYouTube) {
        return _youtubeRssService.getLatestVideos();
      }

      try {
        return await _fetchLatestFromYouTube(
          pageToken: _extractDirectSourceToken(pageToken),
        );
      } catch (_) {
        return _youtubeRssService.getLatestVideos();
      }
    }

    final remote = await _tryRemoteFeed(
      pageToken: pageToken,
      remoteLoader: (token) =>
          _feedApiService.getLatestVideos(pageToken: token),
    );
    if (remote != null) {
      return _sanitizeRemoteResult(remote);
    }

    if (_canUseDirectYouTube) {
      try {
        return await _fetchLatestFromYouTube(pageToken: pageToken);
      } catch (_) {
        // Fall back gracefully to zero-quota RSS feed
      }
    }

    return _youtubeRssService.getLatestVideos(pageToken: pageToken);
  }

  Future<Map<String, dynamic>> getTrendingVideos({String? pageToken}) async {
    if (_isRssSourceToken(pageToken)) {
      return _youtubeRssService.getTrendingVideos(pageToken: pageToken);
    }

    if (_isDirectSourceToken(pageToken)) {
      if (!_canUseDirectYouTube) {
        return _youtubeRssService.getTrendingVideos();
      }

      try {
        return await _fetchTrendingFromYouTube(
          pageToken: _extractDirectSourceToken(pageToken),
        );
      } catch (_) {
        return _youtubeRssService.getTrendingVideos();
      }
    }

    final remote = await _tryRemoteFeed(
      pageToken: pageToken,
      remoteLoader: (token) =>
          _feedApiService.getTrendingVideos(pageToken: token),
    );
    if (remote != null) {
      return _sanitizeRemoteResult(remote);
    }

    if (_canUseDirectYouTube) {
      try {
        return await _fetchTrendingFromYouTube(pageToken: pageToken);
      } catch (_) {
        // Fall back gracefully to zero-quota RSS feed
      }
    }

    return _youtubeRssService.getTrendingVideos(pageToken: pageToken);
  }

  Future<Map<String, dynamic>> getCategoryVideos(
    CategoryModel category, {
    String? pageToken,
  }) async {
    if (_isRssSourceToken(pageToken)) {
      return _fetchCategoryFromRss(category, pageToken: pageToken);
    }

    if (_isDirectSourceToken(pageToken)) {
      if (!_canUseDirectYouTube) {
        return _fetchCategoryFromRss(category, pageToken: pageToken);
      }

      try {
        return await _fetchCategoryFromYouTube(
          category,
          pageToken: _extractDirectSourceToken(pageToken),
        );
      } catch (_) {
        return _fetchCategoryFromRss(category, pageToken: pageToken);
      }
    }

    final remote = await _tryRemoteFeed(
      pageToken: pageToken,
      remoteLoader: (token) =>
          _feedApiService.getCategoryVideos(category.id, pageToken: token),
    );
    if (remote != null) {
      return _sanitizeRemoteResult(remote);
    }

    if (_canUseDirectYouTube) {
      try {
        return await _fetchCategoryFromYouTube(category, pageToken: pageToken);
      } catch (_) {
        // Fall back gracefully to RSS
      }
    }

    return _fetchCategoryFromRss(category, pageToken: pageToken);
  }

  Future<Map<String, dynamic>> searchVideos({
    required String query,
    String? pageToken,
  }) async {
    final remote = await _feedApiService.searchVideos(
      query: query,
      pageToken: pageToken,
    );
    if (remote != null) {
      return remote;
    }

    if (_canUseDirectYouTube) {
      try {
        return await _youTubeService.searchWithDetails(
          query: '$query বাংলাদেশী রান্না',
          maxResults: AppConstants.searchMaxResults,
          pageToken: pageToken,
        );
      } catch (_) {
        // Fall back gracefully to RSS search
      }
    }

    return _youtubeRssService.searchVideos(
      query: query,
      pageToken: pageToken,
    );
  }

  Future<Map<String, dynamic>?> _tryRemoteFeed({
    required String? pageToken,
    required Future<Map<String, dynamic>?> Function(String? pageToken)
    remoteLoader,
  }) async {
    if (!_feedApiService.isConfigured) {
      return null;
    }

    final remoteResult = await remoteLoader(pageToken);
    if (remoteResult != null) {
      return remoteResult;
    }

    if (_isRemotePageToken(pageToken)) {
      throw Exception('Failed to load remote feed page $pageToken.');
    }

    return null;
  }

  Future<Map<String, dynamic>> _fetchLatestFromYouTube({String? pageToken}) {
    return _youTubeService.searchWithDetails(
      query: AppConstants.latestFeedQuery,
      maxResults: AppConstants.maxResults,
      pageToken: pageToken,
      order: 'date',
    );
  }

  Future<Map<String, dynamic>> _fetchTrendingFromYouTube({String? pageToken}) {
    return _youTubeService.getTrendingCookingVideos(
      maxResults: AppConstants.maxResults,
      pageToken: pageToken,
    );
  }

  Future<Map<String, dynamic>> _fetchCategoryFromYouTube(
    CategoryModel category, {
    String? pageToken,
  }) {
    return _youTubeService.searchWithDetails(
      query: buildCategoryQuery(category),
      maxResults: AppConstants.maxResults,
      pageToken: pageToken,
      order: 'date',
    );
  }

  String buildCategoryQuery(CategoryModel category) {
    final keywords = category.keywords.take(4).join(' ');
    return '${category.nameEn} $keywords বাংলাদেশী রান্না recipe';
  }

  Map<String, dynamic> _sanitizeRemoteResult(
    Map<String, dynamic> remoteResult,
  ) {
    final nextPageToken = remoteResult['nextPageToken'] as String?;
    if (_canUseDirectYouTube || !_isDirectSourceToken(nextPageToken)) {
      return remoteResult;
    }

    return {...remoteResult, 'nextPageToken': null};
  }



  bool _isRssSourceToken(String? pageToken) {
    return pageToken != null &&
        (pageToken.startsWith('rss:') ||
            pageToken.startsWith('rss_trend:') ||
            pageToken.startsWith('rss_search:') ||
            pageToken.startsWith('rss_cat_'));
  }

  Future<Map<String, dynamic>> _fetchCategoryFromRss(
    CategoryModel category, {
    String? pageToken,
  }) async {
    return _youtubeRssService.getCategoryVideos(
      category,
      pageToken: pageToken,
    );
  }

  bool _isRemotePageToken(String? pageToken) {
    return pageToken != null && int.tryParse(pageToken) != null;
  }

  bool _isDirectSourceToken(String? pageToken) {
    return pageToken != null && pageToken.startsWith('yt:');
  }

  String? _extractDirectSourceToken(String? pageToken) {
    if (!_isDirectSourceToken(pageToken)) {
      return pageToken;
    }

    return pageToken!.substring(3);
  }
}
