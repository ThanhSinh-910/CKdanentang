import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dngo/core/services/api_service.dart';
import 'package:dngo/core/services/auth/auth_service.dart';
import 'package:dngo/core/services/cart_api_service.dart';
import 'package:dngo/core/services/category_service.dart';
import 'package:dngo/core/services/danh_muc_nguyen_lieu_service.dart';
import 'package:dngo/core/services/dispute_service.dart';
import 'package:dngo/core/services/local_storage_service.dart';
import 'package:dngo/core/services/mon_an_service.dart';
import 'package:dngo/core/services/nguyen_lieu_service.dart';
import 'package:dngo/core/services/order_service.dart';
import 'package:dngo/core/services/review_api_service.dart';
import 'package:dngo/core/services/seller_order_service.dart';
import 'package:dngo/core/services/shop_api_service.dart';
import 'package:dngo/core/services/vnpay_service.dart';
import 'package:dngo/feature/admin/approval/data/datasources/firebase_account_approval_datasource.dart';
import 'package:dngo/feature/auth/data/datasources/firebase_auth_datasource.dart';
import 'package:dngo/feature/auth/data/repositories/auth_repository_impl.dart';
import 'package:dngo/feature/buyer/home/data/datasources/ai_remote_datasource.dart';
import 'package:dngo/feature/shipper/data/datasources/firebase_shipper_datasource.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

// ignore_for_file: subtype_of_sealed_class
class _MockFirestore extends Mock implements FirebaseFirestore {}

class _MockColRef extends Mock
    implements CollectionReference<Map<String, dynamic>> {}

class _MockDocRef extends Mock
    implements DocumentReference<Map<String, dynamic>> {}

class _MockQuery extends Mock implements Query<Map<String, dynamic>> {}

class _MockQuerySnap extends Mock
    implements QuerySnapshot<Map<String, dynamic>> {}

class _MockQueryDocSnap extends Mock
    implements QueryDocumentSnapshot<Map<String, dynamic>> {}

class _MockDocSnap extends Mock
    implements DocumentSnapshot<Map<String, dynamic>> {}

class _MockWriteBatch extends Mock implements WriteBatch {}

class _MockFirebaseAuth extends Mock implements FirebaseAuth {}

class _MockUser extends Mock implements User {}

class _MockUserCred extends Mock implements UserCredential {}

class _MockAuthService extends Mock implements AuthService {}

class _MockApiService extends Mock implements ApiService {}

class _MockLocalStorage extends Mock implements LocalStorageService {}

QueryDocumentSnapshot<Map<String, dynamic>> _docSnap(
  String id,
  Map<String, dynamic> data,
) {
  final doc = _MockQueryDocSnap();
  when(() => doc.id).thenReturn(id);
  when(() => doc.exists).thenReturn(true);
  when(() => doc.data()).thenReturn(data);
  return doc;
}

DocumentSnapshot<Map<String, dynamic>> _singleDocSnap(
  String id,
  Map<String, dynamic>? data,
) {
  final doc = _MockDocSnap();
  when(() => doc.id).thenReturn(id);
  when(() => doc.exists).thenReturn(data != null);
  when(() => doc.data()).thenReturn(data);
  return doc;
}

QuerySnapshot<Map<String, dynamic>> _querySnap(
  List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
) {
  final snap = _MockQuerySnap();
  when(() => snap.docs).thenReturn(docs);
  return snap;
}

void main() {
  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
    registerFallbackValue(SetOptions(merge: true));
    registerFallbackValue(_MockDocRef());
  });

  group('Firestore-first Services E2E (zero localhost:8000 dependency)', () {
    late _MockFirestore db;
    late _MockFirebaseAuth auth;
    late _MockUser fbUser;

    setUp(() {
      db = _MockFirestore();
      auth = _MockFirebaseAuth();
      fbUser = _MockUser();
      when(() => auth.currentUser).thenReturn(fbUser);
      when(() => fbUser.uid).thenReturn('BUYER_001');
      when(() => fbUser.displayName).thenReturn('Nguyễn Văn Mua');
    });

    test('CategoryService + MonAnService load & filter dishes with servings scaling',
        () async {
      final dishCatsCol = _MockColRef();
      final dishesCol = _MockColRef();

      when(() => db.collection('dish_categories')).thenReturn(dishCatsCol);
      when(() => dishCatsCol.limit(100)).thenReturn(dishCatsCol);
      when(() => dishCatsCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('DM01', {
              'ma_danh_muc_mon_an': 'DM01',
              'ten_danh_muc_mon_an': 'Cơm & Xôi',
              'so_mon_an': 4,
            }),
          ]));

      when(() => db.collection('dishes')).thenReturn(dishesCol);
      when(() => dishesCol.limit(150)).thenReturn(dishesCol);
      when(() => dishesCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('MA01', {
              'ma_mon_an': 'MA01',
              'ten_mon_an': 'Cơm tấm sườn nướng mật ong',
              'hinh_anh': 'assets/img/catalog/recipe-com-tam-suon.jpg',
              'danh_muc': [
                {'ma_danh_muc_mon_an': 'DM01', 'ten_danh_muc_mon_an': 'Cơm & Xôi'}
              ],
              'khoang_thoi_gian': 45,
              'do_kho': 'Trung bình',
              'khau_phan_tieu_chuan': 2,
              'calories': 600,
              'nguyen_lieu': [
                {
                  'ma_nguyen_lieu': 'NL38',
                  'ten_nguyen_lieu': 'Sườn non heo',
                  'dinh_luong': '300',
                  'so_luong': 300,
                  'don_vi': 'g',
                }
              ],
            }),
          ]));

      final catService = CategoryService(firestore: db);
      final cats = await catService.getDanhMucMonAn();
      expect(cats, hasLength(1));
      expect(cats.first.tenDanhMucMonAn, 'Cơm & Xôi');

      final monAnService = MonAnService(firestore: db);
      final listRes = await monAnService.getMonAnListWithMeta(maDanhMuc: 'DM01');
      expect(listRes.data, hasLength(1));
      expect(listRes.data.first.tenMonAn, contains('Cơm tấm'));

      final detail4 = await monAnService.getMonAnDetail('MA01', khauPhan: 4);
      expect(detail4.khauPhanHienTai, 4);
      expect(detail4.caloriesTongTheoKhauPhan, 1200);
      expect(detail4.nguyenLieu?.first.dinhLuong, '600');
    });

    test('DanhMucNguyenLieuService, NguyenLieuService, ShopApiService & AiRemoteDataSource run 100% on Firestore',
        () async {
      final catsCol = _MockColRef();
      final ingsCol = _MockColRef();
      final stallsCol = _MockColRef();
      final dishesCol = _MockColRef();
      final ingDocRef = _MockDocRef();
      final stallDocRef = _MockDocRef();
      final stallIngQuery = _MockQuery();

      when(() => db.collection('categories')).thenReturn(catsCol);
      when(() => catsCol.limit(100)).thenReturn(catsCol);
      when(() => catsCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('CAT01', {
              'ma_nhom_nguyen_lieu': 'CAT01',
              'ten_nhom_nguyen_lieu': 'Thịt & Trứng tươi',
              'so_nguyen_lieu': 16,
            }),
          ]));

      final ingData = <String, dynamic>{
        'ma_nguyen_lieu': 'NL01',
        'ten_nguyen_lieu': 'Thịt ba chỉ bò Úc',
        'don_vi': 'Kg',
        'ma_gian_hang': 'GH01',
        'categoryId': 'CAT01',
        'ma_nhom_nguyen_lieu': 'CAT01',
        'ten_nhom_nguyen_lieu': 'Thịt & Trứng tươi',
        'gia_goc': 240000,
        'gia_cuoi': 220000,
        'so_luong_ban': 20,
        'hinh_anh': 'assets/img/catalog/grocery-ba-bo.jpg',
      };
      when(() => db.collection('ingredients')).thenReturn(ingsCol);
      when(() => ingsCol.limit(200)).thenReturn(ingsCol);
      when(() => ingsCol.limit(40)).thenReturn(ingsCol);
      when(() => ingsCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('NL01', ingData),
          ]));
      when(() => ingsCol.doc('NL01')).thenReturn(ingDocRef);
      when(() => ingDocRef.get())
          .thenAnswer((_) async => _singleDocSnap('NL01', ingData));
      when(() => ingsCol.where('ma_gian_hang', isEqualTo: 'GH01'))
          .thenReturn(stallIngQuery);
      when(() => stallIngQuery.limit(80)).thenReturn(stallIngQuery);
      when(() => stallIngQuery.get()).thenAnswer((_) async => _querySnap([
            _docSnap('NL01', ingData),
          ]));

      final stallData = <String, dynamic>{
        'ma_gian_hang': 'GH01',
        'ten_gian_hang': 'Sạp Thịt Cô Ba',
        'vi_tri': 'Khu A - Số 12',
        'ma_cho': 'C01',
        'tinh_trang': 'dang_mo_cua',
        'danh_gia': 4.9,
      };
      when(() => db.collection('stalls')).thenReturn(stallsCol);
      when(() => stallsCol.limit(20)).thenReturn(stallsCol);
      when(() => stallsCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('GH01', stallData),
          ]));
      when(() => stallsCol.doc('GH01')).thenReturn(stallDocRef);
      when(() => stallDocRef.get())
          .thenAnswer((_) async => _singleDocSnap('GH01', stallData));

      when(() => db.collection('dishes')).thenReturn(dishesCol);
      when(() => dishesCol.limit(25)).thenReturn(dishesCol);
      when(() => dishesCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('MA02', {
              'ma_mon_an': 'MA02',
              'ten_mon_an': 'Bò lúc lắc khoai tây',
              'hinh_anh': 'assets/img/catalog/food-07.jpg',
            }),
          ]));

      final ingCats = await DanhMucNguyenLieuService(firestore: db)
          .getDanhMucNguyenLieuList();
      expect(ingCats.data.single.tenNhomNguyenLieu, 'Thịt & Trứng tươi');

      final nlService = NguyenLieuService(firestore: db);
      final nlList = await nlService.getNguyenLieuList(maNhomNguyenLieu: 'CAT01');
      expect(nlList.data.single.tenNguyenLieu, 'Thịt ba chỉ bò Úc');
      final nlDetail = await nlService.getNguyenLieuDetail('NL01');
      expect(nlDetail.sellers.data.single.tenGianHang, 'Sạp Thịt Cô Ba');

      final shopService = ShopApiService(firestore: db);
      final shopDetail = await shopService.getShopDetail('GH01');
      expect(shopDetail.shop.tenGianHang, 'Sạp Thịt Cô Ba');
      final shopProds = await shopService.getShopProducts('GH01');
      expect(shopProds.products.single.tenNguyenLieu, 'Thịt ba chỉ bò Úc');

      String? capturedPrompt;
      final aiReply = await AiRemoteDataSource(
        firestore: db,
        firebaseAiRunner: ({
          required systemPrompt,
          required history,
          required message,
        }) async {
          capturedPrompt = systemPrompt;
          return '{"response_type":"suggestions","message":"Gợi ý Bò lúc lắc khoai tây từ thịt bò tươi","suggestions":{"mon_an":[{"ma_mon_an":"MA02","ten_mon_an":"Bò lúc lắc khoai tây"}],"nguyen_lieu":[{"ma_nguyen_lieu":"NL01","ten_nguyen_lieu":"Thịt ba chỉ bò Úc","don_vi":"Kg","dinh_luong":"0.5"}]}}';
        },
      ).sendMessage(message: 'Hôm nay nấu thịt bò gì ngon?');
      expect(capturedPrompt, contains('Bò lúc lắc khoai tây'));
      expect(capturedPrompt, contains('Thịt ba chỉ bò Úc'));
      expect(aiReply.dishes.single.title, contains('Bò lúc lắc'));
      expect(aiReply.ingredients.single.name, 'Thịt ba chỉ bò Úc');
      expect(aiReply.ingredients.single.stallName, 'Sạp Thịt Cô Ba');
      expect(aiReply.ingredients.single.canAddToCart, isTrue);
    });

    test('ReviewApiService, CartApiService, OrderService, VNPayService & DisputeService work via Firestore',
        () async {
      final reviewsCol = _MockColRef();
      final reviewsQuery = _MockQuery();
      final addedReviewRef = _MockDocRef();

      when(() => db.collection('reviews')).thenReturn(reviewsCol);
      when(() => reviewsCol.where('shopId', isEqualTo: 'GH01'))
          .thenReturn(reviewsQuery);
      when(() => reviewsQuery.limit(50)).thenReturn(reviewsQuery);
      when(() => reviewsQuery.get()).thenAnswer((_) async => _querySnap([
            _docSnap('REV1', {
              'shopId': 'GH01',
              'rating': 5,
              'comment': 'Rất tươi ngon',
              'userName': 'Cô Tư',
            }),
          ]));
      when(() => addedReviewRef.id).thenReturn('REV_NEW');
      when(() => reviewsCol.add(any())).thenAnswer((_) async => addedReviewRef);

      final reviewSvc = ReviewApiService(firestore: db, firebaseAuth: auth);
      final storeReviews = await reviewSvc.getStoreReviews('GH01');
      expect(storeReviews.avg, 5.0);
      final submittedReview = await reviewSvc.submitReview(
        maDonHang: 'ORD001',
        maNguyenLieu: 'NL01',
        maGianHang: 'GH01',
        rating: 5,
        binhLuan: 'Giao siêu nhanh',
      );
      expect(submittedReview.success, isTrue);

      final ordersCol = _MockColRef();
      final ordersQuery = _MockQuery();
      final orderDocRef = _MockDocRef();

      when(() => db.collection('orders')).thenReturn(ordersCol);
      when(() => ordersCol.where('buyerId', isEqualTo: 'BUYER_001'))
          .thenReturn(ordersQuery);
      when(() => ordersQuery.limit(100)).thenReturn(ordersQuery);
      when(() => ordersQuery.get()).thenAnswer((_) async => _querySnap([
            _docSnap('ORD_FS_1', {
              'buyerId': 'BUYER_001',
              'totalAmount': 250000,
              'status': 'da_xac_nhan',
              'paymentMethod': 'vietqr',
              'paymentStatus': 'cho_xac_nhan_ck',
              'items': [
                {
                  'ingredientId': 'NL01',
                  'stallId': 'GH01',
                  'ingredientName': 'Thịt ba chỉ bò Úc',
                  'quantity': 1,
                  'price': 220000,
                }
              ],
            }),
          ]));
      when(() => ordersCol.doc('ORD_FS_1')).thenReturn(orderDocRef);
      when(() => orderDocRef.get()).thenAnswer((_) async => _singleDocSnap('ORD_FS_1', {
            'buyerId': 'BUYER_001',
            'totalAmount': 250000,
            'status': 'da_xac_nhan',
            'paymentMethod': 'vietqr',
            'paymentStatus': 'da_thanh_toan',
            'items': const [],
          }));
      when(() => orderDocRef.update(any())).thenAnswer((_) async {});

      final orderSvc = OrderService(firestore: db, firebaseAuth: auth);
      final orderList = await orderSvc.getOrders();
      expect(orderList.items.single.maDonHang, 'ORD_FS_1');
      final cancelRes = await orderSvc.cancelOrder('ORD_FS_1');
      expect(cancelRes.success, isTrue);

      final vnpayStatus = await VNPayService(firestore: db).getOrderStatus('ORD_FS_1');
      expect(vnpayStatus.isPaid, isTrue);

      final cartsCol = _MockColRef();
      final cartDocRef = _MockDocRef();
      final itemsCol = _MockColRef();
      final itemDocRef = _MockDocRef();
      final ingsCol = _MockColRef();
      final ingDocRef = _MockDocRef();
      final stallsCol = _MockColRef();
      final stallDocRef = _MockDocRef();

      when(() => db.collection('carts')).thenReturn(cartsCol);
      when(() => cartsCol.doc('BUYER_001')).thenReturn(cartDocRef);
      when(() => cartDocRef.collection('items')).thenReturn(itemsCol);
      when(() => itemsCol.doc('NL01_GH01')).thenReturn(itemDocRef);
      when(() => itemDocRef.get())
          .thenAnswer((_) async => _singleDocSnap('NL01_GH01', null));
      when(() => itemDocRef.set(any(), any())).thenAnswer((_) async {});
      when(() => itemsCol.get()).thenAnswer((_) async => _querySnap([
            _docSnap('NL01_GH01', {
              'id': 'NL01_GH01',
              'ingredientId': 'NL01',
              'stallId': 'GH01',
              'stallName': 'Sạp Cô Ba',
              'ingredientName': 'Thịt bò',
              'price': 220000,
              'quantity': 1,
            }),
          ]));

      when(() => db.collection('ingredients')).thenReturn(ingsCol);
      when(() => ingsCol.doc('NL01')).thenReturn(ingDocRef);
      when(() => ingDocRef.get()).thenAnswer((_) async => _singleDocSnap('NL01', {
            'ten_nguyen_lieu': 'Thịt bò',
            'gia_cuoi': 220000,
          }));

      when(() => db.collection('stalls')).thenReturn(stallsCol);
      when(() => stallsCol.doc('GH01')).thenReturn(stallDocRef);
      when(() => stallDocRef.get()).thenAnswer((_) async => _singleDocSnap('GH01', {
            'ten_gian_hang': 'Sạp Cô Ba',
          }));

      final cartSvc = CartApiService(firestore: db, firebaseAuth: auth);
      final added = await cartSvc.addToCart(
        maNguyenLieu: 'NL01',
        maGianHang: 'GH01',
        soLuong: 1,
      );
      expect(added.success, isTrue);
      final cart = await cartSvc.getCart();
      expect(cart.cart.tongTien, 220000);
    });
  });

  group('Multi-Role Workflow (Buyer, Seller, Shipper, Admin)', () {
    test('Buyer self-registers approved, Seller/Shipper register pending & Admin approves',
        () async {
      final db = _MockFirestore();
      final auth = _MockFirebaseAuth();
      final usersCol = _MockColRef();
      final stallsCol = _MockColRef();
      final sellerDocRef = _MockDocRef();
      final buyerDocRef = _MockDocRef();
      final newStallRef = _MockDocRef();
      final storage = _MockLocalStorage();
      final restAuth = _MockAuthService();
      final batch = _MockWriteBatch();

      when(() => db.collection('users')).thenReturn(usersCol);
      when(() => db.collection('stalls')).thenReturn(stallsCol);
      when(() => db.batch()).thenReturn(batch);
      when(() => batch.set<Map<String, dynamic>>(any(), any())).thenReturn(null);
      when(() => batch.update(any(), any())).thenReturn(null);
      when(() => batch.commit()).thenAnswer((_) async {});

      when(() => storage.saveToken(any())).thenAnswer((_) async => true);
      when(() => storage.saveUserData(any())).thenAnswer((_) async => true);
      when(() => storage.setBool(any(), any())).thenAnswer((_) async => true);
      when(() => storage.setString(any(), any())).thenAnswer((_) async => true);

      final fbSeller = _MockUser();
      final credSeller = _MockUserCred();
      when(() => credSeller.user).thenReturn(fbSeller);
      when(() => fbSeller.uid).thenReturn('SELLER_NEW_01');
      when(() => fbSeller.updateDisplayName(any())).thenAnswer((_) async {});
      when(() => fbSeller.getIdToken()).thenAnswer((_) async => 'tok_seller');
      when(() => auth.createUserWithEmailAndPassword(
            email: 'sapmoi@dngo.local',
            password: any(named: 'password'),
          )).thenAnswer((_) async => credSeller);
      when(() => usersCol.doc('SELLER_NEW_01')).thenReturn(sellerDocRef);
      when(() => sellerDocRef.set(any())).thenAnswer((_) async {});
      when(() => sellerDocRef.get()).thenAnswer((_) async => _singleDocSnap('SELLER_NEW_01', {
            'uid': 'SELLER_NEW_01',
            'role': 'nguoi_ban',
            'fullName': 'Cô Tư Bán Cá',
            'stallName': 'Sạp Cá Tươi Cô Tư',
            'marketId': 'DN01',
            'approved': false,
          }));
      when(() => stallsCol.doc('GH_SELLER')).thenReturn(newStallRef);

      final fbBuyer = _MockUser();
      final credBuyer = _MockUserCred();
      when(() => credBuyer.user).thenReturn(fbBuyer);
      when(() => fbBuyer.uid).thenReturn('BUYER_NEW_01');
      when(() => fbBuyer.updateDisplayName(any())).thenAnswer((_) async {});
      when(() => fbBuyer.getIdToken()).thenAnswer((_) async => 'tok_buyer');
      when(() => auth.createUserWithEmailAndPassword(
            email: 'khachmoi@dngo.local',
            password: any(named: 'password'),
          )).thenAnswer((_) async => credBuyer);
      when(() => usersCol.doc('BUYER_NEW_01')).thenReturn(buyerDocRef);
      when(() => buyerDocRef.set(any())).thenAnswer((_) async {});

      final fbDs = FirebaseAuthDataSource(
        firebaseAuth: auth,
        firestore: db,
        localStorage: storage,
      );
      final authRepo = AuthRepositoryImpl(
        restAuthService: restAuth,
        firebaseAuthDataSource: fbDs,
        isFirebaseReady: () => true,
      );

      final buyerUser = await authRepo.register(
        username: 'khachmoi',
        password: 'Password@123',
        fullName: 'Khách Mới',
        role: 'nguoi_mua',
      );
      expect(buyerUser.role, 'nguoi_mua');
      expect(buyerUser.isApproved, isTrue);

      final sellerUser = await authRepo.register(
        username: 'sapmoi',
        password: 'Password@123',
        fullName: 'Cô Tư Bán Cá',
        role: 'nguoi_ban',
        stallName: 'Sạp Cá Tươi Cô Tư',
        marketId: 'DN01',
      );
      expect(sellerUser.role, 'nguoi_ban');
      expect(sellerUser.isApproved, isFalse);

      // Admin duyệt tài khoản Seller -> tự động cấp mã sạp & approved = true
      final approvalDs = FirebaseAccountApprovalDataSource(firestore: db);
      await approvalDs.approveAccount('SELLER_NEW_01');
      verify(() => batch.set<Map<String, dynamic>>(newStallRef, any()))
          .called(1);
      verify(() => batch.update(sellerDocRef, any())).called(1);
      verify(() => batch.commit()).called(1);
    });

    test('Seller order confirm + Shipper accept/GPS/proof + Admin dispute resolve',
        () async {
      final db = _MockFirestore();
      final auth = _MockFirebaseAuth();
      final sellerUser = _MockUser();
      final shipperUser = _MockUser();
      final adminUser = _MockUser();

      final ordersCol = _MockColRef();
      final orderRef = _MockDocRef();
      final disputesCol = _MockColRef();
      final disputeRef = _MockDocRef();
      final disputesQuery = _MockQuery();

      final orderState = <String, dynamic>{
        'buyerId': 'BUYER_001',
        'buyerName': 'Anh An',
        'buyerPhone': '0911111111',
        'marketId': 'C01',
        'marketName': 'Chợ Bến Thành',
        'deliveryAddress': '12 Nguyễn Huệ, Q.1',
        'status': 'da_xac_nhan',
        'totalAmount': 250000,
        'paymentMethod': 'tien_mat',
        'codAmount': 250000,
        'stallIds': ['GH01'],
      };

      when(() => db.collection('orders')).thenReturn(ordersCol);
      when(() => ordersCol.doc('ORD_E2E')).thenReturn(orderRef);
      when(() => orderRef.update(any())).thenAnswer((inv) async {
        final patch = inv.positionalArguments.first as Map<Object?, Object?>;
        for (final entry in patch.entries) {
          if (entry.key is String && entry.value is! FieldValue) {
            orderState[entry.key as String] = entry.value;
          }
        }
      });
      when(() => orderRef.get()).thenAnswer(
        (_) async => _singleDocSnap('ORD_E2E', Map<String, dynamic>.from(orderState)),
      );

      when(() => auth.currentUser).thenReturn(sellerUser);
      when(() => sellerUser.uid).thenReturn('SELLER_001');
      final sellerOrderSvc = SellerOrderService(
        apiService: _MockApiService(),
        authService: _MockAuthService(),
        firestore: db,
        firebaseAuth: auth,
      );
      final confirmed = await sellerOrderSvc.confirmOrder('ORD_E2E');
      expect(confirmed.success, isTrue);
      final paid = await sellerOrderSvc.confirmVietQrPayment('ORD_E2E');
      expect(paid, isTrue);

      // 2. Shipper updates GPS and completes with proof photo
      when(() => auth.currentUser).thenReturn(shipperUser);
      when(() => shipperUser.uid).thenReturn('SHIPPER_001');
      when(() => shipperUser.displayName).thenReturn('Shipper Tường');
      when(() => shipperUser.email).thenReturn('shipper@dngo.local');

      final shipperDs = FirebaseShipperDataSource(
        firestore: db,
        auth: auth,
      );
      await shipperDs.updateShipperLocation(
        orderId: 'ORD_E2E',
        lat: 10.773,
        lng: 106.701,
      );
      final completed = await shipperDs.completeDelivery(
        orderId: 'ORD_E2E',
        codCollected: true,
        note: 'Giao tận tay',
        proofImageUrl: 'https://cdn.example/proof.jpg',
      );
      expect(completed.status, 'da_giao');
      expect(completed.codCollected, isTrue);

      // 3. Admin resolves buyer dispute
      when(() => auth.currentUser).thenReturn(adminUser);
      when(() => adminUser.uid).thenReturn('ADMIN_001');
      when(() => db.collection('disputes')).thenReturn(disputesCol);
      when(() => disputesCol.doc('DISP_1')).thenReturn(disputeRef);
      when(() => disputeRef.update(any())).thenAnswer((_) async {});
      when(() => disputesCol.limit(100)).thenReturn(disputesQuery);
      when(() => disputesQuery.get()).thenAnswer((_) async => _querySnap([
            _docSnap('DISP_1', {
              'orderId': 'ORD_E2E',
              'buyerId': 'BUYER_001',
              'reason': 'Cá không tươi',
              'status': 'cho_xu_ly',
            }),
          ]));

      final disputeSvc = DisputeService(firestore: db, auth: auth);
      await disputeSvc.resolveDispute(
        disputeId: 'DISP_1',
        approveRefund: true,
        resolutionNote: 'Đã duyệt hoàn tiền 100%',
      );
      final allDisputes = await disputeSvc.getAllDisputes();
      expect(allDisputes.single.orderId, 'ORD_E2E');
    });
  });
}
