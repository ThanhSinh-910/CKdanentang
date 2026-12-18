import '../config/app_config.dart';
import '../dependency/injection.dart';
import '../error/app_exception.dart';
import '../models/chat_ai_model.dart';
import '../utils/app_logger.dart';
import 'api_service.dart';

class ChatAIService {
  final ApiService? _apiService;

  ChatAIService({ApiService? apiService})
      : _apiService = apiService ??
            (isDependencyRegistered<ApiService>() ? getIt<ApiService>() : null);

  /// Phân tích ngân sách (VNĐ) từ câu hỏi tiếng Việt (vd: "150k", "dưới 200 nghìn", "120.000đ").
  static int? extractBudgetVnd(String query) {
    final normalized = query.toLowerCase();

    final trMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:tr|triệu|trieu)\b',
    ).firstMatch(normalized);
    if (trMatch != null) {
      final val = double.tryParse(trMatch.group(1)!.replaceAll(',', '.'));
      if (val != null && val > 0) return (val * 1000000).round();
    }

    final kMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:k|nghìn|nghin|ngàn|ngan)\b',
    ).firstMatch(normalized);
    if (kMatch != null) {
      final val = double.tryParse(kMatch.group(1)!.replaceAll(',', '.'));
      if (val != null && val > 0) return (val * 1000).round();
    }

    final dotMatch = RegExp(r'(\d{1,3}(?:[.,]\d{3})+)').firstMatch(normalized);
    if (dotMatch != null) {
      final digits = dotMatch.group(1)!.replaceAll(RegExp(r'[.,]'), '');
      final val = int.tryParse(digits);
      if (val != null && val >= 10000) return val;
    }

    final plainMatch = RegExp(r'\b(\d{5,7})\b').firstMatch(normalized);
    if (plainMatch != null) {
      return int.tryParse(plainMatch.group(1)!);
    }

    return null;
  }

  /// Phân tích số người ăn từ câu hỏi (vd: "4 người", "2 suất", "gia đình").
  static int? extractServings(String query) {
    final normalized = query.toLowerCase();
    final match = RegExp(
      r'(\d{1,2})\s*(?:người|nguoi|suất|suat|khẩu phần|khau phan|phần|phan)',
    ).firstMatch(normalized);
    if (match != null) {
      final count = int.tryParse(match.group(1)!);
      if (count != null && count >= 1 && count <= 20) return count;
    }
    if (normalized.contains('gia đình') || normalized.contains('gia dinh')) {
      return 4;
    }
    return null;
  }

  /// Nhận diện mục tiêu bữa ăn: 'giam_can', 'an_chay', 'lau_tiec', 'nhanh'.
  static String? detectDietaryGoal(String query) {
    final q = query.toLowerCase();
    if (_containsAny(q, const [
      'giảm cân',
      'giam can',
      'healthy',
      'eat clean',
      'ít dầu',
      'it dau',
      'salad',
      'ức gà',
      'uc ga',
      'calo',
    ])) {
      return 'giam_can';
    }
    if (_containsAny(q, const [
      'ăn chay',
      'an chay',
      'đồ chay',
      'do chay',
      'thuần chay',
      'thanh đạm',
    ])) {
      return 'an_chay';
    }
    if (_containsAny(q, const [
      'lẩu',
      'lau',
      'tiệc',
      'tiec',
      'cuối tuần',
      'cuoi tuan',
      'nướng',
      'nuong',
    ])) {
      return 'lau_tiec';
    }
    if (_containsAny(q, const [
      'nhanh',
      '15 phút',
      '15 phut',
      'bận rộn',
      'ban ron',
      'đơn giản',
      'don gian',
    ])) {
      return 'nhanh';
    }
    return null;
  }

  static bool _containsAny(String source, List<String> terms) =>
      terms.any(source.contains);

  /// Gửi tin nhắn chat đến máy chủ AI REST API (`/chat/chat`)
  Future<ChatAIResponse> sendMessage({
    required String message,
    String? conversationId,
    List<Map<String, dynamic>> history = const [],
  }) async {
    final api = _apiService ??
        (isDependencyRegistered<ApiService>() ? getIt<ApiService>() : null);
    if (api == null) {
      throw ServerException(
        message:
            'Chưa cấu hình backend AI (/chat/chat). Vui lòng dùng kênh Gemini AI thật.',
        statusCode: 503,
      );
    }

    try {
      final body = {
        'message': message,
        if (conversationId != null) 'conversation_id': conversationId,
        if (history.isNotEmpty) 'history': history,
      };

      if (AppConfig.enableApiLogging) {
        AppLogger.info(
          '🔍 [ChatAIService] Sending message (conversationId: $conversationId)',
        );
      }

      final response = await api.dio.post(
        '/chat/chat',
        data: body,
      );

      return ChatAIResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } catch (e) {
      if (e is AppException) rethrow;
      throw ServerException(
        message: 'Không thể kết nối máy chủ AI (/chat/chat): $e',
      );
    }
  }
}
