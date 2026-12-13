import '../entities/ai_chat_entity.dart';

abstract interface class AiChatRepository {
  Future<AiReplyEntity> sendMessage({
    required String message,
    String? sessionId,
    List<AiChatHistoryEntity> history = const [],
  });

  Stream<AiStreamEventEntity> sendMessageStream({
    required String message,
    String? sessionId,
    List<AiChatHistoryEntity> history = const [],
  });

  Future<List<AiChatHistoryEntity>> getCachedHistory();
}
