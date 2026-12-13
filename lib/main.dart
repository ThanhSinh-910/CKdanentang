import 'dart:async';
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb, kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'core/config/app_config.dart';
import 'core/config/firebase_bootstrap.dart';
import 'core/config/route_name.dart';
import 'core/dependency/injection.dart';
import 'core/offline/desktop_sqflite_initializer.dart';
import 'core/offline/sync_manager.dart';
import 'core/router/app_router.dart';
import 'core/router/navigation_observer.dart';
import 'core/services/accessibility_service.dart';
import 'core/services/auth/auth_service.dart';
import 'core/services/theme_service.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/app_logger.dart';
import 'core/services/navigation_state_service.dart';
import 'core/widgets/offline_status_banner.dart';

void main() async {
  // Ensure Flutter bindings are initialized
  WidgetsFlutterBinding.ensureInitialized();

  // Global error handlers to prevent silent crashes & surface logs cleanly
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppLogger.error(
      'FlutterError: ${details.exceptionAsString()}',
      details.exception,
      details.stack,
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppLogger.error('Uncaught platform error', error, stack);
    return true;
  };
  if (kReleaseMode) {
    ErrorWidget.builder = (details) => const Material(
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Đã xảy ra lỗi hiển thị. Vui lòng thử lại.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        );
  }

  // Khóa hướng dọc chỉ áp dụng trên thiết bị di động (Android / iOS)
  final isMobile = !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  if (isMobile) {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
  }

  // Khởi tạo SQLite FFI cho Desktop (Windows / Linux) trước khi mở DB cục bộ
  initDesktopSqfliteIfNeeded();

  // Initialize Firebase & Firestore Offline Persistence
  await FirebaseBootstrap.initialize();

  // Initialize dependencies
  await initDependencies();

  // Trigger background offline queue flush if device is online
  if (isDependencyRegistered<SyncManager>()) {
    unawaited(
      getIt<SyncManager>()
          .refreshPendingCount()
          .then((_) => getIt<SyncManager>().syncNow()),
    );
  }

  // Get initial route
  final navigationService = getIt<NavigationStateService>();
  final initialRoute = navigationService.getInitialRoute();

  // Log app startup
  AppLogger.info('Starting ${AppConfig.appName}...');
  AppLogger.info('Environment: ${AppConfig.environment}');
  AppLogger.info('Base URL: ${AppConfig.baseUrl}');
  AppLogger.info('Initial Route: $initialRoute');

  runApp(MyApp(initialRoute: initialRoute));
}

class MyApp extends StatefulWidget {
  final String initialRoute;

  const MyApp({
    super.key,
    required this.initialRoute,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<AuthStatus>? _authSubscription;

  @override
  void initState() {
    super.initState();
    _authSubscription = getIt<AuthService>().authStatusStream.listen((status) {
      if (status == AuthStatus.unauthenticated) {
        AppRouter.navigatorKey.currentState
            ?.pushNamedAndRemoveUntil(RouteName.login, (route) => false);
        _scaffoldMessengerKey.currentState?.showSnackBar(
          const SnackBar(
            content: Text('Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 3),
          ),
        );
      }
    });
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeListenable = isDependencyRegistered<ThemeService>()
        ? getIt<ThemeService>().themeModeNotifier
        : ValueNotifier<ThemeMode>(ThemeMode.system);

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeListenable,
      builder: (context, currentThemeMode, _) => MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        scaffoldMessengerKey: _scaffoldMessengerKey,

        // Navigation
        navigatorKey: AppRouter.navigatorKey,

        // Theme (Material 3 Light & Dark Mode)
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: currentThemeMode,

        // Routing
        initialRoute: widget.initialRoute,
        onGenerateRoute: AppRouter.onGenerateRoute,
        navigatorObservers: [AppNavigationObserver()],

        // Builder for global offline banner, large-text accessibility, Web responsive frame & error handling
        builder: (context, child) {
          final colorScheme = Theme.of(context).colorScheme;
          final content = child ?? const SizedBox.shrink();
          final rawBody = isDependencyRegistered<SyncManager>()
              ? Column(
                  children: [
                    OfflineStatusBanner(syncManager: getIt<SyncManager>()),
                    Expanded(child: content),
                  ],
                )
              : content;

          final appBody = isDependencyRegistered<AccessibilityService>()
              ? ValueListenableBuilder<bool>(
                  valueListenable:
                      getIt<AccessibilityService>().largeTextNotifier,
                  builder: (ctx, isLargeText, inner) {
                    if (!isLargeText) return inner!;
                    final mq = MediaQuery.of(ctx);
                    return MediaQuery(
                      data: mq.copyWith(
                        textScaler: const TextScaler.linear(1.18),
                      ),
                      child: inner!,
                    );
                  },
                  child: rawBody,
                )
              : rawBody;

          final isWebOrDesktop = kIsWeb ||
              defaultTargetPlatform == TargetPlatform.windows ||
              defaultTargetPlatform == TargetPlatform.macOS ||
              defaultTargetPlatform == TargetPlatform.linux;

          if (!isWebOrDesktop) {
            return appBody;
          }

          return LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth <= 640) {
                return appBody;
              }
              return ColoredBox(
                color: colorScheme.surfaceContainerLow,
                child: Center(
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 520),
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 24,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipRect(child: appBody),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
