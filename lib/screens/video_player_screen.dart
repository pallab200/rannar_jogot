import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import '../models/video_model.dart';
import '../providers/favorites_provider.dart';
import '../providers/localization_provider.dart';
import '../providers/video_provider.dart';
import '../services/ad_service.dart';
import '../services/cache_service.dart';
import '../services/youtube_service.dart';
import '../utils/app_strings.dart';
import '../utils/constants.dart';
import '../widgets/video_card.dart';

enum _InterstitialTrigger { initial, timed }

class VideoPlayerScreen extends StatefulWidget {
  final VideoModel video;

  const VideoPlayerScreen({super.key, required this.video});

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen>
    with WidgetsBindingObserver {
  final CacheService _cacheService = CacheService();
  final YouTubeService _youtubeService = YouTubeService();
  static const MethodChannel _orientationChannel = MethodChannel(
    'rannar_jogot/orientation',
  );
  YoutubePlayerController? _controller;
  StreamSubscription<YoutubePlayerValue>? _subscription;
  bool _isDescriptionExpanded = false;
  bool _isCheckingAvailability = true;
  bool _isVideoAvailable = false;

  // Fullscreen & playback tracking
  bool _isFullscreen = false;
  bool _wasPlaying = false;
  bool _userExplicitlyPaused = false;
  bool _isTransitioningFullscreen = false;
  DateTime _lastFullscreenToggleTime = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _resumeTimer;
  Timer? _interstitialTimer;
  InterstitialAd? _interstitialAd;
  bool _isAdShowing = false;
  bool _hasShownInitialInterstitial = false;
  bool _isPlaybackActive = false;
  _InterstitialTrigger? _pendingInterstitialTrigger;
  _InterstitialTrigger? _activeInterstitialTrigger;
  bool _wasPlayingBeforeAd = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Keep device locked to portrait by default; only explicit fullscreen rotates
    _lockToPortrait();
    unawaited(context.read<VideoProvider>().addToWatchHistory(widget.video));
    _loadInterstitialAd();
    _initializePlayer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _interstitialTimer?.cancel();
    _resumeTimer?.cancel();
    _subscription?.cancel();
    _interstitialAd?.dispose();
    _controller?.close();
    // Restore portrait lock for the rest of the app
    _lockToPortrait();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      final controller = _controller;
      if (controller != null) {
        final playerState = controller.value.playerState;
        if (playerState == PlayerState.playing ||
            playerState == PlayerState.buffering ||
            _wasPlaying) {
          _wasPlayingBeforeAd = true;
        }
        controller.pauseVideo();
      } else if (_wasPlaying) {
        _wasPlayingBeforeAd = true;
      }
    } else if (state == AppLifecycleState.resumed) {
      if (!_isAdShowing && _wasPlayingBeforeAd && _controller != null) {
        _userExplicitlyPaused = false;
        _wasPlaying = true;
        final c = _controller!;
        c.playVideo();
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted && !_userExplicitlyPaused && !_isAdShowing) {
            c.playVideo();
          }
        });
        _wasPlayingBeforeAd = false;
      }
    }
  }

  Future<void> _lockToPortrait() async {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await _invokeOrientationMethod('forcePortrait');
  }

  Future<void> _initializePlayer() async {
    final autoPlayEnabled = await _cacheService.isAutoplayEnabled();
    if (!mounted) return;

    if (AppConstants.youtubeApiKey.isNotEmpty) {
      final isEmbeddable = await _youtubeService.isVideoEmbeddable(
        widget.video.id,
      );
      if (!mounted) return;

      if (!isEmbeddable) {
        setState(() {
          _isCheckingAvailability = false;
          _isVideoAvailable = false;
        });
        return;
      }
    }

    final controller = YoutubePlayerController.fromVideoId(
      videoId: widget.video.id,
      autoPlay: autoPlayEnabled,
      params: const YoutubePlayerParams(
        showFullscreenButton: true,
        showControls: true,
        showVideoAnnotations: false,
        strictRelatedVideos: true,
        privacyEnhancedMode: true,
        mute: false,
      ),
    );

    controller.setFullScreenListener((isFullscreen) {
      if (!mounted) return;

      _lastFullscreenToggleTime = DateTime.now();
      _isTransitioningFullscreen = true;
      setState(() {
        _isFullscreen = isFullscreen;
      });

      if (isFullscreen) {
        unawaited(_setLandscapeMode());
      } else {
        unawaited(_setPortraitMode());
      }

      // Proactively keep video playing
      _scheduleResume(controller);
    });

    _subscription = controller.stream.listen((value) {
      if (!mounted) return;

      // DO NOT process or auto-resume if an ad is currently displaying!
      if (_isAdShowing) {
        return;
      }

      // Track playback state carefully
      if (value.playerState == PlayerState.playing) {
        _wasPlaying = true;
        _userExplicitlyPaused = false;
      } else if (value.playerState == PlayerState.paused) {
        final msSinceToggle = DateTime.now()
            .difference(_lastFullscreenToggleTime)
            .inMilliseconds;
        final isTransitionPause =
            _isTransitioningFullscreen || msSinceToggle < 3000;

        // If pause is from fullscreen transition or orientation resize, resume!
        if (isTransitionPause) {
          _wasPlaying = true;
          controller.playVideo();
        } else {
          _userExplicitlyPaused = true;
          _wasPlaying = false;
        }
      } else if (value.playerState == PlayerState.ended) {
        _wasPlaying = false;
      }

      _handlePlaybackState(value.playerState);
    });

    setState(() {
      _controller = controller;
      _isCheckingAvailability = false;
      _isVideoAvailable = true;
    });
  }

  void _loadInterstitialAd() {
    if (!AdService.supportsAds || _interstitialAd != null) {
      return;
    }

    InterstitialAd.load(
      adUnitId: AdService.interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }

          _interstitialAd = ad;
          _attachInterstitialCallbacks(ad);
          _showInterstitialIfReady();
        },
        onAdFailedToLoad: (_) {
          _interstitialAd = null;
        },
      ),
    );
  }

  void _attachInterstitialCallbacks(InterstitialAd ad) {
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (ad) {
        _isAdShowing = true;
        if (_activeInterstitialTrigger == _InterstitialTrigger.initial) {
          _hasShownInitialInterstitial = true;
        }
        _interstitialTimer?.cancel();
        _resumeTimer?.cancel();

        // Pause video immediately when ad starts showing
        final controller = _controller;
        if (controller != null) {
          final state = controller.value.playerState;
          if (state == PlayerState.playing ||
              state == PlayerState.buffering ||
              _wasPlaying) {
            _wasPlayingBeforeAd = true;
          }
          controller.pauseVideo();
        } else if (_wasPlaying) {
          _wasPlayingBeforeAd = true;
        }
      },
      onAdDismissedFullScreenContent: (ad) {
        _isAdShowing = false;
        _activeInterstitialTrigger = null;
        ad.dispose();

        // Automatically resume video if it was playing before the ad
        if (_wasPlayingBeforeAd && _controller != null) {
          _userExplicitlyPaused = false;
          _wasPlaying = true;
          final c = _controller!;
          c.playVideo();
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted && !_userExplicitlyPaused && !_isAdShowing) {
              c.playVideo();
            }
          });
          Future.delayed(const Duration(milliseconds: 700), () {
            if (mounted && !_userExplicitlyPaused && !_isAdShowing) {
              c.playVideo();
            }
          });
          _wasPlayingBeforeAd = false;
        }

        _loadInterstitialAd();
        if (_isPlaybackActive) {
          _scheduleTimedInterstitial();
        }
      },
      onAdFailedToShowFullScreenContent: (ad, _) {
        _isAdShowing = false;
        _activeInterstitialTrigger = null;
        ad.dispose();

        // Automatically resume video if it was playing before the ad
        if (_wasPlayingBeforeAd && _controller != null) {
          _userExplicitlyPaused = false;
          _wasPlaying = true;
          final c = _controller!;
          c.playVideo();
          Future.delayed(const Duration(milliseconds: 300), () {
            if (mounted && !_userExplicitlyPaused && !_isAdShowing) {
              c.playVideo();
            }
          });
          Future.delayed(const Duration(milliseconds: 700), () {
            if (mounted && !_userExplicitlyPaused && !_isAdShowing) {
              c.playVideo();
            }
          });
          _wasPlayingBeforeAd = false;
        }

        _loadInterstitialAd();
        if (_isPlaybackActive) {
          _scheduleTimedInterstitial();
        }
      },
    );
  }

  void _requestInterstitial(_InterstitialTrigger trigger) {
    if (!AdService.supportsAds || _isAdShowing) {
      return;
    }

    if (_pendingInterstitialTrigger == trigger ||
        _activeInterstitialTrigger == trigger) {
      return;
    }

    _pendingInterstitialTrigger = trigger;
    _showInterstitialIfReady();
    _loadInterstitialAd();
  }

  void _showInterstitialIfReady() {
    final ad = _interstitialAd;
    final trigger = _pendingInterstitialTrigger;
    if (!mounted ||
        ad == null ||
        trigger == null ||
        _isAdShowing ||
        !_isPlaybackActive) {
      return;
    }

    // Proactively pause video before presenting the interstitial ad
    final controller = _controller;
    if (controller != null) {
      final state = controller.value.playerState;
      if (state == PlayerState.playing ||
          state == PlayerState.buffering ||
          _wasPlaying) {
        _wasPlayingBeforeAd = true;
      }
      controller.pauseVideo();
    } else if (_wasPlaying) {
      _wasPlayingBeforeAd = true;
    }

    _isAdShowing = true;
    _activeInterstitialTrigger = trigger;
    _pendingInterstitialTrigger = null;
    _interstitialAd = null;
    _interstitialTimer?.cancel();
    _resumeTimer?.cancel();

    ad.show();
  }

  void _handlePlaybackState(PlayerState state) {
    final isPlaybackActive =
        state == PlayerState.playing || state == PlayerState.buffering;

    if (state == PlayerState.playing &&
        !_hasShownInitialInterstitial &&
        _pendingInterstitialTrigger != _InterstitialTrigger.initial &&
        _activeInterstitialTrigger != _InterstitialTrigger.initial) {
      _requestInterstitial(_InterstitialTrigger.initial);
    }

    if (_isPlaybackActive == isPlaybackActive) {
      if (isPlaybackActive) {
        _showInterstitialIfReady();
      }
      return;
    }

    _isPlaybackActive = isPlaybackActive;
    if (!isPlaybackActive) {
      _interstitialTimer?.cancel();
      return;
    }

    _showInterstitialIfReady();
    _scheduleTimedInterstitial();
  }

  void _scheduleTimedInterstitial() {
    _interstitialTimer?.cancel();
    if (!_isPlaybackActive || _isAdShowing) {
      return;
    }

    _interstitialTimer = Timer(AdService.interstitialInterval, () {
      if (!mounted || !_isPlaybackActive) {
        return;
      }

      _requestInterstitial(_InterstitialTrigger.timed);
    });
  }

  /// Proactively resumes playback across multiple intervals to ensure
  /// zero interruption when entering/exiting fullscreen or rotating the screen.
  void _scheduleResume(YoutubePlayerController controller) {
    _resumeTimer?.cancel();

    final delays = [80, 200, 450, 750, 1100, 1600, 2200];
    for (final ms in delays) {
      Future.delayed(Duration(milliseconds: ms), () {
        if (!mounted) return;
        if (!_userExplicitlyPaused && !_isAdShowing) {
          controller.playVideo();
        }
      });
    }

    Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted) {
        _isTransitioningFullscreen = false;
      }
    });
  }

  Future<void> _setLandscapeMode() async {
    await _invokeOrientationMethod('forceLandscape');
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  Future<void> _setPortraitMode() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    await _invokeOrientationMethod('forcePortrait');
  }

  Future<void> _invokeOrientationMethod(String method) async {
    try {
      await _orientationChannel.invokeMethod<void>(method);
    } catch (_) {
      // Fall back safely if platform channel is not supported
    }
  }

  Future<void> _toggleFullscreen() async {
    final controller = _controller;
    if (controller == null) return;

    _lastFullscreenToggleTime = DateTime.now();
    _isTransitioningFullscreen = true;

    if (_isFullscreen) {
      controller.exitFullScreen(lock: false);
    } else {
      _wasPlaying = true;
      _userExplicitlyPaused = false;
      controller.enterFullScreen(lock: false);
      _scheduleResume(controller);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Show loading state
    if (_isCheckingAvailability) {
      return Scaffold(
        appBar: _buildAppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    // Show unavailable state
    if (!_isVideoAvailable || _controller == null) {
      return Scaffold(
        appBar: _buildAppBar(),
        body: _buildUnavailableBody(theme),
      );
    }

    return YoutubePlayerControllerProvider(
      controller: _controller!,
      child: Scaffold(
        backgroundColor: _isFullscreen ? Colors.black : null,
        appBar: _isFullscreen ? null : _buildAppBar(),
        body: SingleChildScrollView(
          physics: _isFullscreen
              ? const NeverScrollableScrollPhysics()
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // YouTube Player (permanently mounted so underlying WebView is never destroyed)
              _buildPlayer(),

              if (!_isFullscreen) ...[
                _buildPlayerControls(theme),

                // Video Info
                _buildVideoInfo(theme),

                // Related videos list
                _buildRelatedVideos(),

                const SizedBox(height: 24),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlayer() {
    return AspectRatio(
      aspectRatio: 16 / 9,
      child: YoutubePlayer(
        controller: _controller!,
        aspectRatio: 16 / 9,
        autoFullScreen: false, // auto-rotate disabled per user requirement; rotates only on explicit fullscreen
        keepAlive: true,
        enableFullScreenOnVerticalDrag: false,
      ),
    );
  }

  Widget _buildPlayerControls(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.crop_rotate_rounded,
                      size: 15,
                      color: Color(0xFFE65100),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'Tap for Fullscreen',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: theme.textTheme.bodyMedium?.color,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          FilledButton.tonalIcon(
            onPressed: _toggleFullscreen,
            icon: const Icon(Icons.fullscreen_rounded, size: 20),
            label: const Text('Fullscreen'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              backgroundColor: const Color(0xFFE65100).withValues(alpha: 0.12),
              foregroundColor: const Color(0xFFE65100),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      leading: IconButton(
        icon: const Icon(Icons.arrow_back_rounded),
        onPressed: () => Navigator.pop(context),
      ),
      actions: [
        Consumer<FavoritesProvider>(
          builder: (_, fp, _) {
            final isFav = fp.isFavorite(widget.video.id);
            return IconButton(
              icon: Icon(
                isFav
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: isFav ? Colors.redAccent : null,
              ),
              onPressed: () => fp.toggleFavorite(widget.video),
            );
          },
        ),
        IconButton(
          icon: const Icon(Icons.open_in_browser_rounded),
          tooltip: 'Open in YouTube',
          onPressed: () => _openInYouTube(),
        ),
        IconButton(
          icon: const Icon(Icons.share_rounded),
          tooltip: 'Share',
          onPressed: () => _shareVideo(),
        ),
      ],
    );
  }

  Widget _buildVideoInfo(ThemeData theme) {
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Title
          Text(
            _decodeHtml(widget.video.title),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontSize: 18,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),

          // Stats row
          Row(
            children: [
              if (widget.video.viewCount != '0') ...[
                _statChip(
                  Icons.visibility_outlined,
                  '${widget.video.formattedViewCount} views',
                  theme,
                ),
                const SizedBox(width: 12),
              ],
              if (widget.video.likeCount != '0') ...[
                _statChip(
                  Icons.thumb_up_outlined,
                  widget.video.likeCount,
                  theme,
                ),
                const SizedBox(width: 12),
              ],
              if (widget.video.timeAgo.isNotEmpty)
                _statChip(Icons.access_time, widget.video.timeAgo, theme),
            ],
          ),
          const SizedBox(height: 14),

          // Channel info card
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: theme.dividerColor.withValues(alpha: 0.1),
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: const Color(
                    0xFFE65100,
                  ).withValues(alpha: 0.15),
                  child: Text(
                    widget.video.channelTitle.isNotEmpty
                        ? widget.video.channelTitle[0].toUpperCase()
                        : 'C',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFFE65100),
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.video.channelTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'YouTube Recipe Channel',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Category badge
          if (widget.video.category != 'general') ...[
            Consumer<VideoProvider>(
              builder: (_, vp, _) {
                final cat = vp.getCategoryById(widget.video.category);
                if (cat == null) return const SizedBox.shrink();
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: cat.gradientColors),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: cat.gradientColors.first.withValues(alpha: 0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(cat.icon, style: const TextStyle(fontSize: 14)),
                      const SizedBox(width: 6),
                      Text(
                        cat.nameEn,
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
          ],

          // Description
          if (widget.video.description.isNotEmpty) ...[
            GestureDetector(
              onTap: () => setState(
                () => _isDescriptionExpanded = !_isDescriptionExpanded,
              ),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.03)
                      : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Description', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      widget.video.description,
                      maxLines: _isDescriptionExpanded ? null : 3,
                      overflow: _isDescriptionExpanded
                          ? null
                          : TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _isDescriptionExpanded ? 'Show less' : 'Show more',
                      style: GoogleFonts.poppins(
                        color: const Color(0xFFE65100),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],

          // Related videos header
          Text('More Recipes', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 10),
        ],
      ),
    );
  }

  Widget _buildRelatedVideos() {
    return Consumer<VideoProvider>(
      builder: (_, vp, _) {
        final related = vp.allVideos
            .where((v) => v.id != widget.video.id)
            .take(10)
            .toList();

        return ListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: related.length,
          itemBuilder: (_, i) {
            final v = related[i];
            return VideoCard(
              video: v,
              isCompact: true,
              onTap: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => VideoPlayerScreen(video: v),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildUnavailableBody(ThemeData theme) {
    return SingleChildScrollView(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            color: theme.colorScheme.surfaceContainerHighest,
            child: Column(
              children: [
                const Icon(Icons.ondemand_video_rounded, size: 48),
                const SizedBox(height: 12),
                Text(
                  'This video cannot be played inside the app.',
                  style: theme.textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  'Some YouTube videos block embedded playback. Open it in YouTube instead.',
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _openInYouTube,
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('Open in YouTube'),
                ),
              ],
            ),
          ),

          // Still show related videos
          _buildVideoInfo(Theme.of(context)),
          _buildRelatedVideos(),
        ],
      ),
    );
  }

  Widget _statChip(IconData icon, String text, ThemeData theme) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: theme.textTheme.bodySmall?.color),
        const SizedBox(width: 4),
        Text(text, style: theme.textTheme.bodySmall),
      ],
    );
  }

  Future<void> _openInYouTube() async {
    final url = Uri.parse('https://www.youtube.com/watch?v=${widget.video.id}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _shareVideo() {
    final language = context.read<LocalizationProvider>().currentLanguage;
    final url = 'https://youtu.be/${widget.video.id}';
    final shareText = [
      widget.video.title,
      url,
      '',
      AppStrings.getByLang('shareVideoMessage', language),
      AppConstants.appShareUrl,
    ].join('\n');

    return SharePlus.instance.share(
      ShareParams(text: shareText, subject: widget.video.title),
    );
  }

  String _decodeHtml(String text) {
    return text
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&#39;', "'")
        .replaceAll('&apos;', "'");
  }
}
