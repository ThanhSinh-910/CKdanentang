import 'package:dngo/core/dependency/injection.dart';
import 'package:dngo/core/services/local_storage_service.dart';
import 'package:dngo/core/services/theme_service.dart';
import 'package:dngo/core/theme/app_theme.dart';
import 'package:dngo/core/widgets/shared_bottom_navigation.dart';
import 'package:dngo/core/widgets/theme_mode_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() async {
    await clearDependencies();
  });

  group('ThemeService & Material 3 Dark Mode', () {
    test('mặc định ThemeMode.system và lưu bền vững Light / Dark Mode', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.getInstance();
      await storage.prefs.clear();
      final service = ThemeService(localStorage: storage);

      expect(service.currentMode, ThemeMode.system);
      expect(ThemeService.labelForMode(service.currentMode), 'Theo hệ thống');

      await service.setThemeMode(ThemeMode.dark);
      expect(service.currentMode, ThemeMode.dark);
      expect(service.isDarkMode, isTrue);

      final reloaded = ThemeService(localStorage: storage);
      expect(reloaded.currentMode, ThemeMode.dark);

      await reloaded.toggleDarkMode(Brightness.dark);
      expect(reloaded.currentMode, ThemeMode.light);
    });

    testWidgets('ThemeModeToggleTile và SharedBottomNavigation render chuẩn ở cả Light & Dark Mode',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = await LocalStorageService.getInstance();
      await storage.prefs.clear();
      final themeService = ThemeService(localStorage: storage);
      getIt.registerSingleton<ThemeService>(themeService);

      await tester.pumpWidget(
        ValueListenableBuilder<ThemeMode>(
          valueListenable: themeService.themeModeNotifier,
          builder: (_, mode, __) => MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: mode,
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: ThemeModeToggleTile(),
              ),
              bottomNavigationBar: SharedBottomNavigation(currentIndex: 0),
            ),
          ),
        ),
      );

      expect(find.text('Giao diện tối (Dark Mode)'), findsOneWidget);
      expect(find.textContaining('Theo hệ thống'), findsOneWidget);

      await themeService.setThemeMode(ThemeMode.dark);
      await tester.pumpAndSettle();

      expect(find.textContaining('Tối'), findsOneWidget);
      final materialContext = tester.element(find.byType(ThemeModeToggleTile));
      expect(Theme.of(materialContext).brightness, Brightness.dark);
      expect(Theme.of(materialContext).useMaterial3, isTrue);
    });
  });
}
