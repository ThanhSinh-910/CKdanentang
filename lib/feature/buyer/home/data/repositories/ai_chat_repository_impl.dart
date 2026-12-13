import '../../../../../core/error/app_exception.dart';
import '../../../../../core/offline/connectivity_service.dart';
import '../../../../../core/offline/local_database_service.dart';
import '../../domain/entities/ai_chat_entity.dart';
import '../../domain/repositories/ai_chat_repository.dart';
import '../datasources/ai_remote_datasource.dart';

class AiChatRepositoryImpl implements AiChatRepository {
  static const String _historyCacheKey = 'ai_chat_history';

  final AiRemoteDataSource _remoteDataSource;
  final LocalDatabaseService _localDb;
  final ConnectivityService _connectivityService;

  AiChatRepositoryImpl({
    required AiRemoteDataSource remoteDataSource,
    required LocalDatabaseService localDb,
    required ConnectivityService connectivityService,
  })  : _remoteDataSource = remoteDataSource,
        _localDb = localDb,
        _connectivityService = connectivityService;

  @override
  Future<AiReplyEntity> sendMessage({
    required String message,
    String? sessionId,
    List<AiChatHistoryEntity> history = const [],
  }) async {
    final online = await _connectivityService.isOnline;
    if (!online) {
      throw NetworkException(
        message: 'Bạn đang ở chế độ ngoại tuyến. Kết nối mạng để trò chuyện với AI.',
      );
    }

    final reply = await _remoteDataSource.sendMessage(
      message: message,
      sessionId: sessionId,
      history: history,
    );

    await _saveToHistoryCache(
      history: history,
      message: message,
      replyText: reply.reply,
    );

    return reply;
  }

  @override
  Stream<AiStreamEventEntity> sendMessageStream({
    required String message,
    String? sessionId,
    List<AiChatHistoryEntity> history = const [],
  }) async* {
    final online = await _connectivityService.isOnline;
    if (!online) {
      throw NetworkException(
        message: 'Bạn đang ở chế độ ngoại tuyến. Kết nối mạng để trò chuyện với AI.',
      );
    }

    await for (final event in _remoteDataSource.sendMessageStream(
      message: message,
      sessionId: sessionId,
      history: history,
    )) {
      if (event.isDone && event.finalReply != null) {
        await _saveToHistoryCache(
          history: history,
          message: message,
          replyText: event.finalReply!.reply,
        );
      }
      yield event;
    }
  }

  Future<void> _saveToHistoryCache({
    required List<AiChatHistoryEntity> history,
    required String message,
    required String replyText,
  }) async {
    final updated = [
      ...history,
      AiChatHistoryEntity(role: 'user', content: message),
      AiChatHistoryEntity(role: 'assistant', content: replyText),
    ];
    await _localDb.putCache(
      key: _historyCacheKey,
      collection: 'ai_chat',
      payload: {
        'items': updated
            .map((e) => {'role': e.role, 'content': e.content})
            .toList(),
      },
    );
  }

  @override
  Future<List<AiChatHistoryEntity>> getCachedHistory() async {
    final data = await _localDb.getCache(_historyCacheKey);
    final items = data?['items'];
    if (items is! List) return [];
    return items
        .whereType<Map>()
        .map((e) => AiChatHistoryEntity(
              role: (e['role'] ?? '').toString(),
              content: (e['content'] ?? '').toString(),
            ))
        .toList();
  }
}
