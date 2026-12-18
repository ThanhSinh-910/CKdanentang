import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/app_config.dart';
import '../utils/app_logger.dart';

/// Service để lưu trữ dữ liệu cục bộ (dữ liệu nhạy cảm dùng FlutterSecureStorage, cấu hình dùng SharedPreferences)
class LocalStorageService {
  static LocalStorageService? _instance;
  static SharedPreferences? _prefs;
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
    mOptions: MacOsOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  // Private constructor
  LocalStorageService._();

  /// Get singleton instance
  factory LocalStorageService() {
    _instance ??= LocalStorageService._();
    return _instance!;
  }

  /// Initialize SharedPreferences - Phải gọi trước khi sử dụng
  static Future<LocalStorageService> getInstance() async {
    if (_prefs == null) {
      _instance ??= LocalStorageService._();
      _prefs = await SharedPreferences.getInstance();
      AppLogger.info('LocalStorageService initialized');
    }
    return _instance!;
  }

  /// Đảm bảo _prefs đã được khởi tạo
  SharedPreferences get prefs {
    if (_prefs == null) {
      throw StateError(
        'LocalStorageService chưa được khởi tạo. Vui lòng gọi LocalStorageService.getInstance() trước.',
      );
    }
    return _prefs!;
  }

  // ==================== Token Management (Encrypted + Fallback) ====================

  Future<bool> _writeSecureWithFallback(String key, String value) async {
    try {
      await _secureStorage.write(key: key, value: value);
      await prefs.remove(key);
      return true;
    } catch (e) {
      AppLogger.warning(
        'Secure storage write unavailable for $key, falling back to SharedPreferences: $e',
      );
      try {
        return await prefs.setString(key, value);
      } catch (fallbackErr) {
        AppLogger.error('Error saving $key', fallbackErr);
        return false;
      }
    }
  }

  Future<String?> _readSecureWithFallback(String key) async {
    var secureAvailable = true;
    try {
      final secureValue = await _secureStorage.read(key: key);
      if (secureValue != null) return secureValue;
    } catch (e) {
      secureAvailable = false;
      AppLogger.warning(
        'Secure storage read unavailable for $key, reading SharedPreferences: $e',
      );
    }

    try {
      final legacyValue = prefs.getString(key);
      if (legacyValue != null && secureAvailable) {
        try {
          await _secureStorage.write(key: key, value: legacyValue);
          await prefs.remove(key);
        } catch (_) {}
      }
      return legacyValue;
    } catch (e) {
      AppLogger.error('Error getting $key', e);
      return null;
    }
  }

  Future<bool> _deleteSecureAndPrefs(String key) async {
    try {
      await _secureStorage.delete(key: key);
    } catch (e) {
      AppLogger.warning('Secure storage delete skipped for $key: $e');
    }
    try {
      await prefs.remove(key);
      return true;
    } catch (e) {
      AppLogger.error('Error removing $key', e);
      return false;
    }
  }

  /// Save authentication token securely
  Future<bool> saveToken(String token) =>
      _writeSecureWithFallback(AppConfig.tokenKey, token);

  /// Get authentication token (migrates legacy plaintext entry if present)
  Future<String?> getToken() => _readSecureWithFallback(AppConfig.tokenKey);

  /// Remove authentication token
  Future<bool> removeToken() => _deleteSecureAndPrefs(AppConfig.tokenKey);

  /// Save refresh token securely
  Future<bool> saveRefreshToken(String refreshToken) =>
      _writeSecureWithFallback(AppConfig.refreshTokenKey, refreshToken);

  /// Get refresh token (migrates legacy plaintext entry if present)
  Future<String?> getRefreshToken() =>
      _readSecureWithFallback(AppConfig.refreshTokenKey);

  /// Remove refresh token
  Future<bool> removeRefreshToken() =>
      _deleteSecureAndPrefs(AppConfig.refreshTokenKey);

  // ==================== Shop Status Management ====================

  /// Save shop status by ID (survives logout)
  Future<bool> saveShopStatus(String stallId, String status) async {
    try {
      return await prefs.setString('shop_status_$stallId', status);
    } catch (e) {
      AppLogger.error('Error saving shop status', e);
      return false;
    }
  }

  /// Get shop status by ID
  String? getShopStatus(String stallId) {
    try {
      return prefs.getString('shop_status_$stallId');
    } catch (e) {
      AppLogger.error('Error getting shop status', e);
      return null;
    }
  }

  // ==================== User Data Management (Encrypted) ====================

  /// Save user data securely
  Future<bool> saveUserData(Map<String, dynamic> userData) async {
    try {
      final jsonString = jsonEncode(userData);
      return await _writeSecureWithFallback(AppConfig.userKey, jsonString);
    } catch (e) {
      AppLogger.error('Error encoding user data', e);
      return false;
    }
  }

  /// Get user data (migrates legacy plaintext entry if present)
  Future<Map<String, dynamic>?> getUserData() async {
    try {
      final rawJson = await _readSecureWithFallback(AppConfig.userKey);
      if (rawJson == null || rawJson.isEmpty) return null;
      return jsonDecode(rawJson) as Map<String, dynamic>;
    } catch (e) {
      AppLogger.error('Error getting user data', e);
      return null;
    }
  }

  /// Remove user data
  Future<bool> removeUserData() => _deleteSecureAndPrefs(AppConfig.userKey);

  // ==================== Gemini AI & Proxy Settings ====================

  static const String _geminiApiKeyStorageKey = 'dngo_gemini_api_key';
  static const String _aiProxyUrlStorageKey = 'dngo_ai_proxy_url';
  static const String _aiModelStorageKey = 'dngo_ai_model';
  static const String _dietaryProfileStorageKey = 'dngo_dietary_profile';

  /// Lưu khóa Gemini AI Studio cá nhân (miễn phí, tùy chọn)
  Future<bool> saveGeminiApiKey(String key) =>
      _writeSecureWithFallback(_geminiApiKeyStorageKey, key.trim());

  /// Đọc khóa Gemini AI Studio đã lưu
  Future<String?> getGeminiApiKey() =>
      _readSecureWithFallback(_geminiApiKeyStorageKey);

  /// Xóa khóa Gemini AI Studio đã lưu
  Future<bool> removeGeminiApiKey() =>
      _deleteSecureAndPrefs(_geminiApiKeyStorageKey);

  /// Lưu URL AI Proxy (Cloudflare Worker / Cloud Functions)
  Future<bool> saveAiProxyUrl(String url) =>
      setString(_aiProxyUrlStorageKey, url.trim());

  /// Đọc URL AI Proxy đã lưu
  String? getAiProxyUrl() {
    try {
      final raw = prefs.getString(_aiProxyUrlStorageKey)?.trim();
      return (raw != null && raw.isNotEmpty) ? raw : null;
    } catch (_) {
      return null;
    }
  }

  /// Xóa URL AI Proxy đã lưu
  Future<bool> removeAiProxyUrl() => remove(_aiProxyUrlStorageKey);

  /// Lưu tên model Gemini ưa thích
  Future<bool> saveAiModel(String model) =>
      setString(_aiModelStorageKey, model.trim());

  /// Đọc tên model Gemini đã lưu
  String? getAiModel() {
    try {
      final raw = prefs.getString(_aiModelStorageKey)?.trim();
      return (raw != null && raw.isNotEmpty) ? raw : null;
    } catch (_) {
      return null;
    }
  }

  /// Xóa cấu hình model Gemini đã lưu
  Future<bool> removeAiModel() => remove(_aiModelStorageKey);

  /// Lưu hồ sơ khẩu vị & dị ứng cho Bếp AI
  Future<bool> saveDietaryProfile(Map<String, dynamic> profile) =>
      setObject(_dietaryProfileStorageKey, profile);

  /// Đọc hồ sơ khẩu vị & dị ứng đã lưu
  Map<String, dynamic>? getDietaryProfile() {
    try {
      return getObject(_dietaryProfileStorageKey);
    } catch (_) {
      return null;
    }
  }

  /// Xóa hồ sơ khẩu vị & dị ứng
  Future<bool> removeDietaryProfile() => remove(_dietaryProfileStorageKey);

  // ==================== Generic Storage Methods ====================

  /// Save string value
  Future<bool> setString(String key, String value) async {
    try {
      return await prefs.setString(key, value);
    } catch (e) {
      AppLogger.error('Error saving string: $key', e);
      return false;
    }
  }

  /// Get string value
  String? getString(String key, {String? defaultValue}) {
    try {
      return prefs.getString(key) ?? defaultValue;
    } catch (e) {
      AppLogger.error('Error getting string: $key', e);
      return defaultValue;
    }
  }

  /// Save int value
  Future<bool> setInt(String key, int value) async {
    try {
      return await prefs.setInt(key, value);
    } catch (e) {
      AppLogger.error('Error saving int: $key', e);
      return false;
    }
  }

  /// Get int value
  int? getInt(String key, {int? defaultValue}) {
    try {
      return prefs.getInt(key) ?? defaultValue;
    } catch (e) {
      AppLogger.error('Error getting int: $key', e);
      return defaultValue;
    }
  }

  /// Save bool value
  Future<bool> setBool(String key, bool value) async {
    try {
      return await prefs.setBool(key, value);
    } catch (e) {
      AppLogger.error('Error saving bool: $key', e);
      return false;
    }
  }

  /// Get bool value
  bool? getBool(String key, {bool? defaultValue}) {
    try {
      return prefs.getBool(key) ?? defaultValue;
    } catch (e) {
      AppLogger.error('Error getting bool: $key', e);
      return defaultValue;
    }
  }

  /// Save double value
  Future<bool> setDouble(String key, double value) async {
    try {
      return await prefs.setDouble(key, value);
    } catch (e) {
      AppLogger.error('Error saving double: $key', e);
      return false;
    }
  }

  /// Get double value
  double? getDouble(String key, {double? defaultValue}) {
    try {
      return prefs.getDouble(key) ?? defaultValue;
    } catch (e) {
      AppLogger.error('Error getting double: $key', e);
      return defaultValue;
    }
  }

  /// Save list of strings
  Future<bool> setStringList(String key, List<String> value) async {
    try {
      return await prefs.setStringList(key, value);
    } catch (e) {
      AppLogger.error('Error saving string list: $key', e);
      return false;
    }
  }

  /// Get list of strings
  List<String>? getStringList(String key) {
    try {
      return prefs.getStringList(key);
    } catch (e) {
      AppLogger.error('Error getting string list: $key', e);
      return null;
    }
  }

  /// Save object as JSON
  Future<bool> setObject(String key, Map<String, dynamic> value) async {
    try {
      final jsonString = jsonEncode(value);
      return await prefs.setString(key, jsonString);
    } catch (e) {
      AppLogger.error('Error saving object: $key', e);
      return false;
    }
  }

  /// Get object from JSON
  Map<String, dynamic>? getObject(String key) {
    try {
      final jsonString = prefs.getString(key);
      if (jsonString != null) {
        return jsonDecode(jsonString) as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      AppLogger.error('Error getting object: $key', e);
      return null;
    }
  }

  /// Check if key exists
  bool containsKey(String key) {
    return prefs.containsKey(key);
  }

  /// Remove a key
  Future<bool> remove(String key) async {
    try {
      return await prefs.remove(key);
    } catch (e) {
      AppLogger.error('Error removing key: $key', e);
      return false;
    }
  }

  /// Clear all data
  Future<bool> clear() async {
    for (final key in const [
      AppConfig.tokenKey,
      AppConfig.refreshTokenKey,
      AppConfig.userKey,
    ]) {
      try {
        await _secureStorage.delete(key: key);
      } catch (_) {}
    }
    try {
      await _secureStorage.deleteAll();
    } catch (_) {}
    try {
      return await prefs.clear();
    } catch (e) {
      AppLogger.error('Error clearing storage', e);
      return false;
    }
  }

  /// Get all keys
  Set<String> getAllKeys() {
    return prefs.getKeys();
  }
}
