import '../../../../../core/usecase/usecase.dart';
import '../entities/ai_chat_entity.dart';
import '../repositories/ai_chat_repository.dart';

class SendAiMessageParams {
  final String message;
  final String? sessionId;
  final List<AiChatHistoryEntity> history;

  const SendAiMessageParams({
    required this.message,
    this.sessionId,
    this.history = const [],
  });
}

class SendAiMessageUseCase implements UseCase<AiReplyEntity, SendAiMessageParams> {
  final AiChatRepository _repository;

  const SendAiMessageUseCase(this._repository);

  @override
  Future<AiReplyEntity> call(SendAiMessageParams params) {
    return _repository.sendMessage(
      message: params.message,
      sessionId: params.sessionId,
      history: params.history,
    );
  }
}

class StreamAiMessageUseCase {
  final AiChatRepository _repository;

  const StreamAiMessageUseCase(this._repository);

  Stream<AiStreamEventEntity> call(SendAiMessageParams params) {
    return _repository.sendMessageStream(
      message: params.message,
      sessionId: params.sessionId,
      history: params.history,
    );
  }
}
