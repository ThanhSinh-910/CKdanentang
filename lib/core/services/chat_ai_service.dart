import 'package:cloud_firestore/cloud_firestore.dart';
import '../config/app_config.dart';
import '../config/firebase_bootstrap.dart';
import '../dependency/injection.dart';
import '../models/chat_ai_model.dart';
import '../utils/app_logger.dart';
import '../utils/price_formatter.dart';
import 'api_service.dart';

class _CulinaryRecipe {
  final String id;
  final String title;
  final String image;
  final int servings;
  final int timeMinutes;
  final int caloriesPerServing;
  final int estimatedCostVnd;
  final List<String> tags;
  final List<String> keywords;
  final List<String> steps;
  final String tip;

  const _CulinaryRecipe({
    required this.id,
    required this.title,
    required this.image,
    required this.servings,
    required this.timeMinutes,
    required this.caloriesPerServing,
    required this.estimatedCostVnd,
    required this.tags,
    required this.keywords,
    required this.steps,
    required this.tip,
  });
}

class ChatAIService {
  final ApiService? _apiService;
  final FirebaseFirestore? _injectedFirestore;

  ChatAIService({
    ApiService? apiService,
    FirebaseFirestore? firestore,
  })  : _apiService = apiService ??
            (isDependencyRegistered<ApiService>() ? getIt<ApiService>() : null),
        _injectedFirestore = firestore;

  bool get _useFirestore =>
      _injectedFirestore != null || FirebaseBootstrap.isInitialized;

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  static const List<_CulinaryRecipe> _culinaryRecipes = [
    _CulinaryRecipe(
      id: 'MA_BBH',
      title: 'Bún bò Huế chuẩn vị',
      image: 'assets/img/product_bun_bo_hue.png',
      servings: 4,
      timeMinutes: 60,
      caloriesPerServing: 540,
      estimatedCostVnd: 150000,
      tags: ['truyen_thong', 'dam_da'],
      keywords: ['bò', 'giò', 'sả', 'bún', 'hành', 'huế'],
      steps: [
        'Sơ chế bắp bò với gừng, chần qua nước sôi rồi ninh cùng sả đập dập 35 phút cho mềm ngọt.',
        'Phi thơm sả băm với ớt màu tạo mùi đặc trưng, hòa chút mắm ruốc Huế lọc sạch cặn cho vào nồi nước dùng.',
        'Trụng bún sợi to qua nước sôi, xếp thịt bò thái lát mỏng, chả cua và hành tây thái mỏng lên trên.',
        'Chan nước dùng nóng hổi, ăn kèm rau muống bào, bắp chuối và chanh ớt tươi.',
      ],
      tip: 'Mẹo Chợ Hàn: Chọn bắp bò hoa có đường gân mảnh sẽ giòn ngọt, không bị bã khi hầm lâu.',
    ),
    _CulinaryRecipe(
      id: 'MA_CCCL',
      title: 'Canh chua cá lóc & Cá kho tộ',
      image: 'assets/img/product_ca_bong_lau.png',
      servings: 4,
      timeMinutes: 40,
      caloriesPerServing: 430,
      estimatedCostVnd: 135000,
      tags: ['gia_dinh', 'truyen_thong'],
      keywords: ['cá', 'cà chua', 'thơm', 'dứa', 'me', 'rau', 'canh chua'],
      steps: [
        'Cá lóc rửa sạch với muối & chanh để hết nhớt; cắt khúc giữa đem kho tộ cùng nước mắm, tiêu, hành tím 15 phút.',
        'Đầu và đuôi cá cho vào nước dùng me sôi cùng thơm (dứa) và cà chua bổ múi cau.',
        'Khi cá vừa chín tới, thả dọc mùng, đậu bắp, giá đỗ vào nấu thêm 2 phút rồi tắt bếp.',
        'Rắc ngò gai, ngò ôm và ớt lát lên mặt nồi canh; dọn kèm cá kho tộ rắc hành lá.',
      ],
      tip: 'Chỉ thả giá đỗ và rau thơm ngay khi tắt bếp để giữ trọn vị giòn mát và vitamin C.',
    ),
    _CulinaryRecipe(
      id: 'MA_GKSO',
      title: 'Gà kho sả ớt & Canh bí đao',
      image: 'assets/img/product_ga_kho_sa_ot.png',
      servings: 3,
      timeMinutes: 30,
      caloriesPerServing: 460,
      estimatedCostVnd: 115000,
      tags: ['gia_dinh', 'nhanh'],
      keywords: ['gà', 'đùi gà', 'sả', 'ớt', 'bí', 'kho'],
      steps: [
        'Đùi gà chặt miếng vừa ăn, ướp 15 phút với sả băm, tỏi, nước mắm ngon, chút đường thốt nốt và tiêu.',
        'Phi thơm phần sả còn lại cho vàng dậy mùi rồi cho gà vào đảo săn trên lửa lớn.',
        'Hạ lửa vừa rim liu riu 15 phút cho nước kho sánh áo đều miếng thịt gà.',
        'Nấu nhanh nồi canh bí đao bằm thịt hoặc hành ngò trong 8 phút để cân bằng vị đậm đà.',
      ],
      tip: 'Ướp thịt gà với nước cốt hành tỏi thay vì xác tỏi giúp khi rim lửa vừa không bị khét chảo.',
    ),
    _CulinaryRecipe(
      id: 'MA_TKT',
      title: 'Thịt kho trứng & Rau muống xào tỏi',
      image: 'assets/img/cart_product_1.png',
      servings: 4,
      timeMinutes: 45,
      caloriesPerServing: 560,
      estimatedCostVnd: 130000,
      tags: ['gia_dinh', 'truyen_thong'],
      keywords: ['thịt', 'ba rọi', 'heo', 'trứng', 'rau muống', 'tỏi'],
      steps: [
        'Thịt ba rọi cắt khúc vuông 3cm, chần sơ nước sôi rồi ướp hành tỏi băm, nước mắm và đường 20 phút.',
        'Thắng đường tạo màu cánh gián đẹp mắt, cho thịt vào xào săn rồi đổ nước dừa tươi (hoặc nước lọc) xâm xấp mặt thịt.',
        'Luộc trứng gà/trứng cút bóc vỏ thả vào kho lửa nhỏ 25 phút cho thấm vị.',
        'Rau muống chần nhanh nước sôi có chút muối, vớt ngâm nước đá rồi xào nhanh với tỏi đập dập lửa lớn.',
      ],
      tip: 'Ngâm rau muống qua nước đá ngay sau khi chần giúp cọng rau xanh mướt và giòn rụm.',
    ),
    _CulinaryRecipe(
      id: 'MA_EC',
      title: 'Ức gà áp chảo Eat Clean & Salad cà chua',
      image: 'assets/img/ingredient_product_1.png',
      servings: 2,
      timeMinutes: 20,
      caloriesPerServing: 310,
      estimatedCostVnd: 85000,
      tags: ['giam_can', 'nhanh'],
      keywords: ['ức gà', 'gà', 'eat clean', 'giảm cân', 'salad', 'cà chua', 'healthy'],
      steps: [
        'Phi lê ức gà khía nhẹ ca-rô, ướp muối hồng, tiêu đen, lá hương thảo và 1 thìa dầu olive trong 10 phút.',
        'Áp chảo lửa vừa mỗi mặt 3–4 phút cho xém vàng ngoài nhưng vẫn mọng nước bên trong.',
        'Thái cà chua Đà Lạt, dưa leo và rau xà lách trộn đều với sốt dầu giấm chanh mật ong.',
        'Cắt ức gà lát xéo xếp lên đĩa salad, ăn ngay khi còn ấm để giữ độ mềm.',
      ],
      tip: 'Không ấn mạnh miếng ức gà xuống chảo khi áp chảo để giữ nguyên nước ngọt tự nhiên của thịt.',
    ),
    _CulinaryRecipe(
      id: 'MA_CHAC',
      title: 'Cá hồi áp chảo sốt bơ tỏi & Rau củ',
      image: 'assets/img/seller_ingredient_fish1.png',
      servings: 2,
      timeMinutes: 18,
      caloriesPerServing: 390,
      estimatedCostVnd: 165000,
      tags: ['giam_can', 'nhanh'],
      keywords: ['cá hồi', 'cá', 'eat clean', 'omega', 'giảm cân', 'nhanh'],
      steps: [
        'Thấm khô phi lê cá hồi bằng khăn giấy, rắc muối tiêu đều hai mặt.',
        'Đặt mặt da xuống chảo chống dính nóng với chút dầu olive trong 3 phút đến khi da giòn rụm.',
        'Lật mặt còn lại, thêm tỏi đập dập, bơ lạt và vắt vài giọt chanh tươi rưới đều lên thân cá 2 phút.',
        'Áp chảo nhanh đậu que hoặc cà chua bi trên chảo dầu cá còn lại để ăn kèm.',
      ],
      tip: 'Thấm thật khô miếng cá hồi trước khi áp chảo là bí quyết giúp mặt da giòn như nhà hàng.',
    ),
    _CulinaryRecipe(
      id: 'MA_LHS',
      title: 'Lẩu hải sản Thái chua cay tụ họp',
      image: 'assets/img/ingredient_category_thuy_san-42d575.png',
      servings: 5,
      timeMinutes: 35,
      caloriesPerServing: 480,
      estimatedCostVnd: 240000,
      tags: ['lau_tiec'],
      keywords: ['lẩu', 'tôm', 'mực', 'hải sản', 'nấm', 'tiệc', 'cuối tuần'],
      steps: [
        'Hầm xương hoặc đầu tôm với sả, riềng, lá chanh, hành tím 20 phút tạo nước dùng ngọt thanh.',
        'Xào cà chua lấy màu đỏ tự nhiên rồi nêm gia vị lẩu Thái chua cay vừa khẩu vị gia đình.',
        'Rửa sạch tôm sú tươi, mực ống cắt khoanh, cá phi lê, nấm kim châm và rau cải/rau muống xếp ra đĩa.',
        'Đun sôi lăn tăn nồi nước lẩu tại bàn, nhúng hải sản vừa chín tới kèm bún tươi.',
      ],
      tip: 'Tôm sú tươi còn bơi/vỏ trong sẽ cho nước dùng ngọt tự nhiên, hạn chế nêm bột ngọt.',
    ),
    _CulinaryRecipe(
      id: 'MA_CHAY',
      title: 'Đậu hũ sốt cà chua & Nấm xào thanh đạm',
      image: 'assets/img/ingredient_category_rau_cu.png',
      servings: 2,
      timeMinutes: 20,
      caloriesPerServing: 270,
      estimatedCostVnd: 65000,
      tags: ['an_chay', 'nhanh', 'giam_can'],
      keywords: ['chay', 'đậu hũ', 'cà chua', 'nấm', 'rau', 'thanh đạm'],
      steps: [
        'Đậu hũ non/đậu khuôn cắt miếng vừa, chiên vàng đều các mặt cho thơm.',
        'Xào cà chua bằm nhuyễn với chút boa-rô, nước tương và đường phèn thành sốt sệt mịn.',
        'Cho đậu vào đảo nhẹ 5 phút cho sốt thấm đều rồi rắc hành ngò (hoặc boa-rô).',
        'Xào nhanh nấm đùi gà với dầu hào chay và tiêu xay làm món thứ hai đưa cơm.',
      ],
      tip: 'Chọn cà chua Đà Lạt chín đỏ mọng giúp phần sốt tự nhiên sánh đẹp mà không cần bột năng.',
    ),
    _CulinaryRecipe(
      id: 'MA_TC',
      title: 'Trứng chiên thịt bằm & Canh cải ngọt (15 phút)',
      image: 'assets/img/ingredient_product_2-46bf93.png',
      servings: 2,
      timeMinutes: 15,
      caloriesPerServing: 410,
      estimatedCostVnd: 75000,
      tags: ['nhanh', 'tiet_kiem'],
      keywords: ['trứng', 'thịt', 'bằm', 'nhanh', '15 phút', 'rẻ', 'tiết kiệm', 'cải'],
      steps: [
        'Phi thơm hành tím với thịt heo bằm, nêm chút nước mắm và tiêu xay cho thịt chín thơm.',
        'Đánh tan 4 quả trứng gà ta với hành lá cắt nhỏ rồi đổ ngập vào chảo thịt bằm trên lửa vừa.',
        'Chiên vàng giòn rìa và xốp mềm bên trong trong khoảng 4 phút.',
        'Trong lúc chiên trứng, đun sôi nồi nước nấu canh rau cải ngọt gừng đập dập mất đúng 5 phút.',
      ],
      tip: 'Thêm 1 thìa cà phê nước lọc vào bát trứng đánh giúp đĩa trứng chiên phồng mềm hơn.',
    ),
    _CulinaryRecipe(
      id: 'MA_TRMN',
      title: 'Tôm sú rim mặn ngọt & Canh rau ngót',
      image: 'assets/img/ingredient_category_thuy_san-42d575.png',
      servings: 3,
      timeMinutes: 25,
      caloriesPerServing: 380,
      estimatedCostVnd: 135000,
      tags: ['gia_dinh', 'nhanh'],
      keywords: ['tôm', 'rim', 'mặn ngọt', 'rau ngót', 'canh'],
      steps: [
        'Tôm sú cắt râu, rút chỉ lưng, ướp chút tỏi băm, nước mắm và đường 10 phút.',
        'Đảo tôm trên lửa lớn cho chuyển đỏ rồi hạ lửa rim sệt với tiêu xay và dầu hành.',
        'Vò nhẹ lá rau ngót nấu nhanh với nước luộc/thịt bằm để có bát canh mát thanh.',
      ],
      tip: 'Không đậy vung khi rim tôm giai đoạn cuối để lớp vỏ óng giòn và sốt quyện sát thân tôm.',
    ),
    _CulinaryRecipe(
      id: 'MA_BLL',
      title: 'Bò lúc lắc tiêu đen & Khoai tây áp chảo',
      image: 'assets/img/shop_product_1.png',
      servings: 3,
      timeMinutes: 25,
      caloriesPerServing: 495,
      estimatedCostVnd: 155000,
      tags: ['gia_dinh', 'nhanh'],
      keywords: ['bò', 'lúc lắc', 'cà chua', 'hành tây', 'tỏi'],
      steps: [
        'Thịt thăn bò cắt khối vuông 2cm, ướp dầu hào, xì dầu, tiêu đen và 1 thìa dầu ăn giữ mềm.',
        'Áp chảo khoai tây cắt múi trước, sau đó làm nóng chảo thật già để xào bò trên lửa lớn 2 phút.',
        'Thêm ớt chuông, hành tây và cà chua múi cau đảo nhanh 45 giây rồi tắt bếp.',
      ],
      tip: 'Ướp thịt bò với chút dầu ăn thay vì muối ngay từ đầu giúp thịt không bị ra nước khi xào.',
    ),
    _CulinaryRecipe(
      id: 'MA_MQ',
      title: 'Mì Quảng Tôm Thịt Trứng cút chuẩn Đà Nẵng',
      image: 'assets/img/product_bun_mang_vit.png',
      servings: 4,
      timeMinutes: 45,
      caloriesPerServing: 510,
      estimatedCostVnd: 145000,
      tags: ['truyen_thong', 'dam_da'],
      keywords: ['mì quảng', 'tôm', 'thịt', 'trứng', 'đà nẵng', 'bánh tráng'],
      steps: [
        'Thịt ba rọi và tôm sú ướp cùng củ nén giã nhỏ, nghệ tươi, nước mắm Nam Ô trong 20 phút.',
        'Xào săn hỗn hợp tôm thịt với dầu điều rồi thêm lượng nước dùng xâm xấp tạo nước nhưn sánh đậm.',
        'Thả trứng cút luộc vào rim thêm 10 phút.',
        'Trụng mì Quảng xếp ra tô, chan ít nước nhưn vừa ngập, rắc đậu phộng rang, bánh tráng nướng và rau sống.',
      ],
      tip: 'Dùng củ nén giã thơm thay cho tỏi thường là linh hồn tạo nên hương vị Mì Quảng phố biển.',
    ),
  ];

  static const List<Map<String, dynamic>> _fallbackCatalogIngredients = [
    {
      'ma_nguyen_lieu': 'NL01',
      'ten_nguyen_lieu': 'Đùi gà tươi thả vườn',
      'ten_nhom_nguyen_lieu': 'Thịt gia cầm',
      'ma_gian_hang': 'GH01',
      'gia_cuoi': 48000,
      'don_vi': 'Vỉ 500g',
      'hinh_anh': 'assets/img/ingredient_product_1.png',
    },
    {
      'ma_nguyen_lieu': 'NL02',
      'ten_nguyen_lieu': 'Trứng gà ta chọn lọc',
      'ten_nhom_nguyen_lieu': 'Trứng & Sữa',
      'ma_gian_hang': 'GH01',
      'gia_cuoi': 32000,
      'don_vi': 'Hộp 10 quả',
      'hinh_anh': 'assets/img/ingredient_product_2-46bf93.png',
    },
    {
      'ma_nguyen_lieu': 'NL03',
      'ten_nguyen_lieu': 'Thịt heo ba rọi rút sườn',
      'ten_nhom_nguyen_lieu': 'Thịt heo',
      'ma_gian_hang': 'GH02',
      'gia_cuoi': 75000,
      'don_vi': '500g',
      'hinh_anh': 'assets/img/cart_product_1.png',
    },
    {
      'ma_nguyen_lieu': 'NL04',
      'ten_nguyen_lieu': 'Bắp bò Úc tươi',
      'ten_nhom_nguyen_lieu': 'Thịt bò',
      'ma_gian_hang': 'GH02',
      'gia_cuoi': 95000,
      'don_vi': '500g',
      'hinh_anh': 'assets/img/shop_product_1.png',
    },
    {
      'ma_nguyen_lieu': 'NL05',
      'ten_nguyen_lieu': 'Tôm sú sống Chợ Hàn',
      'ten_nhom_nguyen_lieu': 'Thủy hải sản',
      'ma_gian_hang': 'GH03',
      'gia_cuoi': 110000,
      'don_vi': '500g',
      'hinh_anh': 'assets/img/ingredient_category_thuy_san-42d575.png',
    },
    {
      'ma_nguyen_lieu': 'NL06',
      'ten_nguyen_lieu': 'Cá lóc đồng tươi làm sạch',
      'ten_nhom_nguyen_lieu': 'Thủy hải sản',
      'ma_gian_hang': 'GH03',
      'gia_cuoi': 82000,
      'don_vi': 'Con ~800g',
      'hinh_anh': 'assets/img/seller_ingredient_fish1.png',
    },
    {
      'ma_nguyen_lieu': 'NL07',
      'ten_nguyen_lieu': 'Cà chua Đà Lạt sạch',
      'ten_nhom_nguyen_lieu': 'Rau củ quả',
      'ma_gian_hang': 'GH04',
      'gia_cuoi': 25000,
      'don_vi': '500g',
      'hinh_anh': 'assets/img/ingredient_category_rau_cu.png',
    },
    {
      'ma_nguyen_lieu': 'NL08',
      'ten_nguyen_lieu': 'Rau muống & Rau thơm tổng hợp',
      'ten_nhom_nguyen_lieu': 'Rau củ quả',
      'ma_gian_hang': 'GH04',
      'gia_cuoi': 18000,
      'don_vi': 'Combo 2 bó',
      'hinh_anh': 'assets/img/ingredient_category_rau_cu.png',
    },
    {
      'ma_nguyen_lieu': 'NL09',
      'ten_nguyen_lieu': 'Sả tươi, hành tím & gia vị kho',
      'ten_nhom_nguyen_lieu': 'Gia vị',
      'ma_gian_hang': 'GH04',
      'gia_cuoi': 15000,
      'don_vi': 'Gói 250g',
      'hinh_anh': 'assets/img/ingredient_category_gia_vi-122bd9.png',
    },
  ];

  static const Map<String, Map<String, dynamic>> _fallbackStalls = {
    'GH01': {'ten_gian_hang': 'Gia cầm cô Lan', 'vi_tri': 'Chợ Hàn • Sạp A12'},
    'GH02': {'ten_gian_hang': 'Thịt tươi chú Tư', 'vi_tri': 'Chợ Hàn • Sạp B04'},
    'GH03': {'ten_gian_hang': 'Hải sản Cửa Đại', 'vi_tri': 'Chợ Hàn • Sạp C02'},
    'GH04': {'ten_gian_hang': 'Vựa Rau Sạch Chú Bảy', 'vi_tri': 'Chợ Hàn • Sạp B05'},
  };

  /// Phân tích ngân sách (VNĐ) từ câu hỏi tiếng Việt (vd: "150k", "dưới 200 nghìn", "120.000đ").
  static int? extractBudgetVnd(String query) {
    final normalized = query.toLowerCase();

    final trMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:tr|triệu|trieu)\b',
    ).firstMatch(normalized);
    if (trMatch != null) {
      final val = double.tryParse(trMatch.group(1)!.replaceAll(',', '.'));
      if (val != null && val > 0) return (val * 1000000).round();
    }

    final kMatch = RegExp(
      r'(\d+(?:[.,]\d+)?)\s*(?:k|nghìn|nghin|ngàn|ngan)\b',
    ).firstMatch(normalized);
    if (kMatch != null) {
      final val = double.tryParse(kMatch.group(1)!.replaceAll(',', '.'));
      if (val != null && val > 0) return (val * 1000).round();
    }

    final dotMatch = RegExp(r'(\d{1,3}(?:[.,]\d{3})+)').firstMatch(normalized);
    if (dotMatch != null) {
      final digits = dotMatch.group(1)!.replaceAll(RegExp(r'[.,]'), '');
      final val = int.tryParse(digits);
      if (val != null && val >= 10000) return val;
    }

    final plainMatch = RegExp(r'\b(\d{5,7})\b').firstMatch(normalized);
    if (plainMatch != null) {
      return int.tryParse(plainMatch.group(1)!);
    }

    return null;
  }

  /// Phân tích số người ăn từ câu hỏi (vd: "4 người", "2 suất", "gia đình").
  static int? extractServings(String query) {
    final normalized = query.toLowerCase();
    final match = RegExp(
      r'(\d{1,2})\s*(?:người|nguoi|suất|suat|khẩu phần|khau phan|phần|phan)',
    ).firstMatch(normalized);
    if (match != null) {
      final count = int.tryParse(match.group(1)!);
      if (count != null && count >= 1 && count <= 20) return count;
    }
    if (normalized.contains('gia đình') || normalized.contains('gia dinh')) {
      return 4;
    }
    return null;
  }

  /// Nhận diện mục tiêu bữa ăn: 'giam_can', 'an_chay', 'lau_tiec', 'nhanh'.
  static String? detectDietaryGoal(String query) {
    final q = query.toLowerCase();
    if (_containsAny(q, const [
      'giảm cân',
      'giam can',
      'healthy',
      'eat clean',
      'ít dầu',
      'it dau',
      'salad',
      'ức gà',
      'uc ga',
      'calo',
    ])) {
      return 'giam_can';
    }
    if (_containsAny(q, const [
      'ăn chay',
      'an chay',
      'đồ chay',
      'do chay',
      'thuần chay',
      'thanh đạm',
    ])) {
      return 'an_chay';
    }
    if (_containsAny(q, const [
      'lẩu',
      'lau',
      'tiệc',
      'tiec',
      'cuối tuần',
      'cuoi tuan',
      'nướng',
      'nuong',
    ])) {
      return 'lau_tiec';
    }
    if (_containsAny(q, const [
      'nhanh',
      '15 phút',
      '15 phut',
      'bận rộn',
      'ban ron',
      'đơn giản',
      'don gian',
    ])) {
      return 'nhanh';
    }
    return null;
  }

  static bool _containsAny(String source, List<String> terms) =>
      terms.any(source.contains);

  /// Gửi tin nhắn chat đến AI (ưu tiên Firestore + Tri thức ẩm thực DNGO + Memory đa lượt)
  Future<ChatAIResponse> sendMessage({
    required String message,
    String? conversationId,
    List<Map<String, dynamic>> history = const [],
  }) async {
    if (_useFirestore) {
      return _answerWithCulinaryRag(
        message: message,
        conversationId:
            conversationId ?? 'ai_${DateTime.now().millisecondsSinceEpoch}',
        history: history,
      );
    }

    // Nếu không có backend REST thật hoặc chạy offline thuần, ưu tiên trả lời bằng engine ẩm thực cục bộ trước
    try {
      final body = {
        'message': message,
        if (conversationId != null) 'conversation_id': conversationId,
        if (history.isNotEmpty) 'history': history,
      };

      if (AppConfig.enableApiLogging) {
        AppLogger.info(
          '🔍 [ChatAIService] Sending message (conversationId: $conversationId)',
        );
      }

      final dio = _apiService?.dio ?? getIt<ApiService>().dio;
      final response = await dio.post(
        '/chat/chat',
        data: body,
      );

      final result = ChatAIResponse.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
      return result;
    } catch (_) {
      return _answerWithCulinaryRag(
        message: message,
        conversationId:
            conversationId ?? 'ai_local_${DateTime.now().millisecondsSinceEpoch}',
        history: history,
        allowFirestoreQuery: false,
      );
    }
  }

  Future<ChatAIResponse> _answerWithCulinaryRag({
    required String message,
    required String conversationId,
    required List<Map<String, dynamic>> history,
    bool allowFirestoreQuery = true,
  }) async {
    final query = message.trim().toLowerCase();
    final historyContextText = history
        .map((h) => (h['content'] ?? '').toString())
        .join('\n')
        .toLowerCase();

    final isFollowUpRecipe = _containsAny(query, const [
      'cách nấu',
      'cach nau',
      'hướng dẫn',
      'huong dan',
      'chi tiết',
      'chi tiet',
      'nấu như nào',
      'làm sao',
      'các bước',
      'bước làm',
    ]);
    final isSwitchMenu = _containsAny(query, const [
      'đổi món',
      'doi mon',
      'món khác',
      'mon khac',
      'thực đơn khác',
      'thuc don khac',
      'gợi ý khác',
    ]);
    final isCalorieAsk = _containsAny(query, const [
      'calo',
      'dinh dưỡng',
      'dinh duong',
      'năng lượng',
      'bao nhiêu kcal',
    ]);
    final isFridgeMode = _containsAny(query, const [
      'tủ lạnh',
      'tu lanh',
      'có sẵn',
      'co san',
      'trong nhà có',
      'nấu gì với',
    ]);
    final isLowBudgetShift = _containsAny(query, const [
      'rẻ hơn',
      're hon',
      'giảm ngân sách',
      'tiết kiệm',
      'tầm 100k',
    ]);

    var budgetVnd = extractBudgetVnd(query) ?? extractBudgetVnd(historyContextText);
    if (isLowBudgetShift && extractBudgetVnd(query) == null) {
      budgetVnd = 100000;
    }
    final servings =
        extractServings(query) ?? extractServings(historyContextText);
    final goal =
        detectDietaryGoal(query) ?? detectDietaryGoal(historyContextText);

    // 1. Nạp danh mục thực tế từ Firestore (nếu khả dụng) + fallback danh mục Chợ Hàn
    List<Map<String, dynamic>> allDishes = [];
    List<Map<String, dynamic>> allIngs = [];
    Map<String, Map<String, dynamic>> stallsById = Map.from(_fallbackStalls);

    if (allowFirestoreQuery && _useFirestore) {
      try {
        final snaps = await Future.wait([
          _firestore.collection('dishes').limit(40).get(),
          _firestore.collection('ingredients').limit(65).get(),
          _firestore.collection('stalls').limit(20).get(),
        ]).timeout(const Duration(seconds: 4));
        final dishSnap = snaps[0];
        final ingSnap = snaps[1];
        final stallSnap = snaps[2];

        if (stallSnap.docs.isNotEmpty) {
          stallsById = {
            ..._fallbackStalls,
            for (final doc in stallSnap.docs) doc.id: doc.data(),
          };
        }

        allDishes = dishSnap.docs.map((d) {
          final raw = Map<String, dynamic>.from(d.data());
          raw['ma_mon_an'] = (raw['ma_mon_an'] ?? d.id).toString();
          return raw;
        }).toList();

        allIngs = ingSnap.docs.map((d) {
          final raw = Map<String, dynamic>.from(d.data());
          raw['ma_nguyen_lieu'] = (raw['ma_nguyen_lieu'] ?? d.id).toString();
          return raw;
        }).toList();
      } catch (e) {
        AppLogger.warning('⚠️ [ChatAIService] Firestore read fallback: $e');
      }
    }

    if (allIngs.isEmpty) {
      allIngs = _fallbackCatalogIngredients
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }

    // 2. Xác định món trước đó trong history (phục vụ hỏi cách nấu chi tiết / đổi món)
    _CulinaryRecipe? previousRecipe;
    for (final h in history.reversed) {
      if ((h['role'] ?? '') == 'assistant') {
        final txt = (h['content'] ?? '').toString().toLowerCase();
        for (final r in _culinaryRecipes) {
          if (txt.contains(r.title.toLowerCase())) {
            previousRecipe = r;
            break;
          }
        }
        if (previousRecipe != null) break;
      }
    }

    final tokens = query
        .split(RegExp(r'[\s,.;!?]+'))
        .where((t) => t.length >= 2)
        .toList();

    // 3. Chấm điểm món ăn trong cơ sở tri thức ẩm thực
    final firestoreDishText = allDishes
        .map((d) => (d['ten_mon_an'] ?? '').toString().toLowerCase())
        .join(' | ');
    final scoredRecipes = _culinaryRecipes.map((r) {
      var score = 0;
      final hay = '${r.title} ${r.keywords.join(' ')}'.toLowerCase();
      for (final kw in r.keywords) {
        if (query.contains(kw)) score += 6;
      }
      score += tokens.where(hay.contains).length * 2;
      if (firestoreDishText.isNotEmpty &&
          r.keywords.any((kw) => kw.length >= 4 && firestoreDishText.contains(kw))) {
        score += 5;
      }
      if (goal != null && r.tags.contains(goal)) score += 7;
      if (servings != null && (r.servings - servings).abs() <= 1) score += 2;
      if (budgetVnd != null && r.estimatedCostVnd <= budgetVnd) score += 3;
      if (isSwitchMenu && previousRecipe != null && r.id == previousRecipe.id) {
        score -= 50;
      }
      return (recipe: r, score: score);
    }).toList()
      ..sort((a, b) => b.score.compareTo(a.score));

    final _CulinaryRecipe primaryRecipe =
        (isFollowUpRecipe && !isSwitchMenu && previousRecipe != null &&
                !_hasExplicitRecipeKeyword(query))
            ? previousRecipe
            : scoredRecipes.first.recipe;

    final secondaryRecipe = scoredRecipes
        .where((e) => e.recipe.id != primaryRecipe.id)
        .first
        .recipe;

    // 4. Khớp nguyên liệu thật từ Firestore/Catalog dựa trên món đang chọn + query của user
    final recipeWords = [
      ...primaryRecipe.keywords,
      ...tokens,
    ].map((w) => w.toLowerCase()).toSet();

    final scoredIngs = allIngs.map((i) {
      final text =
          '${i['ten_nguyen_lieu'] ?? ''} ${i['ten_nhom_nguyen_lieu'] ?? ''}'
              .toLowerCase();
      var score = recipeWords.where(text.contains).length * 4;
      if (goal == 'giam_can') {
        if (_containsAny(text, ['gà', 'cá', 'rau', 'cà chua', 'trứng'])) {
          score += 3;
        }
        if (_containsAny(text, ['ba rọi', 'ba chỉ'])) score -= 2;
      } else if (goal == 'an_chay') {
        if (_containsAny(text, ['thịt', 'bò', 'heo', 'gà', 'tôm', 'cá'])) {
          score -= 10;
        }
        if (_containsAny(text, ['rau', 'cà chua', 'nấm', 'đậu'])) {
          score += 6;
        }
      }
      // Trong chế độ tủ lạnh có sẵn: ưu tiên nguyên liệu CÒN THIẾU (không lặp nguyên liệu user đã có)
      if (isFridgeMode && tokens.any((t) => t.length >= 2 && text.contains(t))) {
        score -= 3;
      }
      final price = _parseNum(i['gia_cuoi'] ?? i['gia_goc']);
      return (item: i, score: score, price: price);
    }).toList()
      ..sort((a, b) {
        final cmp = b.score.compareTo(a.score);
        if (cmp != 0) return cmp;
        return a.price.compareTo(b.price);
      });

    final matchedIngs = <Map<String, dynamic>>[];
    double estimatedTotal = 0;
    final maxItems = (servings != null && servings >= 4) ? 5 : 4;

    if (budgetVnd != null) {
      for (final c in scoredIngs) {
        if (matchedIngs.length >= maxItems) break;
        if (c.price <= 0) continue;
        if (estimatedTotal + c.price <= budgetVnd) {
          matchedIngs.add(c.item);
          estimatedTotal += c.price;
        }
      }
      if (matchedIngs.isEmpty) {
        for (final c in scoredIngs.take(3)) {
          matchedIngs.add(c.item);
          estimatedTotal += c.price;
        }
      }
    } else {
      for (final c in scoredIngs.take(maxItems)) {
        matchedIngs.add(c.item);
        estimatedTotal += c.price;
      }
    }

    // Gắn 1 món ăn đại diện (khớp Firestore nếu có) để bảo toàn cấu trúc single suggestion
    final monAnSuggestions = <MonAnSuggestion>[
      MonAnSuggestion(
        maMonAn: _findMatchingDishId(allDishes, primaryRecipe),
        tenMonAn: _findMatchingDishTitle(allDishes, primaryRecipe),
        hinhAnh: primaryRecipe.image,
      ),
    ];

    final nguyenLieuSuggestions = matchedIngs.map((i) {
      final maNl = (i['ma_nguyen_lieu'] ?? '').toString();
      final stallId =
          (i['ma_gian_hang'] ?? i['stall_id'] ?? 'GH01').toString();
      final stall = stallsById[stallId] ?? _fallbackStalls['GH01']!;
      final price = (i['gia_cuoi'] ?? i['gia_goc'] ?? 0).toString();
      final donVi = (i['don_vi'] ?? 'Phần').toString();

      return NguyenLieuSuggestion(
        maNguyenLieu: maNl,
        tenNguyenLieu: (i['ten_nguyen_lieu'] ?? '').toString(),
        donVi: donVi,
        dinhLuong: '1',
        hinhAnh: i['hinh_anh']?.toString(),
        gianHangSuggest: GianHangSuggest(
          maGianHang: stallId,
          tenGianHang: (stall['ten_gian_hang'] ?? 'Gian hàng DNGO').toString(),
          viTri: (stall['vi_tri'] ?? 'Chợ Hàn').toString(),
          gia: price,
          donViBan: donVi,
          soLuong: 1,
        ),
        actions: NguyenLieuActions(
          canViewDetail: true,
          canAddToCart: true,
          detailEndpoint: '/api/buyer/nguyen-lieu/$maNl',
          addToCartEndpoint: '/api/buyer/cart/items',
        ),
      );
    }).toList();

    final replyText = _composeStructuredReply(
      primary: primaryRecipe,
      secondary: isFollowUpRecipe ? null : secondaryRecipe,
      ingredients: nguyenLieuSuggestions,
      estimatedTotal: estimatedTotal,
      budgetVnd: budgetVnd,
      servings: servings ?? primaryRecipe.servings,
      goal: goal,
      isFollowUpRecipe: isFollowUpRecipe,
      isCalorieAsk: isCalorieAsk,
      isFridgeMode: isFridgeMode,
    );

    return ChatAIResponse(
      success: true,
      responseType: 'suggestions',
      message: replyText,
      suggestions: ChatSuggestions(
        monAn: monAnSuggestions,
        nguyenLieu: nguyenLieuSuggestions,
      ),
      conversationId: conversationId,
    );
  }

  bool _hasExplicitRecipeKeyword(String query) {
    return _culinaryRecipes.any(
      (r) => r.keywords.any((k) => k.length >= 3 && query.contains(k)),
    );
  }

  String _findMatchingDishId(
    List<Map<String, dynamic>> firestoreDishes,
    _CulinaryRecipe recipe,
  ) {
    for (final d in firestoreDishes) {
      final name = (d['ten_mon_an'] ?? '').toString().toLowerCase();
      if (recipe.keywords.any((k) => name.contains(k))) {
        return (d['ma_mon_an'] ?? recipe.id).toString();
      }
    }
    return recipe.id;
  }

  String _findMatchingDishTitle(
    List<Map<String, dynamic>> firestoreDishes,
    _CulinaryRecipe recipe,
  ) {
    for (final d in firestoreDishes) {
      final rawTitle = (d['ten_mon_an'] ?? '').toString();
      final lower = rawTitle.toLowerCase();
      if (recipe.keywords.any((k) => k.length >= 3 && lower.contains(k))) {
        return rawTitle;
      }
    }
    return recipe.title;
  }

  String _composeStructuredReply({
    required _CulinaryRecipe primary,
    required _CulinaryRecipe? secondary,
    required List<NguyenLieuSuggestion> ingredients,
    required double estimatedTotal,
    required int? budgetVnd,
    required int servings,
    required String? goal,
    required bool isFollowUpRecipe,
    required bool isCalorieAsk,
    required bool isFridgeMode,
  }) {
    final goalLabel = switch (goal) {
      'giam_can' => 'Eat Clean / Giảm cân',
      'an_chay' => 'Thanh đạm / Ăn chay',
      'lau_tiec' => 'Lẩu & Tụ họp cuối tuần',
      'nhanh' => 'Nấu nhanh 15 phút',
      _ => null,
    };

    final buf = StringBuffer();
    if (isFollowUpRecipe) {
      buf.writeln('👨‍🍳 **Công thức chi tiết: ${primary.title}**');
    } else if (isCalorieAsk) {
      buf.writeln('🥗 **Phân tích dinh dưỡng: ${primary.title}**');
    } else if (isFridgeMode) {
      buf.writeln('🧊 **Tận dụng đồ có sẵn + Đi chợ bù cho: ${primary.title}**');
    } else {
      buf.writeln('🍲 **Gợi ý Bếp AI DNGO: ${primary.title}**');
    }

    final meta = <String>[
      '$servings người',
      '${primary.timeMinutes} phút',
      '~${primary.caloriesPerServing} kcal/suất',
      if (goalLabel != null) goalLabel,
      if (budgetVnd != null)
        'Ngân sách ${PriceFormatter.formatPrice(budgetVnd.toDouble())}',
    ];
    buf.writeln('⏱️ ${meta.join(' • ')}\n');

    if (isCalorieAsk) {
      final totalKcal = primary.caloriesPerServing * servings;
      buf
        ..writeln(
          '• Năng lượng ước tính: **${primary.caloriesPerServing} kcal/người** (Tổng mâm $servings người: ~$totalKcal kcal).',
        )
        ..writeln(
          '• Cân bằng nhóm chất với đạm tươi tại sạp + rau xanh giải ngấy.\n',
        );
    }

    buf.writeln('**Các bước thực hiện:**');
    for (var i = 0; i < primary.steps.length; i++) {
      buf.writeln('${i + 1}. ${primary.steps[i]}');
    }
    buf.writeln('\n💡 ${primary.tip}\n');

    if (secondary != null) {
      buf.writeln('✨ *Lựa chọn thay thế khác:* ${secondary.title}\n');
    }

    if (ingredients.isNotEmpty) {
      buf.writeln('🥬 **Nguyên liệu đang có trên Chợ DNGO:**');
      for (final ing in ingredients) {
        final price = double.tryParse(ing.gianHangSuggest?.gia ?? '0') ?? 0;
        final stall = ing.gianHangSuggest?.tenGianHang ?? 'Gian hàng DNGO';
        buf.writeln(
          '• ${ing.tenNguyenLieu} — ${PriceFormatter.formatPrice(price)}/${ing.donVi ?? 'Phần'} ($stall)',
        );
      }
      buf.write(
        '💰 Tổng giỏ đề xuất: **${PriceFormatter.formatPrice(estimatedTotal)}**${budgetVnd != null && estimatedTotal <= budgetVnd ? ' (đạt ngân sách)' : ''}',
      );
    }

    return buf.toString().trim();
  }

  static double _parseNum(dynamic raw) {
    if (raw is num) return raw.toDouble();
    return double.tryParse(raw?.toString() ?? '') ?? 0.0;
  }
}
