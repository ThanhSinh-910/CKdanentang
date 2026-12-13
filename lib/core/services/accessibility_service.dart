import 'package:flutter/foundation.dart';
import 'local_storage_service.dart';

/// Quản lý chế độ trợ năng (Chữ to dễ đọc) lưu cục bộ theo thiết bị.
class AccessibilityService {
  static const String _largeTextKey = 'dngo_large_text_mode';

  final LocalStorageService _localStorage;
  final ValueNotifier<bool> largeTextNotifier;

  AccessibilityService({required LocalStorageService localStorage})
      : _localStorage = localStorage,
        largeTextNotifier = ValueNotifier<bool>(
          localStorage.getBool(_largeTextKey, defaultValue: false) ?? false,
        );

  bool get isLargeTextEnabled => largeTextNotifier.value;

  double get textScaleFactor => largeTextNotifier.value ? 1.18 : 1.0;

  Future<void> setLargeTextEnabled(bool enabled) async {
    largeTextNotifier.value = enabled;
    await _localStorage.setBool(_largeTextKey, enabled);
  }
}
