import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../config/firebase_bootstrap.dart';
import 'local_storage_service.dart';

/// Địa chỉ giao hàng đã lưu trong sổ địa chỉ của người mua.
class SavedAddress {
  final String id;
  final String label;
  final String address;
  final double lat;
  final double lng;
  final String marketId;
  final bool isDefault;

  const SavedAddress({
    required this.id,
    required this.label,
    required this.address,
    required this.lat,
    required this.lng,
    required this.marketId,
    this.isDefault = false,
  });

  SavedAddress copyWith({
    String? id,
    String? label,
    String? address,
    double? lat,
    double? lng,
    String? marketId,
    bool? isDefault,
  }) {
    return SavedAddress(
      id: id ?? this.id,
      label: label ?? this.label,
      address: address ?? this.address,
      lat: lat ?? this.lat,
      lng: lng ?? this.lng,
      marketId: marketId ?? this.marketId,
      isDefault: isDefault ?? this.isDefault,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'address': address,
        'lat': lat,
        'lng': lng,
        'marketId': marketId,
        'isDefault': isDefault,
      };

  factory SavedAddress.fromJson(Map<String, dynamic> json) {
    return SavedAddress(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] ?? 'Địa chỉ').toString(),
      address: (json['address'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 10.7725,
      lng: (json['lng'] as num?)?.toDouble() ?? 106.6980,
      marketId: (json['marketId'] ?? 'C01').toString(),
      isDefault: json['isDefault'] == true,
    );
  }
}

/// Quản lý Sổ địa chỉ cục bộ + đồng bộ Cloud Firestore `users/{uid}.savedAddresses`.
class AddressBookService {
  static const String _storageKey = 'dngo_saved_addresses_v1';
  static const String _activeIdKey = 'dngo_active_address_id_v1';

  final LocalStorageService _localStorage;
  final FirebaseFirestore? _injectedFirestore;
  final FirebaseAuth? _injectedAuth;

  final ValueNotifier<List<SavedAddress>> addressesNotifier =
      ValueNotifier<List<SavedAddress>>(const []);
  final ValueNotifier<SavedAddress?> activeAddressNotifier =
      ValueNotifier<SavedAddress?>(null);

  AddressBookService({
    required LocalStorageService localStorage,
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _localStorage = localStorage,
        _injectedFirestore = firestore,
        _injectedAuth = auth;

  bool get _canSyncFirestore =>
      (_injectedFirestore != null && _injectedAuth != null) ||
      (FirebaseBootstrap.isInitialized &&
          FirebaseAuth.instance.currentUser != null);

  String? get _currentUid =>
      _injectedAuth?.currentUser?.uid ??
      (FirebaseBootstrap.isInitialized
          ? FirebaseAuth.instance.currentUser?.uid
          : null);

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  /// Tải danh sách địa chỉ từ SharedPreferences (và chọn địa chỉ đang dùng).
  Future<List<SavedAddress>> loadAddresses() async {
    final raw = _localStorage.getString(_storageKey);
    final list = <SavedAddress>[];
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as List<dynamic>;
        for (final item in decoded) {
          if (item is Map) {
            list.add(SavedAddress.fromJson(Map<String, dynamic>.from(item)));
          }
        }
      } catch (_) {}
    }

    addressesNotifier.value = list;
    final activeId = _localStorage.getString(_activeIdKey);
    SavedAddress? active;
    if (list.isNotEmpty) {
      active = list.firstWhere(
        (a) => a.id == activeId,
        orElse: () => list.firstWhere(
          (a) => a.isDefault,
          orElse: () => list.first,
        ),
      );
    }
    activeAddressNotifier.value = active;
    return list;
  }

  /// Đồng bộ từ Firestore (nếu người dùng đã đăng nhập và có dữ liệu trên server).
  Future<void> syncFromFirestore() async {
    final uid = _currentUid;
    if (uid == null || !_canSyncFirestore) return;
    try {
      final doc = await _firestore.collection('users').doc(uid).get();
      final remote = doc.data()?['savedAddresses'];
      if (remote is List && remote.isNotEmpty) {
        final list = remote
            .whereType<Map>()
            .map((e) => SavedAddress.fromJson(Map<String, dynamic>.from(e)))
            .toList();
        await _persistLocal(list);
      }
    } catch (_) {}
  }

  /// Lưu hoặc cập nhật một địa chỉ, đồng thời đặt làm địa chỉ đang chọn nếu cần.
  Future<void> saveAddress(
    SavedAddress address, {
    bool setAsActive = true,
  }) async {
    if (addressesNotifier.value.isEmpty) {
      await loadAddresses();
    }
    final current = List<SavedAddress>.from(addressesNotifier.value);
    final existingIdx = current.indexWhere((a) => a.id == address.id);

    final updatedItem = address.id.isEmpty
        ? address.copyWith(id: 'addr_${DateTime.now().millisecondsSinceEpoch}')
        : address;

    var normalized = current;
    if (updatedItem.isDefault) {
      normalized = current
          .map((a) => a.copyWith(isDefault: false))
          .toList();
    }

    if (existingIdx >= 0) {
      normalized[existingIdx] = updatedItem;
    } else {
      normalized.insert(0, updatedItem);
      if (normalized.length > 20) {
        normalized = normalized.take(20).toList();
      }
    }

    await _persistLocal(normalized);
    if (setAsActive) {
      await setActiveAddress(updatedItem);
    }
    await _pushToFirestore(normalized);
  }

  Future<void> deleteAddress(String id) async {
    final current =
        addressesNotifier.value.where((a) => a.id != id).toList();
    await _persistLocal(current);
    if (activeAddressNotifier.value?.id == id) {
      final next = current.isNotEmpty ? current.first : null;
      activeAddressNotifier.value = next;
      if (next != null) {
        await _localStorage.setString(_activeIdKey, next.id);
      } else {
        await _localStorage.remove(_activeIdKey);
      }
    }
    await _pushToFirestore(current);
  }

  Future<void> setActiveAddress(SavedAddress address) async {
    activeAddressNotifier.value = address;
    await _localStorage.setString(_activeIdKey, address.id);
  }

  SavedAddress? getActiveAddress() => activeAddressNotifier.value;

  Future<void> _persistLocal(List<SavedAddress> list) async {
    addressesNotifier.value = List.unmodifiable(list);
    await _localStorage.setString(
      _storageKey,
      jsonEncode(list.map((e) => e.toJson()).toList()),
    );
    if (activeAddressNotifier.value == null && list.isNotEmpty) {
      activeAddressNotifier.value = list.first;
      await _localStorage.setString(_activeIdKey, list.first.id);
    }
  }

  Future<void> _pushToFirestore(List<SavedAddress> list) async {
    final uid = _currentUid;
    if (uid == null || !_canSyncFirestore) return;
    try {
      await _firestore.collection('users').doc(uid).set(
        {
          'savedAddresses': list.map((e) => e.toJson()).toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (_) {}
  }
}
