import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../config/app_config.dart';
import '../../config/firebase_bootstrap.dart';
import '../../dependency/injection.dart';
import '../../error/app_exception.dart';
import '../../models/user_model.dart';
import '../../utils/app_logger.dart';
import '../api_service.dart';
import '../local_storage_service.dart';
import '../realtime_notification_service.dart';
import 'auth_response.dart';

enum AuthStatus { authenticated, unauthenticated }

/// Service xử lý authentication với API (không phụ thuộc UI/BuildContext)
class AuthService {
  final ApiService _apiService;
  final LocalStorageService _localStorage;
  final StreamController<AuthStatus> _authStatusController =
      StreamController<AuthStatus>.broadcast();

  Stream<AuthStatus> get authStatusStream => _authStatusController.stream;

  AuthService({
    ApiService? apiService,
    LocalStorageService? localStorage,
  })  : _apiService = apiService ?? getIt<ApiService>(),
        _localStorage = localStorage ?? getIt<LocalStorageService>();

  /// Đăng ký tài khoản mới
  Future<AuthResponse> register({
    required String username,
    required String password,
    required String fullName,
    String role = 'nguoi_mua',
    String gioiTinh = 'M',
    String sdt = '0123456789',
    String diaChi = 'Chưa cập nhật',
  }) async {
    if (AppConfig.enableApiLogging) {
      AppLogger.info('📝 [AUTH] Đang đăng ký tài khoản ($username, role: $role)');
    }

    try {
      final response = await _apiService.dio.post(
        '/auth${AppConfig.authRegisterEndpoint}',
        data: {
          'ten_dang_nhap': username,
          'mat_khau': password,
          'ten_nguoi_dung': fullName,
          'role': role,
          'gioi_tinh': gioiTinh,
          'sdt': sdt,
          'dia_chi': diaChi,
        },
      );

      final authResponse = AuthResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );

      if (AppConfig.enableApiLogging) {
        AppLogger.info('✅ [AUTH] Đăng ký thành công: ${authResponse.data.tenDangNhap}');
      }

      await _saveAuthData(authResponse);
      _authStatusController.add(AuthStatus.authenticated);

      return authResponse;
    } on DioException catch (e) {
      throw _mapDioException(e, isLogin: false);
    } on FormatException catch (e) {
      AppLogger.error('📝 [AUTH] Lỗi parse JSON: ${e.message}');
      throw ParseException(message: 'Lỗi định dạng dữ liệu: ${e.message}');
    } catch (e) {
      if (e is AppException) rethrow;
      AppLogger.error('💥 [AUTH] Lỗi không xác định: $e');
      throw AppException(message: 'Đã có lỗi xảy ra: $e');
    }
  }

  /// Đăng nhập với username và password
  Future<AuthResponse> login({
    required String username,
    required String password,
  }) async {
    if (AppConfig.enableApiLogging) {
      AppLogger.info('🔐 [AUTH] Đang đăng nhập hệ thống DNGO ($username)');
    }

    try {
      final response = await _apiService.dio.post(
        '/auth${AppConfig.authLoginEndpoint}',
        data: {
          'ten_dang_nhap': username,
          'mat_khau': password,
        },
      );

      final authResponse = AuthResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );

      if (AppConfig.enableApiLogging) {
        AppLogger.info('✅ [AUTH] Đăng nhập thành công: ${authResponse.data.tenDangNhap}');
      }

      await _saveAuthData(authResponse);
      await _fetchAndSaveBuyerId();
      _authStatusController.add(AuthStatus.authenticated);

      return authResponse;
    } on DioException catch (e) {
      throw _mapDioException(e, isLogin: true);
    } on FormatException catch (e) {
      AppLogger.error('📝 [AUTH] Lỗi parse JSON: ${e.message}');
      throw ParseException(message: 'Lỗi định dạng dữ liệu: ${e.message}');
    } catch (e) {
      if (e is AppException) rethrow;
      AppLogger.error('💥 [AUTH] Lỗi không xác định: $e');
      throw AppException(message: 'Đã có lỗi xảy ra: $e');
    }
  }

  AppException _mapDioException(DioException e, {required bool isLogin}) {
    final statusCode = e.response?.statusCode;
    if (statusCode == 401 || statusCode == 403) {
      return UnauthorizedException(message: 'Sai tên đăng nhập hoặc mật khẩu!');
    }
    if (!isLogin && statusCode == 409) {
      return ConflictException(message: 'Tên đăng nhập đã tồn tại!');
    }
    if (!isLogin && statusCode == 400) {
      return ValidationException(message: 'Thông tin đăng ký không hợp lệ!');
    }
    if (statusCode != null && statusCode >= 500) {
      return ServerException(
        message: 'Lỗi server - Vui lòng thử lại sau',
        statusCode: statusCode,
      );
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return NetworkException(message: 'Timeout - Vui lòng thử lại');
    }
    if (e.type == DioExceptionType.connectionError) {
      return NetworkException(message: 'Lỗi kết nối: ${e.message}');
    }
    return ServerException(
      message: isLogin
          ? 'Lỗi đăng nhập (${statusCode ?? 'unknown'})'
          : 'Lỗi đăng ký (${statusCode ?? 'unknown'})',
      statusCode: statusCode,
    );
  }

  /// Lưu thông tin authentication vào local storage (đã mã hóa)
  Future<void> _saveAuthData(AuthResponse authResponse) async {
    await _localStorage.saveToken(authResponse.token);
    await _localStorage.saveUserData(authResponse.data.toJson());
    await _localStorage.setBool('is_logged_in', true);
    await _localStorage.setString(
      'login_time',
      DateTime.now().toIso8601String(),
    );
  }

  Future<void> _fetchAndSaveBuyerId() async {
    try {
      final response = await _apiService.dio.get('/auth${AppConfig.authMeEndpoint}');
      final data = response.data;
      if (data is Map<String, dynamic>) {
        final buyerId = data['data']?['buyer_id'] as String?;
        if (buyerId != null && buyerId.isNotEmpty) {
          await _localStorage.setString('buyer_id', buyerId);
        }
      }
    } catch (e) {
      if (AppConfig.enableApiLogging) {
        AppLogger.warning('⚠️ [AUTH] Could not fetch buyer_id from /auth/me: $e');
      }
    }
  }

  /// Lấy token đã lưu
  Future<String?> getToken() async {
    return _localStorage.getToken();
  }

  /// Lấy user data đã lưu dạng model
  Future<UserData?> getUserData() async {
    final userDataMap = await _localStorage.getUserData();
    if (userDataMap == null) return null;

    try {
      return UserData.fromJson(userDataMap);
    } catch (e) {
      return null;
    }
  }

  /// Lấy user data dạng Map thô
  Future<Map<String, dynamic>?> getRawUserData() async {
    return _localStorage.getUserData();
  }

  /// Kiểm tra tài khoản đã được phê duyệt hay chưa
  Future<bool> isUserApproved() async {
    final saved = _localStorage.getBool('user_approved');
    if (saved != null) return saved;
    final userData = await _localStorage.getUserData();
    final approvedRaw = userData?['approved'];
    if (approvedRaw is bool) return approvedRaw;
    return true;
  }

  /// Lấy vai trò người dùng đã chuẩn hóa ('nguoi_mua', 'nguoi_ban', 'quan_ly_cho')
  Future<String?> getUserRole() async {
    try {
      final userData = await _localStorage.getUserData();
      if (userData == null) return null;

      final dynamic rawRole =
          userData['vai_tro'] ?? userData['role'] ?? userData['user_type'];
      if (rawRole == null) return null;

      final roleStr = rawRole.toString().toLowerCase().trim();
      if (roleStr == 'nguoi_ban' || roleStr == 'seller' || roleStr == 'seller_role') {
        return 'nguoi_ban';
      }
      if (roleStr == 'nguoi_mua' ||
          roleStr == 'buyer' ||
          roleStr == 'buyer_role' ||
          roleStr == 'khach_hang') {
        return 'nguoi_mua';
      }
      if (roleStr == 'quan_ly_cho' || roleStr == 'admin' || roleStr == 'manager') {
        return 'quan_ly_cho';
      }
      return roleStr.isEmpty ? null : roleStr;
    } catch (e) {
      AppLogger.error('❌ [AUTH] Lỗi lấy vai trò: $e');
      return null;
    }
  }

  /// Lấy Buyer ID (ưu tiên buyer_id từ /auth/me)
  Future<String?> getBuyerId() async {
    try {
      final savedBuyerId = _localStorage.getString('buyer_id');
      if (savedBuyerId != null && savedBuyerId.isNotEmpty) {
        return savedBuyerId;
      }

      final token = await getToken();
      if (token != null) {
        await _fetchAndSaveBuyerId();
        final fetched = _localStorage.getString('buyer_id');
        if (fetched != null && fetched.isNotEmpty) return fetched;
      }

      final userData = await _localStorage.getUserData();
      if (userData != null) {
        return (userData['buyer_id'] ??
                userData['user_id'] ??
                userData['ma_nguoi_dung'] ??
                userData['ma_nguoi_mua'] ??
                userData['sub'])
            ?.toString();
      }
      return null;
    } catch (e) {
      AppLogger.error('❌ [AUTH] Lỗi lấy Buyer ID: $e');
      return null;
    }
  }

  /// Kiểm tra trạng thái đăng nhập
  Future<bool> isLoggedIn() async {
    final isLoggedIn = _localStorage.getBool('is_logged_in');
    final token = await getToken();
    return (isLoggedIn ?? false) && token != null;
  }

  /// Kiểm tra token có hết hạn không
  Future<bool> isTokenExpired() async {
    final loginTimeString = _localStorage.getString('login_time');
    if (loginTimeString == null) return true;

    try {
      final loginTime = DateTime.parse(loginTimeString);
      final difference = DateTime.now().difference(loginTime);
      const tokenDuration = Duration(days: 7);
      return difference > tokenDuration;
    } catch (e) {
      return true;
    }
  }

  /// Kiểm tra và tự động logout nếu token hết hạn
  Future<bool> checkAndHandleTokenExpiration() async {
    final isExpired = await isTokenExpired();
    if (isExpired) {
      await logout();
      return true;
    }
    return false;
  }

  /// Lấy thông tin user hiện tại (ưu tiên Firebase Auth + Firestore khi đã khởi tạo)
  Future<UserModel> getCurrentUser() async {
    if (FirebaseBootstrap.isInitialized) {
      final fbUser = FirebaseAuth.instance.currentUser;
      if (fbUser != null) {
        try {
          final doc = await FirebaseFirestore.instance
              .collection('users')
              .doc(fbUser.uid)
              .get();
          final data = doc.data();
          final model = UserModel(
            maNguoiDung: fbUser.uid,
            tenDangNhap:
                (data?['username'] ?? fbUser.email ?? fbUser.uid).toString(),
            tenNguoiDung: (data?['fullName'] ??
                    fbUser.displayName ??
                    fbUser.email ??
                    'Người dùng')
                .toString(),
            vaiTro: (data?['role'] ?? 'nguoi_mua').toString(),
            gioiTinh: data?['gender']?.toString(),
            sdt: data?['phone']?.toString(),
            diaChi: data?['address']?.toString(),
          );
          final isApproved = data?['approved'] is bool
              ? data!['approved'] as bool
              : true;
          await _localStorage.setBool('user_approved', isApproved);
          await _localStorage.saveUserData({
            ...model.toJson(),
            'sub': model.maNguoiDung,
            'buyer_id': model.maNguoiDung,
            'role': model.vaiTro,
            'approved': isApproved,
          });
          return model;
        } catch (e) {
          final cached = await getUserData();
          if (cached != null) {
            return UserModel(
              maNguoiDung: cached.maNguoiDung,
              tenDangNhap: cached.tenDangNhap,
              tenNguoiDung: cached.tenNguoiDung ?? cached.tenDangNhap,
              vaiTro: cached.vaiTro,
            );
          }
          throw ServerException(message: 'Không thể tải hồ sơ Firebase: $e');
        }
      }
    }

    final token = await getToken();
    if (token == null) {
      throw UnauthorizedException(message: 'Token không tồn tại');
    }

    try {
      final response = await _apiService.dio.get('/auth${AppConfig.authMeEndpoint}');
      final jsonData = response.data as Map<String, dynamic>;
      final userData = jsonData['data'] ?? jsonData;
      return UserModel.fromJson(userData as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        throw UnauthorizedException(message: 'Token hết hạn hoặc không hợp lệ');
      }
      throw ServerException(
        message: 'Lỗi server: ${e.response?.statusCode}',
        statusCode: e.response?.statusCode,
      );
    }
  }

  /// Đăng xuất - sign out Firebase (nếu bật) hoặc gọi API /auth/logout và xóa toàn bộ dữ liệu authentication
  Future<void> logout() async {
    if (AppConfig.enableApiLogging) {
      AppLogger.info('🚪 [AUTH] Đang đăng xuất...');
    }

    try {
      if (isDependencyRegistered<RealtimeNotificationService>()) {
        getIt<RealtimeNotificationService>().stopListening();
      }
      if (FirebaseBootstrap.isInitialized) {
        await FirebaseAuth.instance.signOut();
      } else {
        final token = await getToken();
        if (token != null && token.isNotEmpty) {
          await _apiService.dio.post('/auth${AppConfig.authLogoutEndpoint}');
        }
      }
    } catch (e) {
      if (AppConfig.enableApiLogging) {
        AppLogger.warning('⚠️ [AUTH] Logout API failed (ignored): $e');
      }
    } finally {
      await _localStorage.removeToken();
      await _localStorage.removeRefreshToken();
      await _localStorage.removeUserData();
      await _localStorage.remove('is_logged_in');
      await _localStorage.remove('login_time');
      await _localStorage.remove('buyer_id');
      await _localStorage.remove('user_approved');
    }

    if (AppConfig.enableApiLogging) {
      AppLogger.info('✅ [AUTH] Đã đăng xuất thành công');
    }
  }

  /// Xử lý lỗi Unauthorized (401) - Chỉ dọn session và phát sự kiện cho UI root
  Future<void> handleUnauthorized() async {
    AppLogger.error('🚨 [AUTH] Unauthorized access detected. Logging out...');
    await logout();
    _authStatusController.add(AuthStatus.unauthenticated);
  }

  /// Kiểm tra xem hiện có phiên Firebase Auth đang hoạt động hay không
  bool get hasActiveFirebaseSession {
    if (!FirebaseBootstrap.isInitialized) return false;
    try {
      return FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  /// Lắng nghe thay đổi hồ sơ người dùng hiện tại realtime trên Firestore (`users/{uid}`)
  Stream<Map<String, dynamic>?> watchCurrentUserProfile() {
    if (!FirebaseBootstrap.isInitialized) {
      return const Stream.empty();
    }
    final fbUser = FirebaseAuth.instance.currentUser;
    if (fbUser == null) {
      return const Stream.empty();
    }
    return FirebaseFirestore.instance
        .collection('users')
        .doc(fbUser.uid)
        .snapshots()
        .map((doc) => doc.exists ? doc.data() : null);
  }

  /// Lấy nhanh dữ liệu hồ sơ người dùng hiện tại trực tiếp từ Firestore (`users/{uid}`)
  Future<Map<String, dynamic>?> fetchCurrentUserProfileNow() async {
    if (!FirebaseBootstrap.isInitialized) return null;
    final fbUser = FirebaseAuth.instance.currentUser;
    if (fbUser == null) return null;
    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(fbUser.uid)
        .get();
    return doc.exists ? doc.data() : null;
  }

  /// Dispose stream controller
  void dispose() {
    _authStatusController.close();
  }
}
