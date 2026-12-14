import 'dart:async';
import 'package:dngo/core/models/llm_chat_models.dart';
import 'package:dngo/core/offline/connectivity_service.dart';
import 'package:dngo/core/offline/local_database_service.dart';
import 'package:dngo/core/services/chat_ai_service.dart';
import 'package:dngo/core/services/llm_chatbot_service.dart';
import 'package:dngo/feature/buyer/home/data/datasources/ai_remote_datasource.dart';
import 'package:dngo/feature/buyer/home/data/repositories/ai_chat_repository_impl.dart';
import 'package:dngo/feature/buyer/home/domain/entities/ai_chat_entity.dart';
import 'package:dngo/feature/buyer/home/domain/repositories/ai_chat_repository.dart';
import 'package:dngo/feature/buyer/home/domain/usecases/send_ai_message_usecase.dart';
import 'package:dngo/feature/buyer/home/presentation/cubit/home_cubit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MockLlmChatbotService extends Mock implements LlmChatbotService {}

class _MockAiChatRepository extends Mock implements AiChatRepository {}

class _OnlineConnectivity implements ConnectivityService {
  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();
  @override
  bool get currentOnline => true;
  @override
  Future<bool> get isOnline async => true;
  @override
  Stream<bool> get onConnectivityChanged => _ctrl.stream;
  @override
  Future<void> dispose() => _ctrl.close();
}

class _OfflineConnectivity implements ConnectivityService {
  final StreamController<bool> _ctrl = StreamController<bool>.broadcast();
  @override
  bool get currentOnline => false;
  @override
  Future<bool> get isOnline async => false;
  @override
  Stream<bool> get onConnectivityChanged => _ctrl.stream;
  @override
  Future<void> dispose() => _ctrl.close();
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('AiRemoteDataSource Streaming LLM', () {
    test('extractStreamingReplyPreview đọc đúng JSON bị cắt giữa chừng và escape', () {
      expect(
        AiRemoteDataSource.extractStreamingReplyPreview('{"response_type":"suggestions",'),
        isEmpty,
      );
      expect(
        AiRemoteDataSource.extractStreamingReplyPreview(
          '{"response_type":"suggestions","message":"Chào bạn!\\nGợi ý ',
        ),
        'Chào bạn!\nGợi ý ',
      );
      expect(
        AiRemoteDataSource.extractStreamingReplyPreview(
          '{"message":"Hoàn tất \\"phở bò\\"","suggestions":{}}',
        ),
        'Hoàn tất "phở bò"',
      );
      expect(
        AiRemoteDataSource.extractStreamingReplyPreview('Văn bản thuần đang gõ...'),
        'Văn bản thuần đang gõ...',
      );
    });

    test('sendMessageStream phát nhiều chunk tăng dần và kết thúc với finalReply', () async {
      final dataSource = AiRemoteDataSource(
        fallbackService: _MockLlmChatbotService(),
        fallbackChunkDelay: Duration.zero,
        firebaseAiStreamRunner: ({required systemPrompt, required history, required message}) async* {
          yield '{"response_type":"suggestions","message":"Chào bạn! ';
          yield 'Hôm nay nấu \\n• Phở bò';
          yield ' nhé.","suggestions":{"mon_an":[{"ma_mon_an":"MA01","ten_mon_an":"Phở bò","hinh_anh":""}],"nguyen_lieu":[]}}';
        },
      );

      final events = await dataSource.sendMessageStream(message: 'Gợi ý phở bò').toList();

      expect(events.length, greaterThanOrEqualTo(3));
      expect(events.first.isDone, isFalse);
      expect(events.first.accumulatedText, 'Chào bạn! ');
      expect(events[1].accumulatedText, 'Chào bạn! Hôm nay nấu \n• Phở bò');
      expect(events.last.isDone, isTrue);
      expect(events.last.finalReply, isNotNull);
      expect(events.last.finalReply!.dishes.first.title, 'Phở bò');
    });

    test('AiChatRepositoryImpl.sendMessageStream lưu lịch sử vào SQLite khi xong', () async {
      final localDb = LocalDatabaseService(
        databaseFactory: databaseFactoryFfi,
        dbPath: inMemoryDatabasePath,
      );
      await localDb.database;

      final dataSource = AiRemoteDataSource(
        fallbackService: _MockLlmChatbotService(),
        fallbackChunkDelay: Duration.zero,
        firebaseAiStreamRunner: ({required systemPrompt, required history, required message}) async* {
          yield '{"response_type":"text","message":"Xin chào ';
          yield 'từ DNGO AI!"}';
        },
      );

      final repo = AiChatRepositoryImpl(
        remoteDataSource: dataSource,
        localDb: localDb,
        connectivityService: _OnlineConnectivity(),
      );

      final events = await repo.sendMessageStream(message: 'Xin chào').toList();
      expect(events.last.isDone, isTrue);

      final cached = await repo.getCachedHistory();
      expect(cached, hasLength(2));
      expect(cached[0].content, 'Xin chào');
      expect(cached[1].content, 'Xin chào từ DNGO AI!');

      await localDb.close();
    });

    test(
        'sendMessageStream bắt được lỗi từ Firebase AI stream và fallback về LlmChatbotService',
        () async {
      final mockFallback = _MockLlmChatbotService();
      when(() => mockFallback.sendMessage(
            message: any(named: 'message'),
            sessionId: any(named: 'sessionId'),
            history: any(named: 'history'),
          )).thenAnswer(
        (_) async => const LlmChatResponse(
          reply: 'Gợi ý fallback canh chua cá lóc 120k',
          sessionId: 'fallback_stream_1',
          responseType: 'suggestions',
        ),
      );

      final dataSource = AiRemoteDataSource(
        fallbackService: mockFallback,
        fallbackChunkDelay: Duration.zero,
        firebaseAiStreamRunner: (
            {required systemPrompt, required history, required message}) async* {
          throw Exception('Firebase AI Logic API chưa kích hoạt');
        },
      );

      final events =
          await dataSource.sendMessageStream(message: 'Nấu canh chua').toList();

      expect(events.last.isDone, isTrue);
      expect(events.last.finalReply, isNotNull);
      expect(
        events.last.finalReply!.reply,
        contains('Gợi ý fallback canh chua cá lóc 120k'),
      );
      expect(events.last.finalReply!.sessionId, 'fallback_stream_1');
    });

    test(
        'sendMessageStream trích xuất JSON nằm trong markdown fence và trường reply',
        () async {
      final dataSource = AiRemoteDataSource(
        fallbackService: _MockLlmChatbotService(),
        fallbackChunkDelay: Duration.zero,
        firebaseAiStreamRunner: (
            {required systemPrompt, required history, required message}) async* {
          yield '```json\n';
          yield '{"response_type":"text","reply":"Gợi ý bò lúc lắc cho 3 người"}\n';
          yield '```';
        },
      );

      final events =
          await dataSource.sendMessageStream(message: 'Gợi ý món bò').toList();

      expect(events.last.isDone, isTrue);
      expect(events.last.finalReply, isNotNull);
      expect(
        events.last.finalReply!.reply,
        'Gợi ý bò lúc lắc cho 3 người',
      );
    });

    test(
        'AiChatRepositoryImpl.sendMessageStream vẫn trả lời qua ChatAIService khi isOnline = false',
        () async {
      final localDb = LocalDatabaseService(
        databaseFactory: databaseFactoryFfi,
        dbPath: inMemoryDatabasePath,
      );
      await localDb.database;

      final dataSource = AiRemoteDataSource(
        fallbackService: LlmChatbotService(chatAiService: ChatAIService()),
        fallbackChunkDelay: Duration.zero,
      );

      final repo = AiChatRepositoryImpl(
        remoteDataSource: dataSource,
        localDb: localDb,
        connectivityService: _OfflineConnectivity(),
      );

      final events = await repo
          .sendMessageStream(message: 'Gợi ý bữa tối 150k cho 4 người')
          .toList();

      expect(events.last.isDone, isTrue);
      expect(events.last.finalReply, isNotNull);
      expect(events.last.finalReply!.reply, contains('Bếp AI DNGO'));
      expect(events.last.finalReply!.ingredients, isNotEmpty);

      await localDb.close();
    });
  });

  group('HomeCubit Streaming LLM', () {
    test('cập nhật tin nhắn bot từng phần theo stream rồi hoàn thiện suggestions', () async {
      final mockRepo = _MockAiChatRepository();
      when(() => mockRepo.sendMessageStream(
            message: any(named: 'message'),
            sessionId: any(named: 'sessionId'),
            history: any(named: 'history'),
          )).thenAnswer((_) async* {
        yield const AiStreamEventEntity(accumulatedText: 'Đang gợi ý');
        await Future<void>.delayed(const Duration(milliseconds: 5));
        yield const AiStreamEventEntity(accumulatedText: 'Đang gợi ý canh chua');
        await Future<void>.delayed(const Duration(milliseconds: 5));
        yield const AiStreamEventEntity(
          accumulatedText: 'Đang gợi ý canh chua cá lóc',
          isDone: true,
          finalReply: AiReplyEntity(
            reply: 'Đang gợi ý canh chua cá lóc',
            sessionId: 'stream_sess_1',
            responseType: 'suggestions',
            dishes: [
              AiDishEntity(
                id: 'MA02',
                title: 'Canh chua cá lóc',
                image: '',
                raw: {'ma_mon_an': 'MA02'},
              ),
            ],
          ),
        );
      });

      final cubit = HomeCubit(
        streamAiMessageUseCase: StreamAiMessageUseCase(mockRepo),
      );

      final observedBotTexts = <String>[];
      final sub = cubit.stream.listen((s) {
        if (s.chatMessages.isNotEmpty && s.chatMessages.last.isBot) {
          observedBotTexts.add(s.chatMessages.last.message);
        }
      });

      await cubit.sendMessage('Nấu canh chua');
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(observedBotTexts, contains('Đang gợi ý'));
      expect(observedBotTexts, contains('Đang gợi ý canh chua'));
      expect(cubit.state.chatMessages.last.message, 'Đang gợi ý canh chua cá lóc');
      expect(cubit.state.chatMessages.last.monAnSuggestions, hasLength(1));
      expect(cubit.state.conversationId, 'stream_sess_1');
      expect(cubit.state.isTyping, isFalse);

      await sub.cancel();
      await cubit.close();
    });

    test('initializeHome không ghi đè tin nhắn đã gửi trong lúc đang tải Home',
        () async {
      final cubit = HomeCubit(
        llmService: LlmChatbotService(chatAiService: ChatAIService()),
      );

      final initFuture = cubit.initializeHome();
      await cubit.sendMessage('Món chay thanh đạm');
      await initFuture;

      expect(
        cubit.state.chatMessages
            .any((m) => !m.isBot && m.message == 'Món chay thanh đạm'),
        isTrue,
      );
      expect(
        cubit.state.chatMessages.any((m) => m.isBot && m.message.contains('Đậu hũ')),
        isTrue,
      );

      await cubit.close();
    });
  });
}
