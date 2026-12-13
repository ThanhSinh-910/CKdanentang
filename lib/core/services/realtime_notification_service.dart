import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config/firebase_bootstrap.dart';
import '../utils/app_logger.dart';

/// Mô hình một thông báo trong trung tâm thông báo DNGO.
class AppNotificationItem {
  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final String type; // 'order_new' | 'order_status' | 'deal' | 'system'
  final String? orderId;
  final bool isRead;

  const AppNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    this.type = 'system',
    this.orderId,
    this.isRead = false,
  });

  AppNotificationItem copyWith({bool? isRead}) {
    return AppNotificationItem(
      id: id,
      title: title,
      body: body,
      createdAt: createdAt,
      type: type,
      orderId: orderId,
      isRead: isRead ?? this.isRead,
    );
  }
}

/// Service thông báo realtime qua Firestore snapshots() + âm thanh/rung nội bộ.
/// Hoạt động 100% miễn phí trên Firebase Spark (không cần Cloud Functions).
class RealtimeNotificationService {
  static const int _maxItems = 50;

  final FirebaseFirestore? _firestore;

  final ValueNotifier<List<AppNotificationItem>> notifications =
      ValueNotifier<List<AppNotificationItem>>(const []);
  final ValueNotifier<int> unreadCount = ValueNotifier<int>(0);

  final StreamController<AppNotificationItem> _eventController =
      StreamController<AppNotificationItem>.broadcast();

  Stream<AppNotificationItem> get onNotificationStream =>
      _eventController.stream;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  final Map<String, String> _knownOrderStatuses = {};
  bool _isInitialSnapshot = true;
  String? _activeKey;

  RealtimeNotificationService({FirebaseFirestore? firestore})
      : _firestore = firestore;

  /// Chuyển trạng thái đơn hàng thành câu thông báo tiếng Việt thân thiện.
  static String formatOrderStatusMessage(String orderId, String status) {
    final shortId =
        orderId.length > 8 ? orderId.substring(orderId.length - 6) : orderId;
    switch (status) {
      case 'da_xac_nhan':
        return 'Đơn #$shortId đã được tiểu thương xác nhận và đang chuẩn bị.';
      case 'dang_chuan_bi':
        return 'Đơn #$shortId đang được tiểu thương sơ chế và đóng gói.';
      case 'shipper_da_nhan':
        return 'Shipper đã nhận đơn #$shortId và đang đến sạp lấy hàng.';
      case 'da_lay_hang':
        return 'Shipper đã lấy đủ hàng cho đơn #$shortId.';
      case 'dang_giao':
        return 'Đơn #$shortId đang trên đường giao đến bạn.';
      case 'da_giao':
        return 'Đơn #$shortId đã giao thành công. Chúc bạn ngon miệng!';
      case 'da_huy':
        return 'Đơn #$shortId đã bị hủy.';
      case 'giao_that_bai':
        return 'Đơn #$shortId gặp sự cố khi giao hàng.';
      default:
        return 'Đơn #$shortId vừa cập nhật trạng thái mới ($status).';
    }
  }

  /// Tự động lấy UID đang đăng nhập trên FirebaseAuth và bắt đầu lắng nghe theo vai trò.
  void startListeningForCurrentUser({required String role}) {
    if (!FirebaseBootstrap.isInitialized) return;
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null && uid.isNotEmpty) {
        startListening(uid: uid, role: role);
      }
    } catch (_) {}
  }

  /// Bắt đầu lắng nghe thay đổi đơn hàng realtime theo vai trò người dùng.
  void startListening({required String uid, required String role}) {
    if (!FirebaseBootstrap.isInitialized || uid.trim().isEmpty) {
      return;
    }
    final nextKey = '$role:$uid';
    if (_activeKey == nextKey && _subscription != null) {
      return;
    }

    stopListening();
    _activeKey = nextKey;
    _isInitialSnapshot = true;

    try {
      final db = _firestore ?? FirebaseFirestore.instance;
      late final Query<Map<String, dynamic>> query;

      switch (role) {
        case 'nguoi_ban':
          query = db
              .collection('orders')
              .where('sellerIds', arrayContains: uid)
              .limit(30);
          break;
        case 'shipper':
          query = db
              .collection('orders')
              .where('status', whereIn: ['cho_xac_nhan', 'da_xac_nhan'])
              .limit(20);
          break;
        case 'nguoi_mua':
        default:
          query = db
              .collection('orders')
              .where('buyerId', isEqualTo: uid)
              .limit(30);
          break;
      }

      _subscription = query.snapshots().listen(
        (snapshot) => _handleSnapshot(snapshot, role: role),
        onError: (Object err) {
          AppLogger.warning('⚠️ [NOTIF] Lỗi lắng nghe Firestore: $err');
        },
      );
    } catch (e) {
      AppLogger.warning('⚠️ [NOTIF] Không thể khởi tạo stream thông báo: $e');
    }
  }

  void _handleSnapshot(
    QuerySnapshot<Map<String, dynamic>> snapshot, {
    required String role,
  }) {
    if (_isInitialSnapshot) {
      for (final doc in snapshot.docs) {
        final status = (doc.data()['status'] ?? '').toString();
        _knownOrderStatuses[doc.id] = status;
      }
      _isInitialSnapshot = false;
      return;
    }

    for (final change in snapshot.docChanges) {
      final doc = change.doc;
      final data = doc.data();
      if (data == null) continue;

      final orderId = doc.id;
      final shortId =
          orderId.length > 8 ? orderId.substring(orderId.length - 6) : orderId;
      final status = (data['status'] ?? 'cho_xac_nhan').toString();
      final prevStatus = _knownOrderStatuses[orderId];
      _knownOrderStatuses[orderId] = status;

      if (role == 'nguoi_ban') {
        if (change.type == DocumentChangeType.added &&
            status == 'cho_xac_nhan' &&
            prevStatus == null) {
          pushLocalNotification(
            title: 'Ting ting! Đơn hàng mới #$shortId',
            body: 'Khách vừa đặt đơn mới. Chạm để xác nhận và chuẩn bị hàng.',
            type: 'order_new',
            orderId: orderId,
          );
        } else if (prevStatus != null && prevStatus != status) {
          pushLocalNotification(
            title: 'Cập nhật đơn #$shortId',
            body: formatOrderStatusMessage(orderId, status),
            type: 'order_status',
            orderId: orderId,
          );
        }
      } else if (role == 'shipper') {
        if (change.type == DocumentChangeType.added && prevStatus == null) {
          pushLocalNotification(
            title: 'Có đơn mới chờ giao #$shortId',
            body: 'Đơn hàng mới trong chợ đã sẵn sàng nhận giao.',
            type: 'order_new',
            orderId: orderId,
          );
        }
      } else {
        if (prevStatus != null && prevStatus != status) {
          pushLocalNotification(
            title: 'Cập nhật đơn hàng #$shortId',
            body: formatOrderStatusMessage(orderId, status),
            type: 'order_status',
            orderId: orderId,
          );
        }
      }
    }
  }

  /// Đẩy thông báo vào trung tâm thông báo và phát âm/rung nhẹ.
  void pushLocalNotification({
    required String title,
    required String body,
    String type = 'system',
    String? orderId,
    bool playSound = true,
  }) {
    final item = AppNotificationItem(
      id: 'notif_${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      body: body,
      createdAt: DateTime.now(),
      type: type,
      orderId: orderId,
    );

    final updated = [item, ...notifications.value].take(_maxItems).toList();
    notifications.value = updated;
    unreadCount.value = updated.where((e) => !e.isRead).length;

    if (!_eventController.isClosed) {
      _eventController.add(item);
    }

    if (playSound) {
      try {
        SystemSound.play(SystemSoundType.alert);
        HapticFeedback.mediumImpact();
      } catch (_) {}
    }
  }

  /// Đánh dấu tất cả thông báo là đã đọc.
  void markAllAsRead() {
    final updated =
        notifications.value.map((e) => e.copyWith(isRead: true)).toList();
    notifications.value = updated;
    unreadCount.value = 0;
  }

  void stopListening() {
    _subscription?.cancel();
    _subscription = null;
    _knownOrderStatuses.clear();
    _isInitialSnapshot = true;
    _activeKey = null;
  }

  void dispose() {
    stopListening();
    _eventController.close();
    notifications.dispose();
    unreadCount.dispose();
  }
}
