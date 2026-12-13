import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../config/firebase_bootstrap.dart';
import '../dependency/injection.dart';
import '../models/market_info_model.dart';
import '../models/market_map_model.dart';
import '../models/seller_list_model.dart';
import 'api_service.dart';

/// Service để quản lý thông tin chợ & sơ đồ chợ (ưu tiên Cloud Firestore, fallback REST).
class MarketManagerService {
  final ApiService? _apiService;

  MarketManagerService({ApiService? apiService})
      : _apiService = apiService ??
            (isDependencyRegistered<ApiService>() ? getIt<ApiService>() : null);

  bool get _useFirestore => FirebaseBootstrap.isInitialized;

  /// Lấy thông tin chợ
  Future<MarketInfoResponse> getMarketInfo({String marketId = 'C01'}) async {
    if (_useFirestore) {
      try {
        final firestore = FirebaseFirestore.instance;
        final doc = await firestore.collection('markets').doc(marketId).get();
        if (doc.exists && doc.data() != null) {
          final d = doc.data()!;
          final rawArea = (d['khu_vuc'] ?? d['ten_khu_vuc'] ?? '').toString().trim();
          final fallbackArea = rawArea.isNotEmpty
              ? rawArea
              : ((d['dia_chi'] ?? '').toString().trim().isNotEmpty
                  ? d['dia_chi'].toString()
                  : (marketId == 'DN01'
                      ? 'Hải Châu, Đà Nẵng'
                      : (marketId == 'DN02'
                          ? 'Ngũ Hành Sơn, Đà Nẵng'
                          : 'Quận 1, TP.HCM')));
          return MarketInfoResponse(
            success: true,
            data: MarketInfoModel.fromJson({
              ...d,
              'ma_cho': (d['ma_cho'] ?? doc.id).toString(),
              'khu_vuc': fallbackArea,
              'grid_rows': d['grid_rows'] ?? 6,
              'grid_columns': d['grid_columns'] ?? 6,
              'grid_cell_width': d['grid_cell_width'] ?? 100,
              'grid_cell_height': d['grid_cell_height'] ?? 100,
            }),
          );
        }
      } catch (e) {
        debugPrint('❌ [MARKET MANAGER Firestore] Error: $e');
      }
    }

    try {
      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.get('/market-manager/market');
      return MarketInfoResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } catch (e) {
      debugPrint('❌ [MARKET MANAGER] Error: $e');
      rethrow;
    }
  }

  /// Lấy dữ liệu sơ đồ chợ (kèm danh sách gian hàng)
  Future<MarketMapResponse> getMapData({String? marketId}) async {
    if (_useFirestore) {
      try {
        final firestore = FirebaseFirestore.instance;
        final targetMarketId = (marketId ?? '').isEmpty ? 'C01' : marketId!;
        final marketDoc =
            await firestore.collection('markets').doc(targetMarketId).get();

        final Query<Map<String, dynamic>> stallsQuery =
            (marketId != null && marketId.isNotEmpty)
                ? firestore
                    .collection('stalls')
                    .where('ma_cho', isEqualTo: marketId)
                : firestore.collection('stalls');
        final stallsSnap = await stallsQuery.limit(120).get();

        final md = marketDoc.data() ??
            <String, dynamic>{
              'ma_cho': targetMarketId,
              'ten_cho': targetMarketId == 'DN01'
                  ? 'Chợ Hàn'
                  : (targetMarketId == 'DN02'
                      ? 'Chợ Bắc Mỹ An'
                      : 'Chợ Bến Thành'),
              'dia_chi': 'Trung tâm thành phố',
              'grid_rows': 6,
              'grid_columns': 6,
            };

        final rows = (md['grid_rows'] as num?)?.toInt() ?? 6;
        final cols = (md['grid_columns'] as num?)?.toInt() ?? 6;
        final stores = <MapStoreInfo>[];
        final occupiedCells = <String>{};

        for (int i = 0; i < stallsSnap.docs.length; i++) {
          final doc = stallsSnap.docs[i];
          final d = doc.data();
          final rawRow = (d['grid_row'] as num?)?.toInt();
          final rawCol = (d['grid_col'] as num?)?.toInt();
          // Firestore lưu 0-based trong seed_firestore hoặc 1-based khi Admin đặt;
          // chuẩn hóa 1-based và tránh chồng đè nhiều gian hàng vào cùng một ô.
          var gridRow = rawRow != null
              ? (rawRow <= 0 ? rawRow + 1 : rawRow)
              : ((i ~/ cols) + 1);
          var gridCol = rawCol != null
              ? (rawCol <= 0 ? rawCol + 1 : rawCol)
              : ((i % cols) + 1);

          final outOfBounds =
              gridRow < 1 || gridRow > rows || gridCol < 1 || gridCol > cols;
          if (outOfBounds || occupiedCells.contains('${gridRow}_$gridCol')) {
            var placed = false;
            for (int r = 1; r <= rows && !placed; r++) {
              for (int c = 1; c <= cols && !placed; c++) {
                if (!occupiedCells.contains('${r}_$c')) {
                  gridRow = r;
                  gridCol = c;
                  placed = true;
                }
              }
            }
          }
          occupiedCells.add('${gridRow}_$gridCol');

          stores.add(MapStoreInfo(
            maGianHang: (d['ma_gian_hang'] ?? doc.id).toString(),
            tenGianHang: (d['ten_gian_hang'] ?? 'Gian hàng DNGO').toString(),
            viTri: d['vi_tri']?.toString(),
            gridRow: gridRow,
            gridCol: gridCol,
            gridFloor: (d['grid_floor'] as num?)?.toInt() ?? 1,
            hinhAnh: d['hinh_anh']?.toString(),
            danhGiaTb: (d['danh_gia'] ?? d['rating'] as num?)?.toDouble(),
            tinhTrang: (d['tinh_trang'] ?? 'dang_mo_cua').toString(),
            maCho: (d['ma_cho'] ?? targetMarketId).toString(),
            nguoiDung: StoreOwnerInfo(
              maNguoiDung: (d['ownerId'] ?? '').toString(),
              tenNguoiDung: (d['ownerName'] ?? 'Tiểu thương').toString(),
              sdt: d['so_dien_thoai']?.toString(),
            ),
          ));
        }

        return MarketMapResponse(
          success: true,
          market: MapMarketInfo(
            maCho: (md['ma_cho'] ?? targetMarketId).toString(),
            tenCho: (md['ten_cho'] ?? 'Chợ Bến Thành').toString(),
            diaChi: (md['dia_chi'] ?? '').toString(),
            hinhAnh: md['hinh_anh']?.toString(),
            gridRows: rows,
            gridColumns: cols,
          ),
          grid: MapGridInfo(
            cellWidth: (md['grid_cell_width'] as num?)?.toInt() ?? 100,
            cellHeight: (md['grid_cell_height'] as num?)?.toInt() ?? 100,
            rows: rows,
            columns: cols,
          ),
          stores: stores,
        );
      } catch (e) {
        debugPrint('❌ [MARKET MAP Firestore] Error: $e');
      }
    }

    try {
      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.get('/market-manager/map');
      return MarketMapResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } catch (e) {
      debugPrint('❌ [MARKET MAP] Error: $e');
      rethrow;
    }
  }

  /// Cập nhật cấu hình grid sơ đồ chợ
  Future<bool> updateGridConfig({
    required int gridCellWidth,
    required int gridCellHeight,
    required int gridColumns,
    required int gridRows,
    String marketId = 'C01',
  }) async {
    if (_useFirestore) {
      try {
        await FirebaseFirestore.instance
            .collection('markets')
            .doc(marketId)
            .set({
          'grid_cell_width': gridCellWidth,
          'grid_cell_height': gridCellHeight,
          'grid_columns': gridColumns,
          'grid_rows': gridRows,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        return true;
      } catch (e) {
        debugPrint('❌ [GRID CONFIG Firestore] Error: $e');
      }
    }

    try {
      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.put(
        '/market-manager/grid-config',
        data: {
          'grid_cell_width': gridCellWidth,
          'grid_cell_height': gridCellHeight,
          'grid_columns': gridColumns,
          'grid_rows': gridRows,
        },
      );
      return response.data['success'] == true;
    } catch (e) {
      debugPrint('❌ [GRID CONFIG] Error: $e');
      rethrow;
    }
  }

  /// Cập nhật vị trí gian hàng trên sơ đồ
  Future<bool> updateStorePosition({
    required String maGianHang,
    required int gridRow,
    required int gridCol,
    int gridFloor = 1,
  }) async {
    if (_useFirestore) {
      try {
        await FirebaseFirestore.instance
            .collection('stalls')
            .doc(maGianHang)
            .update({
          'grid_row': gridRow,
          'grid_col': gridCol,
          'grid_floor': gridFloor,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return true;
      } catch (e) {
        debugPrint('❌ [STORE POSITION Firestore] Error: $e');
      }
    }

    try {
      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.put(
        '/market-manager/map/$maGianHang',
        data: {
          'grid_row': gridRow,
          'grid_col': gridCol,
          'grid_floor': gridFloor,
        },
      );
      return response.data['success'] == true;
    } catch (e) {
      debugPrint('❌ [STORE POSITION] Error: $e');
      rethrow;
    }
  }

  /// Lấy danh sách tiểu thương với phân trang
  Future<SellerListResponse> getSellers({
    int page = 1,
    int limit = 10,
  }) async {
    if (_useFirestore) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('stalls')
            .limit(100)
            .get();
        final grouped = <String, List<SellerStallInfo>>{};
        final ownerInfo = <String, Map<String, dynamic>>{};

        for (final doc in snap.docs) {
          final d = doc.data();
          final ownerId = (d['ownerId'] ?? doc.id).toString();
          ownerInfo.putIfAbsent(ownerId, () => d);
          grouped.putIfAbsent(ownerId, () => <SellerStallInfo>[]).add(
                SellerStallInfo(
                  maGianHang: (d['ma_gian_hang'] ?? doc.id).toString(),
                  tenGianHang: (d['ten_gian_hang'] ?? '').toString(),
                  viTri: d['vi_tri']?.toString(),
                  gridRow: (d['grid_row'] as num?)?.toInt(),
                  gridCol: (d['grid_col'] as num?)?.toInt(),
                  gridFloor: (d['grid_floor'] as num?)?.toInt(),
                ),
              );
        }

        final allSellers = grouped.entries.map((entry) {
          final d = ownerInfo[entry.key]!;
          final status = (d['tinh_trang'] ?? 'dang_mo_cua').toString();
          return SellerInfo(
            maNguoiDung: entry.key,
            tenNguoiDung: (d['ownerName'] ?? 'Tiểu thương').toString(),
            sdt: d['so_dien_thoai']?.toString(),
            diaChi: d['dia_chi']?.toString(),
            tinhTrang: status != 'dang_mo_cua' && status != 'mo_cua',
            gianHang: entry.value,
          );
        }).toList();

        final start = (page - 1) * limit;
        final paged = start >= allSellers.length
            ? <SellerInfo>[]
            : allSellers.sublist(
                start,
                (start + limit > allSellers.length)
                    ? allSellers.length
                    : start + limit,
              );
        return SellerListResponse(
          success: true,
          sellers: paged,
          pagination: SellerPagination(
            page: page,
            limit: limit,
            total: allSellers.length,
            totalPages: allSellers.isEmpty
                ? 1
                : ((allSellers.length + limit - 1) ~/ limit),
          ),
        );
      } catch (e) {
        debugPrint('❌ [SELLERS Firestore] Error: $e');
      }
    }

    try {
      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.get(
        '/market-manager/sellers',
        queryParameters: {'page': page, 'limit': limit},
      );
      return SellerListResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } catch (e) {
      debugPrint('❌ [SELLERS] Error: $e');
      rethrow;
    }
  }

  /// Thêm tiểu thương mới (ưu tiên lưu gian hàng lên Cloud Firestore)
  Future<bool> addSeller({
    required String tenDangNhap,
    required String matKhau,
    required String tenNguoiDung,
    required String sdt,
    required String diaChi,
    required String gioiTinh,
    required String tenGianHang,
    required String viTri,
  }) async {
    if (_useFirestore) {
      try {
        final firestore = FirebaseFirestore.instance;
        final stallId = 'GH_${DateTime.now().millisecondsSinceEpoch}';
        await firestore.collection('stalls').doc(stallId).set({
          'id': stallId,
          'ma_gian_hang': stallId,
          'stall_code': 'S-${stallId.substring(stallId.length - 3)}',
          'ten_gian_hang': tenGianHang,
          'ownerName': tenNguoiDung,
          'ownerId': tenDangNhap,
          'so_dien_thoai': sdt,
          'dia_chi': diaChi,
          'vi_tri': viTri,
          'tinh_trang': 'dang_mo_cua',
          'ma_cho': 'C01',
          'danh_gia': 5.0,
          'rating': 5.0,
          'monthly_tax': 400000,
          'hinh_anh': 'assets/img/shop_seller_1.png',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        return true;
      } catch (e) {
        debugPrint('❌ [ADD SELLER Firestore] Error: $e');
      }
    }

    try {
      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.post(
        '/market-manager/sellers',
        data: {
          'ten_dang_nhap': tenDangNhap,
          'mat_khau': matKhau,
          'ten_nguoi_dung': tenNguoiDung,
          'sdt': sdt,
          'dia_chi': diaChi,
          'gioi_tinh': gioiTinh,
          'ten_gian_hang': tenGianHang,
          'vi_tri': viTri,
        },
      );
      return response.data['success'] == true;
    } catch (e) {
      debugPrint('❌ [ADD SELLER] Error: $e');
      rethrow;
    }
  }

  /// Đếm nhanh số liệu vận hành trong ngày cho màn hình Quản lý chợ
  Future<({int ordersToday, int pendingApprovals, int openDisputes})>
      getAdminOpsCounts() async {
    if (!_useFirestore) {
      return (ordersToday: 0, pendingApprovals: 0, openDisputes: 0);
    }

    final results = await Future.wait([
      _countOrdersToday(),
      _countPendingApprovals(),
      _countOpenDisputes(),
    ]);
    return (
      ordersToday: results[0],
      pendingApprovals: results[1],
      openDisputes: results[2],
    );
  }

  Future<int> _countOrdersToday() async {
    try {
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final snap = await FirebaseFirestore.instance
          .collection('orders')
          .where(
            'createdAt',
            isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay),
          )
          .limit(100)
          .get();
      return snap.docs.length;
    } catch (_) {
      return 0;
    }
  }

  Future<int> _countPendingApprovals() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .where('approved', isEqualTo: false)
          .limit(50)
          .get();
      return snap.docs.length;
    } catch (_) {
      return 0;
    }
  }

  Future<int> _countOpenDisputes() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('disputes')
          .where('status', isEqualTo: 'open')
          .limit(50)
          .get();
      return snap.docs.length;
    } catch (_) {
      return 0;
    }
  }
}
