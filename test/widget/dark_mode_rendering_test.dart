import 'package:dngo/core/dependency/injection.dart';
import 'package:dngo/core/services/local_storage_service.dart';
import 'package:dngo/core/services/theme_service.dart';
import 'package:dngo/core/theme/app_colors.dart';
import 'package:dngo/core/theme/app_theme.dart';
import 'package:dngo/core/widgets/theme_mode_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await clearDependencies();
    final localStorage = await LocalStorageService.getInstance();
    await localStorage.prefs.clear();
    getIt.registerSingleton<LocalStorageService>(localStorage);
    getIt.registerSingleton<ThemeService>(
      ThemeService(localStorage: localStorage),
    );
  });

  tearDown(() async {
    await clearDependencies();
  });

  group('Figma DNGO Dark Mode & Theme Verification', () {
    test('lightTheme and darkTheme match Figma emerald and Material 3 tokens', () {
      final light = AppTheme.lightTheme;
      final dark = AppTheme.darkTheme;

      expect(light.useMaterial3, isTrue);
      expect(light.brightness, Brightness.light);
      expect(light.colorScheme.primary, AppColors.primaryLight);
      expect(light.scaffoldBackgroundColor, AppColors.backgroundLight);

      expect(dark.useMaterial3, isTrue);
      expect(dark.brightness, Brightness.dark);
      expect(dark.colorScheme.primary, AppColors.primaryDark);
      expect(dark.scaffoldBackgroundColor, AppColors.backgroundDark);
      expect(dark.cardTheme.color, AppColors.cardDark);
    });

    testWidgets('ThemeModeToggleTile & DngoThemeX tokens adapt cleanly in dark mode', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  Container(
                    color: context.cardBg,
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      'Dark Card',
                      style: TextStyle(color: context.inkPrimary),
                    ),
                  ),
                  Container(
                    color: context.mintPillBg,
                    padding: const EdgeInsets.all(8),
                    child: const Text('Mint Pill'),
                  ),
                  const ThemeModeToggleTile(),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      expect(find.text('Dark Card'), findsOneWidget);
      expect(find.byType(ThemeModeToggleTile), findsOneWidget);

      await getIt<ThemeService>().setThemeMode(ThemeMode.dark);
      expect(getIt<ThemeService>().currentMode, ThemeMode.dark);
    });
  });
}
