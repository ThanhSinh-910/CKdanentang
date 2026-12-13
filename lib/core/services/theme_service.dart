import 'package:flutter/material.dart';
import 'local_storage_service.dart';

/// Quản lý chế độ giao diện (Sáng / Tối / Theo hệ thống) lưu cục bộ theo thiết bị.
class ThemeService {
  static const String _themeModeKey = 'dngo_theme_mode';

  final LocalStorageService _localStorage;
  final ValueNotifier<ThemeMode> themeModeNotifier;

  ThemeService({required LocalStorageService localStorage})
      : _localStorage = localStorage,
        themeModeNotifier = ValueNotifier<ThemeMode>(
          _decodeThemeMode(localStorage.getString(_themeModeKey)),
        );

  ThemeMode get currentMode => themeModeNotifier.value;

  bool get isDarkMode => themeModeNotifier.value == ThemeMode.dark;

  String get modeLabel => labelForMode(themeModeNotifier.value);

  static String labelForMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Sáng';
      case ThemeMode.dark:
        return 'Tối';
      case ThemeMode.system:
        return 'Theo hệ thống';
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeModeNotifier.value = mode;
    await _localStorage.setString(_themeModeKey, _encodeThemeMode(mode));
  }

  Future<void> toggleDarkMode([Brightness? platformBrightness]) async {
    final currentlyDark = switch (themeModeNotifier.value) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => platformBrightness == Brightness.dark,
    };
    await setThemeMode(currentlyDark ? ThemeMode.light : ThemeMode.dark);
  }

  static ThemeMode _decodeThemeMode(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  static String _encodeThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }
}
