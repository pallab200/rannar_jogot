import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'providers/admin_auth_provider.dart';
import 'providers/video_provider.dart';
import 'providers/favorites_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/localization_provider.dart';
import 'services/ad_service.dart';
import 'services/connectivity_service.dart';
import 'services/firebase_bootstrap.dart';
import 'services/remote_content_sync.dart';
import 'screens/splash_screen.dart';
import 'utils/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Never throws: without a Firebase config the app runs as before.
  await FirebaseBootstrap.initialize();
  try {
    await AdService.initialize();
  } catch (e) {
    debugPrint('AdService initialization failed: $e');
  }
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  final connectivityService = ConnectivityService();
  await connectivityService.initialize();

  runApp(RannarJogotApp(connectivityService: connectivityService));
}

class RannarJogotApp extends StatelessWidget {
  const RannarJogotApp({super.key, this.connectivityService});

  final ConnectivityService? connectivityService;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ConnectivityService>(
          create: (_) => connectivityService ?? ConnectivityService(),
        ),
        ChangeNotifierProvider(
          create: (context) => VideoProvider(
            connectivityService: context.read<ConnectivityService>(),
          ),
        ),
        ChangeNotifierProvider(create: (_) => FavoritesProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => LocalizationProvider()),
        ChangeNotifierProvider(create: (_) => AdminAuthProvider()),
        // Feeds Firestore categories and admin video changes into
        // VideoProvider. A no-op when Firebase isn't configured.
        Provider<RemoteContentSync>(
          lazy: false,
          create: (context) =>
              RemoteContentSync(videoProvider: context.read<VideoProvider>())
                ..start(),
          dispose: (_, sync) => sync.dispose(),
        ),
      ],
      child: Consumer<ThemeProvider>(
        builder: (_, themeProvider, _) {
          return MaterialApp(
            title: 'Rannar Jogot',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            home: const SplashScreen(),
          );
        },
      ),
    );
  }
}
