import 'dart:typed_data';
import '../entities/ai_chat_entity.dart';

abstract interface class AiChatRepository {
  Future<AiReplyEntity> sendMessage({
    required String message,
    String? sessionId,
    List<AiChatHistoryEntity> history = const [],
    Uint8List? imageBytes,
    String? imageMimeType,
    String? marketId,
    String? marketName,
    List<String> cartItems = const [],
    AiDietaryProfile? dietaryProfile,
    bool allowOfflineFallback = false,
  });

  Stream<AiStreamEventEntity> sendMessageStream({
    required String message,
    String? sessionId,
    List<AiChatHistoryEntity> history = const [],
    Uint8List? imageBytes,
    String? imageMimeType,
    String? marketId,
    String? marketName,
    List<String> cartItems = const [],
    AiDietaryProfile? dietaryProfile,
    bool allowOfflineFallback = false,
  });

  Future<List<AiChatHistoryEntity>> getCachedHistory();

  Future<List<AiChatSessionSummary>> listSessions();

  Future<List<AiChatHistoryEntity>> loadSessionMessages(String sessionId);

  Future<void> clearSessionCache();
}
