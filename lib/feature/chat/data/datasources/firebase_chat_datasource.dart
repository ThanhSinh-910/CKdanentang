import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../domain/entities/chat_entities.dart';

/// DataSource làm việc trực tiếp với Firestore `chat_rooms` & Firebase Auth.
class FirebaseChatDataSource {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  FirebaseChatDataSource({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String? getCurrentUserId() => _auth.currentUser?.uid;

  Stream<List<ChatRoomEntity>> watchRooms(String userId) {
    return _firestore
        .collection('chat_rooms')
        .where('participants', arrayContains: userId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              final updatedRaw = data['updatedAt'];
              final updatedAt = updatedRaw is Timestamp
                  ? updatedRaw.toDate()
                  : DateTime.tryParse(updatedRaw?.toString() ?? '');
              return ChatRoomEntity(
                roomId: doc.id,
                peerName:
                    (data['peerName'] ?? data['stallName'] ?? 'Gian hàng')
                        .toString(),
                lastMessage: (data['lastMessage'] ?? '').toString(),
                updatedAt: updatedAt,
                participants: (data['participants'] as List<dynamic>?)
                        ?.map((e) => e.toString())
                        .toList() ??
                    const [],
              );
            }).toList());
  }

  Stream<List<ChatMessageEntity>> watchMessages(String roomId) {
    return _firestore
        .collection('chat_rooms')
        .doc(roomId)
        .collection('messages')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) {
              final data = doc.data();
              final createdRaw = data['createdAt'];
              final createdAt = createdRaw is Timestamp
                  ? createdRaw.toDate()
                  : DateTime.tryParse(createdRaw?.toString() ?? '');
              return ChatMessageEntity(
                id: doc.id,
                roomId: roomId,
                senderId: (data['senderId'] ?? '').toString(),
                text: (data['text'] ?? '').toString(),
                imageUrl: data['imageUrl']?.toString(),
                productCard: data['productCard'] is Map
                    ? Map<String, dynamic>.from(data['productCard'] as Map)
                    : null,
                createdAt: createdAt,
              );
            }).toList());
  }

  Future<ChatRoomEntity> openOrCreateStallRoom({
    required String stallId,
    required String stallName,
    String? sellerUid,
    Map<String, dynamic>? initialProductCard,
  }) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw Exception('Vui lòng đăng nhập để trò chuyện với gian hàng');
    }

    String resolvedSellerUid = (sellerUid ?? '').trim();
    if (resolvedSellerUid.isEmpty) {
      try {
        final stallDoc = await _firestore.collection('stalls').doc(stallId).get();
        resolvedSellerUid =
            (stallDoc.data()?['ownerId'] ?? stallId).toString();
      } catch (_) {
        resolvedSellerUid = stallId;
      }
    }

    final roomId = '${uid}_$stallId';
    final roomRef = _firestore.collection('chat_rooms').doc(roomId);
    final participants = <String>{uid, resolvedSellerUid}.toList();
    if (participants.length < 2 && stallId != uid) {
      participants.add(stallId);
    }

    var roomExists = false;
    try {
      final existing = await roomRef.get();
      roomExists = existing.exists;
    } on FirebaseException catch (e) {
      // Trên Firestore Rules hiện tại, get() trên doc chưa tồn tại có thể trả permission-denied
      // do `resource == null`; khi đó coi như phòng chưa tồn tại và tạo mới.
      if (e.code != 'permission-denied') rethrow;
    }

    if (!roomExists) {
      await roomRef.set({
        'stallId': stallId,
        'stallName': stallName,
        'peerName': stallName,
        'participants': participants,
        'lastMessage': initialProductCard != null
            ? 'Đang hỏi về ${initialProductCard['name'] ?? 'sản phẩm'}'
            : 'Bắt đầu trò chuyện với $stallName',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }

    if (initialProductCard != null) {
      final prodName = (initialProductCard['name'] ?? 'sản phẩm').toString();
      await sendMessage(
        roomId: roomId,
        senderId: uid,
        text: 'Cô/chú ơi, món "$prodName" hôm nay còn tươi và còn hàng không ạ?',
        productCard: initialProductCard,
      );
    }

    return ChatRoomEntity(
      roomId: roomId,
      peerName: stallName,
      lastMessage: '',
      participants: participants,
    );
  }

  Future<void> sendMessage({
    required String roomId,
    required String senderId,
    required String text,
    String? imageUrl,
    Map<String, dynamic>? productCard,
  }) async {
    final roomRef = _firestore.collection('chat_rooms').doc(roomId);
    await roomRef.collection('messages').add({
      'senderId': senderId,
      'text': text,
      if (imageUrl != null && imageUrl.isNotEmpty) 'imageUrl': imageUrl,
      if (productCard != null) 'productCard': productCard,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await roomRef.set({
      'lastMessage': (imageUrl != null && imageUrl.isNotEmpty && text == '[Hình ảnh]')
          ? '📷 Đã gửi một hình ảnh'
          : text,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }
}
