import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../providers/video_provider.dart';
import '../providers/localization_provider.dart';
import '../services/ad_service.dart';
import '../utils/constants.dart';
import '../utils/app_strings.dart';
import '../widgets/offline_indicator.dart';
import '../widgets/video_card.dart';
import '../widgets/category_card.dart';
import '../widgets/shimmer_loading.dart';
import '../widgets/test_banner_ad.dart';
import 'about_screen.dart';
import 'category_screen.dart';
import 'favorites_screen.dart';
import 'history_screen.dart';
import 'privacy_policy_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'video_player_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<VideoProvider>().checkAndAutoReloadIfStale();
    }
  }

  Future<void> _shareApp(String language) {
    final shareText = [
      AppStrings.getByLang('shareAppMessage', language),
      AppConstants.appShareUrl,
    ].join('\n');

    return SharePlus.instance.share(
      ShareParams(text: shareText, subject: AppConstants.appName),
    );
  }

  Future<void> _onBottomNavigationTap(int index) async {
    if (index == 3) {
      await _showMenuSheet();
      return;
    }

    setState(() {
      _currentIndex = index;
    });
  }

  Future<void> _showMenuSheet() async {
    final locProvider = context.read<LocalizationProvider>();
    final lang = locProvider.currentLanguage;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.settings_rounded),
                  title: Text(AppStrings.getByLang('settings', lang)),
                  subtitle: Text(
                    AppStrings.getByLang('settingsSubtitle', lang),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const SettingsScreen()),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.history_rounded),
                  title: Text(AppStrings.getByLang('history', lang)),
                  subtitle: Text(AppStrings.getByLang('historySubtitle', lang)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const HistoryScreen()),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: Text(AppStrings.getByLang('privacyPolicy', lang)),
                  subtitle: Text(
                    AppStrings.getByLang('privacyPolicySubtitle', lang),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyScreen(),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.info_outline_rounded),
                  title: Text(AppStrings.getByLang('about', lang)),
                  subtitle: Text(AppStrings.getByLang('aboutSubtitle', lang)),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AboutScreen()),
                    );
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.share_rounded),
                  title: Text(AppStrings.getByLang('shareApp', lang)),
                  subtitle: Text(
                    AppStrings.getByLang('shareAppSubtitle', lang),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await _shareApp(lang);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screens = [
      const _HomeTab(),
      const _CategoriesTab(),
      const FavoritesScreen(),
      const SizedBox.shrink(),
    ];

    return Consumer<LocalizationProvider>(
      builder: (context, locProvider, _) {
        final lang = locProvider.currentLanguage;
        return Scaffold(
          body: Column(
            children: [
              const OfflineIndicator(),
              Expanded(
                child: IndexedStack(index: _currentIndex, children: screens),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: _onBottomNavigationTap,
              items: [
                BottomNavigationBarItem(
                  icon: const Icon(Icons.home_rounded),
                  label: AppStrings.getByLang('home', lang),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.category_rounded),
                  label: AppStrings.getByLang('categories', lang),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.favorite_rounded),
                  label: AppStrings.getByLang('favorites', lang),
                ),
                BottomNavigationBarItem(
                  icon: const Icon(Icons.menu_rounded),
                  label: AppStrings.getByLang('menu', lang),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HomeTab extends StatefulWidget {
  const _HomeTab();

  @override
  State<_HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<_HomeTab> {
  @override
  void initState() {
    super.initState();
    // Reload on opening when the feed is over 12 hours old.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<VideoProvider>().checkAndAutoReloadIfStale();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Consumer<LocalizationProvider>(
      builder: (context, locProvider, _) {
        final lang = locProvider.currentLanguage;
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                const Text('🍛 ', style: TextStyle(fontSize: 24)),
                Text(
                  AppStrings.getByLang('rannarJogot', lang),
                  style: theme.appBarTheme.titleTextStyle,
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.search_rounded),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SearchScreen()),
                ),
              ),
            ],
          ),
          body: Consumer<VideoProvider>(
            builder: (context, vp, _) {
              if (vp.state == LoadingState.loading && vp.allVideos.isEmpty) {
                return SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionTitle(
                        theme,
                        AppStrings.getByLang('trendingRecipes', lang),
                      ),
                      const ShimmerHorizontalList(),
                      const SizedBox(height: 16),
                      _sectionTitle(
                        theme,
                        AppStrings.getByLang('latestVideos', lang),
                      ),
                      const ShimmerLoading(itemCount: 4),
                    ],
                  ),
                );
              }

              if (vp.state == LoadingState.error && vp.allVideos.isEmpty) {
                return _errorWidget(context, vp, lang);
              }

              return RefreshIndicator(
                onRefresh: () => vp.refresh(),
                color: const Color(0xFFE65100),
                child: NotificationListener<ScrollNotification>(
                  onNotification: (scroll) {
                    if (scroll.metrics.axis == Axis.vertical &&
                        scroll.metrics.pixels >=
                            scroll.metrics.maxScrollExtent - 300) {
                      vp.loadMoreLatestVideos();
                    }
                    return false;
                  },
                  child: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Search Bar Card
                            GestureDetector(
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const SearchScreen(),
                                ),
                              ),
                              child: Container(
                                margin: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  16,
                                  8,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: theme.cardTheme.color,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha:
                                            theme.brightness == Brightness.dark
                                            ? 0.2
                                            : 0.05,
                                      ),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ],
                                  border: Border.all(
                                    color: theme.dividerColor.withValues(
                                      alpha: 0.12,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.search_rounded,
                                      color: Color(0xFFE65100),
                                      size: 22,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        lang == 'bn'
                                            ? 'রেসিপি খুঁজুন (মাছ, মাংস, মিষ্টি...)'
                                            : 'Search recipes (fish, meat, biryani...)',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: theme
                                                  .textTheme
                                                  .bodySmall
                                                  ?.color,
                                            ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFFE65100,
                                        ).withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'RECIPES',
                                        style: GoogleFonts.poppins(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: const Color(0xFFE65100),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            // 2x Daily Update Badge
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(
                                        0xFFE65100,
                                      ).withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.sync_rounded,
                                          size: 13,
                                          color: Color(0xFFE65100),
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          lang == 'bn'
                                              ? 'প্রতিদিন ২ বার নতুন ভিডিও আপডেট'
                                              : 'New recipes updated 2x daily',
                                          style: GoogleFonts.poppins(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: const Color(0xFFE65100),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Trending Section
                            _sectionTitle(
                              theme,
                              '🔥 ${AppStrings.getByLang('trendingRecipes', lang)}',
                            ),
                            _buildTrendingSection(context, vp, lang),
                            const SizedBox(height: 20),

                            // Categories Preview
                            _sectionTitle(
                              theme,
                              '📂 ${AppStrings.getByLang('categories', lang)}',
                            ),
                            SizedBox(
                              height: 120,
                              child: ListView.builder(
                                scrollDirection: Axis.horizontal,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                itemCount: vp.categories.length,
                                itemBuilder: (_, i) {
                                  final cat = vp.categories[i];
                                  return Container(
                                    width: 130,
                                    margin: const EdgeInsets.only(right: 10),
                                    child: CategoryCard(
                                      category: cat,
                                      language: lang,
                                      onTap: () => Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => CategoryVideoScreen(
                                            category: cat,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Latest Videos Header
                            _sectionTitle(
                              theme,
                              '🎬 ${AppStrings.getByLang('latestVideos', lang)}',
                            ),
                          ],
                        ),
                      ),
                      _buildLatestSliver(context, vp, lang),
                      const SliverToBoxAdapter(child: SizedBox(height: 20)),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _sectionTitle(ThemeData theme, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Text(title, style: theme.textTheme.headlineSmall),
    );
  }

  Widget _buildTrendingSection(
    BuildContext context,
    VideoProvider vp,
    String lang,
  ) {
    // The carousel shows the top 20 to keep scrolling smooth.
    final videos = vp.trendingVideos.take(20).toList();

    if (videos.isEmpty) {
      if (vp.state != LoadingState.loaded) return const ShimmerHorizontalList();
      return _emptySection(context, 'noTrendingVideos', lang);
    }

    return SizedBox(
      height: 255,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: videos.length,
        itemBuilder: (_, i) {
          final video = videos[i];
          return VideoCardHorizontal(
            video: video,
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => VideoPlayerScreen(video: video),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _emptySection(BuildContext context, String messageKey, String lang) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      child: Center(
        child: Text(
          AppStrings.getByLang(messageKey, lang),
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: Colors.grey),
        ),
      ),
    );
  }

  Widget _buildLatestSliver(
    BuildContext context,
    VideoProvider vp,
    String lang,
  ) {
    final videos = vp.allVideos;

    if (videos.isEmpty) {
      return SliverToBoxAdapter(
        child: vp.state != LoadingState.loaded
            ? const ShimmerLoading(itemCount: 4)
            : _emptySection(context, 'noLatestVideos', lang),
      );
    }

    // We have videos — display them with virtualized SliverList.
    final includeBanners = AdService.supportsAds;
    final latestContentCount = includeBanners
        ? AdService.listItemCountForVideos(videos.length)
        : videos.length;

    return SliverList(
      delegate: SliverChildBuilderDelegate((context, i) {
        // Footer: loading indicator
        if (i >= latestContentCount) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        // Banner ad slots
        if (includeBanners && AdService.isBannerIndex(i)) {
          return const TestBannerAdListItem();
        }

        final videoIndex = includeBanners
            ? AdService.videoIndexForListIndex(i)
            : i;
        final video = videos[videoIndex];
        return VideoCard(
          video: video,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => VideoPlayerScreen(video: video)),
          ),
        );
      }, childCount: latestContentCount + (vp.isLoadingMoreLatest ? 1 : 0)),
    );
  }

  Widget _errorWidget(BuildContext context, VideoProvider vp, String lang) {
    final message = vp.errorMessage.isEmpty
        ? 'Unable to load videos right now. Please try again.'
        : vp.errorMessage;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 64,
              color: Colors.grey,
            ),
            const SizedBox(height: 16),
            Text(
              'Unable to load videos',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(color: Colors.grey),
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: () => vp.refresh(),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE65100),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoriesTab extends StatelessWidget {
  const _CategoriesTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Consumer<LocalizationProvider>(
      builder: (context, locProvider, _) {
        final lang = locProvider.currentLanguage;
        return Scaffold(
          appBar: AppBar(
            title: Text(
              AppStrings.getByLang('categories', lang),
              style: theme.appBarTheme.titleTextStyle,
            ),
          ),
          body: Consumer<VideoProvider>(
            builder: (context, vp, child) {
              return Padding(
                padding: const EdgeInsets.all(16),
                child: GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 1.2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: vp.categories.length,
                  itemBuilder: (_, i) {
                    final cat = vp.categories[i];
                    return CategoryCard(
                      category: cat,
                      language: lang,
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CategoryVideoScreen(category: cat),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        );
      },
    );
  }
}
