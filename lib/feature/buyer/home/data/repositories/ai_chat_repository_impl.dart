import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../../core/config/firebase_bootstrap.dart';
import '../../../../../core/offline/connectivity_service.dart';
import '../../../../../core/offline/local_database_service.dart';
import '../../domain/entities/ai_chat_entity.dart';
import '../../domain/repositories/ai_chat_repository.dart';
import '../datasources/ai_remote_datasource.dart';

class AiChatRepositoryImpl implements AiChatRepository {
  static const String _historyCacheKey = 'ai_chat_history';
  static const String _sessionsIndexKey = 'ai_chat_sessions_index';
  static const String _collectionName = 'ai_chat';

  final AiRemoteDataSource _remoteDataSource;
  final LocalDatabaseService _localDb;
  final ConnectivityService _connectivityService;
  final FirebaseFirestore? _injectedFirestore;

  AiChatRepositoryImpl({
    required AiRemoteDataSource remoteDataSource,
    required LocalDatabaseService localDb,
    required ConnectivityService connectivityService,
    FirebaseFirestore? firestore,
  })  : _remoteDataSource = remoteDataSource,
        _localDb = localDb,
        _connectivityService = connectivityService,
        _injectedFirestore = firestore;

  @override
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
  }) async {
    final online = await _connectivityService.isOnline;

    final reply = await _remoteDataSource.sendMessage(
      message: message,
      sessionId: sessionId,
      history: history,
      offlineOnly: !online,
      imageBytes: imageBytes,
      imageMimeType: imageMimeType,
      marketId: marketId,
      marketName: marketName,
      cartItems: cartItems,
      dietaryProfile: dietaryProfile,
      allowOfflineFallback: allowOfflineFallback,
    );

    await _saveToHistoryCache(
      sessionId: reply.sessionId.isNotEmpty
          ? reply.sessionId
          : (sessionId ?? 'default'),
      history: history,
      message: message,
      replyText: reply.reply,
      sourceLabel: reply.sourceLabel,
    );

    return reply;
  }

  @override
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
  }) async* {
    final online = await _connectivityService.isOnline;

    await for (final event in _remoteDataSource.sendMessageStream(
      message: message,
      sessionId: sessionId,
      history: history,
      offlineOnly: !online,
      imageBytes: imageBytes,
      imageMimeType: imageMimeType,
      marketId: marketId,
      marketName: marketName,
      cartItems: cartItems,
      dietaryProfile: dietaryProfile,
      allowOfflineFallback: allowOfflineFallback,
    )) {
      if (event.isDone && event.finalReply != null) {
        final finalReply = event.finalReply!;
        await _saveToHistoryCache(
          sessionId: finalReply.sessionId.isNotEmpty
              ? finalReply.sessionId
              : (sessionId ?? 'default'),
          history: history,
          message: message,
          replyText: finalReply.reply,
          sourceLabel: finalReply.sourceLabel,
        );
      }
      yield event;
    }
  }

  Future<void> _saveToHistoryCache({
    required String sessionId,
    required List<AiChatHistoryEntity> history,
    required String message,
    required String replyText,
    String? sourceLabel,
  }) async {
    try {
      final updated = [
        ...history,
        AiChatHistoryEntity(role: 'user', content: message),
        AiChatHistoryEntity(role: 'assistant', content: replyText),
      ];
      final serialized = updated
          .map((e) => {'role': e.role, 'content': e.content})
          .toList();

      final now = DateTime.now();

      // Lưu lịch sử gần nhất (tương thích getCachedHistory)
      await _localDb.putCache(
        key: _historyCacheKey,
        collection: _collectionName,
        payload: {'items': serialized, 'sessionId': sessionId},
        updatedAt: now,
      );

      // Lưu theo từng sessionId
      await _localDb.putCache(
        key: 'ai_chat_msgs_$sessionId',
        collection: _collectionName,
        payload: {'items': serialized},
        updatedAt: now,
      );

      // Cập nhật index danh sách phiên chat
      final titleSource = history.isNotEmpty ? history.first.content : message;
      final title = titleSource.trim().length > 48
          ? '${titleSource.trim().substring(0, 48)}...'
          : titleSource.trim();

      final existingIndex = await _localDb.getCache(_sessionsIndexKey);
      final rawList = (existingIndex?['sessions'] as List?)
              ?.whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList() ??
          <Map<String, dynamic>>[];

      rawList.removeWhere((s) => s['id'] == sessionId);
      rawList.insert(0, {
        'id': sessionId,
        'title': title.isNotEmpty ? title : 'Trò chuyện Bếp AI',
        'updatedAt': now.toIso8601String(),
        'messageCount': updated.length,
      });
      if (rawList.length > 20) {
        rawList.removeRange(20, rawList.length);
      }

      await _localDb.putCache(
        key: _sessionsIndexKey,
        collection: _collectionName,
        payload: {'sessions': rawList},
        updatedAt: now,
      );

      // Đồng bộ lên Firestore nếu đã đăng nhập Firebase
      await _syncSessionToFirestore(
        sessionId: sessionId,
        title: title,
        userMessage: message,
        assistantMessage: replyText,
        sourceLabel: sourceLabel,
      );
    } catch (_) {}
  }

  Future<void> _syncSessionToFirestore({
    required String sessionId,
    required String title,
    required String userMessage,
    required String assistantMessage,
    String? sourceLabel,
  }) async {
    if (!FirebaseBootstrap.isInitialized) return;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null || uid.isEmpty) return;
      final db = _injectedFirestore ?? FirebaseFirestore.instance;
      final sessionRef = db.collection('chat_sessions').doc(sessionId);
      await sessionRef.set(
        {
          'userId': uid,
          'title': title,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      await sessionRef.collection('messages').add({
        'userMessage': userMessage,
        'assistantMessage': assistantMessage,
        if (sourceLabel != null) 'sourceLabel': sourceLabel,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Không chặn luồng chính nếu Firestore offline hoặc chưa đăng nhập
    }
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

  @override
  Future<List<AiChatSessionSummary>> listSessions() async {
    final summaries = <AiChatSessionSummary>[];
    final seenIds = <String>{};

    try {
      final data = await _localDb.getCache(_sessionsIndexKey);
      final list = data?['sessions'];
      if (list is List) {
        for (final item in list.whereType<Map>()) {
          final id = (item['id'] ?? '').toString();
          if (id.isEmpty || seenIds.contains(id)) continue;
          seenIds.add(id);
          summaries.add(
            AiChatSessionSummary(
              id: id,
              title: (item['title'] ?? 'Trò chuyện Bếp AI').toString(),
              updatedAt:
                  DateTime.tryParse((item['updatedAt'] ?? '').toString()) ??
                      DateTime.now(),
              messageCount: (item['messageCount'] as num?)?.toInt() ?? 0,
            ),
          );
        }
      }
    } catch (_) {}

    if (FirebaseBootstrap.isInitialized) {
      try {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null && uid.isNotEmpty) {
          final db = _injectedFirestore ?? FirebaseFirestore.instance;
          final snap = await db
              .collection('chat_sessions')
              .where('userId', isEqualTo: uid)
              .limit(15)
              .get();
          for (final doc in snap.docs) {
            if (seenIds.contains(doc.id)) continue;
            seenIds.add(doc.id);
            final d = doc.data();
            final ts = d['updatedAt'];
            final updatedAt = ts is Timestamp ? ts.toDate() : DateTime.now();
            summaries.add(
              AiChatSessionSummary(
                id: doc.id,
                title: (d['title'] ?? 'Trò chuyện Bếp AI').toString(),
                updatedAt: updatedAt,
              ),
            );
          }
        }
      } catch (_) {}
    }

    summaries.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return summaries;
  }

  @override
  Future<List<AiChatHistoryEntity>> loadSessionMessages(String sessionId) async {
    try {
      final data = await _localDb.getCache('ai_chat_msgs_$sessionId');
      final items = data?['items'];
      if (items is List && items.isNotEmpty) {
        return items
            .whereType<Map>()
            .map((e) => AiChatHistoryEntity(
                  role: (e['role'] ?? '').toString(),
                  content: (e['content'] ?? '').toString(),
                ))
            .toList();
      }
    } catch (_) {}

    if (FirebaseBootstrap.isInitialized) {
      try {
        final db = _injectedFirestore ?? FirebaseFirestore.instance;
        final snap = await db
            .collection('chat_sessions')
            .doc(sessionId)
            .collection('messages')
            .orderBy('createdAt')
            .limit(40)
            .get();
        final out = <AiChatHistoryEntity>[];
        for (final doc in snap.docs) {
          final d = doc.data();
          final u = (d['userMessage'] ?? '').toString();
          final a = (d['assistantMessage'] ?? '').toString();
          if (u.isNotEmpty) {
            out.add(AiChatHistoryEntity(role: 'user', content: u));
          }
          if (a.isNotEmpty) {
            out.add(AiChatHistoryEntity(role: 'assistant', content: a));
          }
        }
        return out;
      } catch (_) {}
    }

    return const [];
  }

  @override
  Future<void> clearSessionCache() async {
    try {
      await _localDb.clearCache(collection: _collectionName);
    } catch (_) {}
  }
}
