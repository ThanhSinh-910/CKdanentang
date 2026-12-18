import 'dart:typed_data';
import '../../../../../core/usecase/usecase.dart';
import '../entities/ai_chat_entity.dart';
import '../repositories/ai_chat_repository.dart';

class SendAiMessageParams {
  final String message;
  final String? sessionId;
  final List<AiChatHistoryEntity> history;
  final Uint8List? imageBytes;
  final String? imageMimeType;
  final String? marketId;
  final String? marketName;
  final List<String> cartItems;
  final AiDietaryProfile? dietaryProfile;
  final bool allowOfflineFallback;

  const SendAiMessageParams({
    required this.message,
    this.sessionId,
    this.history = const [],
    this.imageBytes,
    this.imageMimeType,
    this.marketId,
    this.marketName,
    this.cartItems = const [],
    this.dietaryProfile,
    this.allowOfflineFallback = false,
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
      imageBytes: params.imageBytes,
      imageMimeType: params.imageMimeType,
      marketId: params.marketId,
      marketName: params.marketName,
      cartItems: params.cartItems,
      dietaryProfile: params.dietaryProfile,
      allowOfflineFallback: params.allowOfflineFallback,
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
      imageBytes: params.imageBytes,
      imageMimeType: params.imageMimeType,
      marketId: params.marketId,
      marketName: params.marketName,
      cartItems: params.cartItems,
      dietaryProfile: params.dietaryProfile,
      allowOfflineFallback: params.allowOfflineFallback,
    );
  }
}
