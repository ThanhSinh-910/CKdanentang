import 'dart:convert';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dio/dio.dart';
import '../config/firebase_bootstrap.dart';
import '../dependency/injection.dart';
import 'ai_gateway_service.dart';
import 'dispute_service.dart';

/// Báo cáo tóm tắt điều hành hoặc thu thuế chợ bằng AI cho Ban Quản Lý.
class AdminExecutiveSummaryResult {
  final String headline;
  final List<String> highlights;
  final List<String> risks;
  final List<String> recommendedActions;
  final String sourceLabel;
  final String modelName;

  const AdminExecutiveSummaryResult({
    required this.headline,
    required this.highlights,
    required this.risks,
    required this.recommendedActions,
    required this.sourceLabel,
    required this.modelName,
  });
}

/// Câu trả lời của Trợ lý Ban Quản Lý Chợ (Admin Copilot).
class AdminCopilotReply {
  final String answer;
  final List<String> citedMetrics;
  final List<String> followUpQuestions;
  final String sourceLabel;
  final String modelName;

  const AdminCopilotReply({
    required this.answer,
    required this.citedMetrics,
    required this.followUpQuestions,
    required this.sourceLabel,
    required this.modelName,
  });
}

/// Kết quả AI đánh giá bằng chứng tranh chấp đồ tươi sống trong 2 giờ.
class DisputeAiAnalysisResult {
  final String severity; // 'cao' | 'trung_binh' | 'thap'
  final String recommendedAction; // 'approve_refund' | 'partial_or_review' | 'reject'
  final int recommendedRefundPercent;
  final String reasoning;
  final String evidenceAssessment;
  final String suggestedResolutionNote;
  final String buyerMessageDraft;
  final String sourceLabel;
  final String modelName;

  const DisputeAiAnalysisResult({
    required this.severity,
    required this.recommendedAction,
    required this.recommendedRefundPercent,
    required this.reasoning,
    required this.evidenceAssessment,
    required this.suggestedResolutionNote,
    required this.buyerMessageDraft,
    required this.sourceLabel,
    required this.modelName,
  });

  String get severityLabel {
    switch (severity) {
      case 'cao':
        return 'Mức độ cao';
      case 'thap':
        return 'Mức độ thấp';
      default:
        return 'Mức độ trung bình';
    }
  }

  String get actionLabel {
    switch (recommendedAction) {
      case 'approve_refund':
        return 'Nên duyệt hoàn tiền';
      case 'reject':
        return 'Chưa đủ cơ sở hoàn';
      default:
        return 'Cần đối chiếu thêm / hoàn 1 phần';
    }
  }
}

/// Dịch vụ AI thực tế cho Ban Quản Lý Chợ (3 tính năng Đợt 2) dùng chung `AiGatewayService`.
class AdminAiService {
  final AiGatewayService _gateway;
  final FirebaseFirestore? _injectedFirestore;
  final Dio _imageDio;

  AdminAiService({
    AiGatewayService? gateway,
    FirebaseFirestore? firestore,
    Dio? imageDio,
  })  : _gateway = gateway ??
            (isDependencyRegistered<AiGatewayService>()
                ? getIt<AiGatewayService>()
                : AiGatewayService()),
        _injectedFirestore = firestore,
        _imageDio = imageDio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 6),
              receiveTimeout: const Duration(seconds: 6),
              sendTimeout: const Duration(seconds: 6),
            ));

  FirebaseFirestore? get _firestore {
    if (_injectedFirestore != null) return _injectedFirestore;
    if (FirebaseBootstrap.isInitialized) return FirebaseFirestore.instance;
    return null;
  }

  /// 1. Tóm tắt điều hành Chợ & Phân tích thu thuế bằng AI.
  Future<AdminExecutiveSummaryResult> generateExecutiveSummary({
    required String marketName,
    required int activeSellers,
    required int lockedSellers,
    required int ordersToday,
    required int pendingApprovals,
    required int openDisputes,
    String? taxMonth,
    double? taxExpected,
    double? taxCollected,
    int? unpaidStallCount,
    List<String> unpaidStallNames = const [],
  }) async {
    final isTaxMode = taxMonth != null && taxExpected != null;
    final systemPrompt = '''
Bạn là Cố vấn Điều hành Chợ truyền thống DNGO cho Ban Quản Lý Chợ.
Chỉ phân tích dựa trên các số liệu thực tế được cung cấp (tuyệt đối không tự bịa con số mới).
Trả về DUY NHẤT JSON chuẩn:
{
  "headline": "Kết luận điều hành 1 câu súc tích",
  "highlights": ["Điểm sáng 1", "Điểm sáng 2"],
  "risks": ["Rủi ro / tồn đọng 1", "Rủi ro 2"],
  "recommended_actions": ["Đề xuất hành động 1", "Đề xuất hành động 2", "Đề xuất hành động 3"]
}
''';

    final taxRatio = (taxExpected != null && taxExpected > 0 && taxCollected != null)
        ? (taxCollected / taxExpected * 100).toStringAsFixed(1)
        : null;
    final unpaidPreview = unpaidStallNames.isEmpty
        ? 'Không rõ danh sách'
        : unpaidStallNames.take(8).join(', ');

    final prompt = '''
Chợ: $marketName
Số liệu vận hành hiện tại:
- Tiểu thương đang hoạt động: $activeSellers | Đang bị khóa: $lockedSellers
- Đơn hàng hôm nay: $ordersToday
- Hồ sơ đối tác chờ duyệt: $pendingApprovals
- Khiếu nại tươi sống đang mở: $openDisputes
${isTaxMode ? '''
Số liệu thu thuế kỳ $taxMonth:
- Tổng phải thu: ${taxExpected.round()}đ | Đã thu: ${(taxCollected ?? 0).round()}đ (${taxRatio ?? '0'}%)
- Số sạp chưa đóng thuế: ${unpaidStallCount ?? unpaidStallNames.length} ($unpaidPreview)
Hãy tập trung trọng tâm phân tích tiến độ thu thuế & đôn đốc thu hồi công nợ sạp chưa đóng.
''' : 'Hãy tóm tắt tình hình vận hành chợ hôm nay và nêu việc Ban Quản Lý cần ưu tiên xử lý.'}
''';

    final res = await _gateway.generateContent(
      systemPrompt: systemPrompt,
      prompt: prompt,
      jsonMode: true,
    );

    final map = _extractJsonMap(res.text);
    final headline = (map['headline'] ?? '').toString().trim();
    final highlights = _extractList(map['highlights'], maxItems: 3);
    final risks = _extractList(map['risks'], maxItems: 3);
    final actions = _extractList(map['recommended_actions'], maxItems: 4);

    return AdminExecutiveSummaryResult(
      headline: headline.isNotEmpty
          ? headline
          : (isTaxMode
              ? 'Báo cáo tiến độ thu thuế $taxMonth - $marketName'
              : 'Tổng quan điều hành $marketName'),
      highlights: highlights.isNotEmpty
          ? highlights
          : [
              'Hiện có $activeSellers tiểu thương đang hoạt động và $ordersToday đơn trong ngày.',
            ],
      risks: risks.isNotEmpty
          ? risks
          : [
              if (openDisputes > 0) '$openDisputes khiếu nại tươi sống cần giải quyết trong 2 giờ.',
              if (pendingApprovals > 0) '$pendingApprovals hồ sơ đối tác đang chờ phê duyệt.',
            ],
      recommendedActions: actions.isNotEmpty
          ? actions
          : const [
              'Ưu tiên rà soát các khiếu nại mở mới để đảm bảo cam kết hoàn tiền 2 giờ.',
              'Kiểm tra và duyệt sớm hồ sơ tiểu thương/shipper đủ điều kiện.',
            ],
      sourceLabel: res.channel.displayLabel,
      modelName: res.model,
    );
  }

  /// 2. Admin Copilot Hỏi-Đáp trực tiếp trên dữ liệu Firestore thực tế của chợ.
  Future<AdminCopilotReply> askMarketCopilot({
    required String question,
    List<AiChatTurn> history = const [],
    String? marketContextHint,
  }) async {
    final snapshotText = await _loadLiveMarketSnapshot();

    final systemPrompt = '''
Bạn là Trợ lý Ban Quản Lý Chợ DNGO (Admin Copilot).
Trả lời bằng tiếng Việt chính xác, ngắn gọn, có số liệu cụ thể dựa trên DỮ LIỆU THỰC TẾ của chợ bên dưới. Nếu dữ liệu nào không có, nói rõ "chưa có dữ liệu" chứ KHÔNG bịa số liệu.
Trả về DUY NHẤT JSON chuẩn:
{
  "answer": "Câu trả lời chi tiết rõ ràng bằng tiếng Việt",
  "cited_metrics": ["Số liệu trích dẫn 1", "Số liệu trích dẫn 2"],
  "follow_up_questions": ["Câu hỏi gợi ý tiếp 1", "Câu hỏi gợi ý tiếp 2"]
}

${marketContextHint != null && marketContextHint.trim().isNotEmpty ? 'NGỮ CẢNH HIỆN TẠI TRÊN MÀN HÌNH:\n$marketContextHint\n' : ''}
$snapshotText
''';

    final res = await _gateway.generateContent(
      systemPrompt: systemPrompt,
      prompt: question.trim(),
      history: history,
      jsonMode: true,
    );

    final map = _extractJsonMap(res.text);
    final answer = (map['answer'] ?? '').toString().trim();
    final cited = _extractList(map['cited_metrics'], maxItems: 4);
    final followUps = _extractList(map['follow_up_questions'], maxItems: 3);

    return AdminCopilotReply(
      answer: answer.isNotEmpty ? answer : res.text.trim(),
      citedMetrics: cited,
      followUpQuestions: followUps.isNotEmpty
          ? followUps
          : const [
              'Sạp nào đang có khiếu nại hoặc đơn bị tồn?',
              'Tóm tắt tình hình duyệt đối tác mới tuần này?',
            ],
      sourceLabel: res.channel.displayLabel,
      modelName: res.model,
    );
  }

  /// 3. Phân tích tranh chấp đồ tươi sống trong 2 giờ (hỗ trợ Multimodal ảnh đối chứng).
  Future<DisputeAiAnalysisResult> analyzeFreshFoodDispute({
    required DisputeEntity dispute,
    Uint8List? evidenceImageBytes,
    String evidenceMimeType = 'image/jpeg',
  }) async {
    var finalBytes = evidenceImageBytes;
    var finalMime = evidenceMimeType;
    if (finalBytes == null &&
        dispute.evidenceImageUrl != null &&
        dispute.evidenceImageUrl!.trim().isNotEmpty) {
      final downloaded = await _tryDownloadEvidenceImage(
        dispute.evidenceImageUrl!.trim(),
      );
      if (downloaded != null) {
        finalBytes = downloaded.bytes;
        finalMime = downloaded.mimeType;
      }
    }

    final hasImage = finalBytes != null && finalBytes.isNotEmpty;
    final systemPrompt = '''
Bạn là Trợ lý AI hỗ trợ Ban Quản Lý Chợ DNGO thẩm định khiếu nại thực phẩm tươi sống (cam kết 2 giờ).
Vai trò: Đánh giá khách quan mức độ rủi ro & đề xuất phương án để Quản lý chợ quyết định (KHÔNG tự động hoàn tiền).
Trả về DUY NHẤT JSON chuẩn:
{
  "severity": "cao" | "trung_binh" | "thap",
  "recommended_action": "approve_refund" | "partial_or_review" | "reject",
  "recommended_refund_percent": 100,
  "reasoning": "Phân tích ngắn gọn lý do dựa trên mô tả + bằng chứng (2 câu)",
  "evidence_assessment": "Nhận xét về ảnh đối chứng / độ xác thực",
  "suggested_resolution_note": "Mẫu biên bản kết luận BQL chuyên nghiệp để ghi vào hệ thống",
  "buyer_message_draft": "Tin nhắn phản hồi lịch sự gửi khách hàng"
}
''';

    final prompt = '''
Mã đơn hàng: #${dispute.orderId}
Khách hàng: ${dispute.buyerName}
Trạng thái hiện tại: ${dispute.statusLabel}
Giá trị yêu cầu hoàn: ${dispute.refundAmount.round()}đ
Lý do khiếu nại: ${dispute.reason}
Mô tả chi tiết: ${dispute.description.isEmpty ? 'Không có mô tả thêm' : dispute.description}
${hasImage ? 'Có đính kèm ẢNH ĐỐI CHỨNG trực tiếp để thẩm định.' : 'Không tải được ảnh đối chứng (hãy đánh giá theo mô tả và nhắc BQL xác minh ảnh nếu cần).'}
''';

    final res = await _gateway.generateContent(
      systemPrompt: systemPrompt,
      prompt: prompt,
      image: hasImage
          ? AiImageInput(bytes: finalBytes, mimeType: finalMime)
          : null,
      jsonMode: true,
    );

    final map = _extractJsonMap(res.text);
    final rawSeverity = (map['severity'] ?? '').toString().trim().toLowerCase();
    final severity = (rawSeverity == 'cao' || rawSeverity == 'thap')
        ? rawSeverity
        : 'trung_binh';

    final rawAction =
        (map['recommended_action'] ?? '').toString().trim().toLowerCase();
    final action =
        (rawAction == 'approve_refund' || rawAction == 'reject')
            ? rawAction
            : 'partial_or_review';

    final rawPct = map['recommended_refund_percent'];
    final refundPct = (rawPct is num
            ? rawPct.round()
            : int.tryParse(rawPct?.toString() ?? '') ??
                (action == 'approve_refund'
                    ? 100
                    : (action == 'reject' ? 0 : 50)))
        .clamp(0, 100);

    final reasoning = (map['reasoning'] ?? '').toString().trim();
    final evidenceNote = (map['evidence_assessment'] ?? '').toString().trim();
    final resolutionNote =
        (map['suggested_resolution_note'] ?? '').toString().trim();
    final buyerDraft = (map['buyer_message_draft'] ?? '').toString().trim();

    return DisputeAiAnalysisResult(
      severity: severity,
      recommendedAction: action,
      recommendedRefundPercent: refundPct,
      reasoning: reasoning.isNotEmpty
          ? reasoning
          : 'Cần đối chiếu lý do "${dispute.reason}" với thực tế đơn #${dispute.orderId}.',
      evidenceAssessment: evidenceNote.isNotEmpty
          ? evidenceNote
          : (hasImage
              ? 'Đã phân tích ảnh đối chứng đính kèm từ khách hàng.'
              : 'Chưa có dữ liệu ảnh trực tiếp để chấm chất lượng hình ảnh.'),
      suggestedResolutionNote: resolutionNote.isNotEmpty
          ? resolutionNote
          : 'Ban quản lý chợ đã rà soát khiếu nại đơn #${dispute.orderId} (${dispute.reason}).',
      buyerMessageDraft: buyerDraft.isNotEmpty
          ? buyerDraft
          : 'DNGO đã tiếp nhận phản ánh đơn #${dispute.orderId} và đang hoàn tất xử lý trong khung 2 giờ.',
      sourceLabel: res.channel.displayLabel,
      modelName: res.model,
    );
  }

  Future<({Uint8List bytes, String mimeType})?> _tryDownloadEvidenceImage(
    String url,
  ) async {
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      return null;
    }
    try {
      final resp = await _imageDio.get<List<int>>(
        url,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = resp.data;
      if (resp.statusCode == 200 &&
          data != null &&
          data.isNotEmpty &&
          data.length <= 3 * 1024 * 1024) {
        final contentType =
            resp.headers.value('content-type')?.toLowerCase() ?? '';
        final mime = contentType.contains('png')
            ? 'image/png'
            : (contentType.contains('webp') ? 'image/webp' : 'image/jpeg');
        return (bytes: Uint8List.fromList(data), mimeType: mime);
      }
    } catch (_) {
      // Bỏ qua êm nếu ảnh lỗi/CORS hoặc quá nặng để vẫn trả phân tích văn bản
    }
    return null;
  }

  Future<String> _loadLiveMarketSnapshot() async {
    final db = _firestore;
    if (db == null) return 'DỮ LIỆU FIRESTORE: Chưa kết nối Firestore.';

    final buf = StringBuffer('DỮ LIỆU FIRESTORE THỰC TẾ (GIỚI HẠN 25 MỤC/BẢNG):\n');

    try {
      final stallsSnap = await db.collection('stalls').limit(25).get();
      var openStalls = 0;
      var pausedStalls = 0;
      final stallNames = <String>[];
      for (final d in stallsSnap.docs) {
        final data = d.data();
        final status = (data['tinh_trang'] ?? data['status'] ?? '').toString();
        if (status == 'tam_nghi' || status == 'dong_cua' || status == 'tam_ngung') {
          pausedStalls++;
        } else {
          openStalls++;
        }
        final name = (data['ten_gian_hang'] ?? d.id).toString();
        stallNames.add('$name ($status)');
      }
      buf.writeln(
        '- Gian hàng (mẫu ${stallsSnap.docs.length}): $openStalls hoạt động, $pausedStalls tạm nghỉ. Tiêu biểu: ${stallNames.take(6).join(', ')}',
      );
    } catch (_) {}

    try {
      final ordersSnap = await db.collection('orders').limit(25).get();
      var totalSampleRevenue = 0.0;
      final statusCounts = <String, int>{};
      for (final d in ordersSnap.docs) {
        final data = d.data();
        final amt = (data['tong_tien'] ?? data['totalAmount'] ?? 0);
        if (amt is num) totalSampleRevenue += amt.toDouble();
        final st = (data['trang_thai'] ?? data['status'] ?? 'khac').toString();
        statusCounts[st] = (statusCounts[st] ?? 0) + 1;
      }
      buf.writeln(
        '- Đơn hàng (mẫu ${ordersSnap.docs.length}): Tổng giá trị mẫu ${totalSampleRevenue.round()}đ | Trạng thái: $statusCounts',
      );
    } catch (_) {}

    try {
      final disputesSnap = await db.collection('disputes').limit(25).get();
      var pendingDisputes = 0;
      final reasons = <String>[];
      for (final d in disputesSnap.docs) {
        final data = d.data();
        if ((data['status'] ?? 'cho_xu_ly').toString() == 'cho_xu_ly') {
          pendingDisputes++;
        }
        final reason = (data['reason'] ?? '').toString().trim();
        if (reason.isNotEmpty) reasons.add(reason);
      }
      buf.writeln(
        '- Khiếu nại (mẫu ${disputesSnap.docs.length}): $pendingDisputes chờ xử lý. Lý do: ${reasons.take(5).join('; ')}',
      );
    } catch (_) {}

    try {
      final usersSnap = await db.collection('users').limit(25).get();
      var pendingPartners = 0;
      for (final d in usersSnap.docs) {
        final data = d.data();
        final role = (data['role'] ?? data['vai_tro'] ?? '').toString();
        final approved = data['isApproved'];
        if ((role == 'nguoi_ban' || role == 'seller' || role == 'shipper') &&
            approved == false) {
          pendingPartners++;
        }
      }
      buf.writeln(
        '- Tài khoản (mẫu ${usersSnap.docs.length}): $pendingPartners đối tác chờ duyệt',
      );
    } catch (_) {}

    return buf.toString();
  }

  static Map<String, dynamic> _extractJsonMap(String raw) {
    var cleaned = raw.trim();
    if (cleaned.startsWith('```')) {
      cleaned = cleaned.replaceFirst(RegExp(r'^```[a-zA-Z0-9_-]*\s*'), '');
      cleaned = cleaned.replaceFirst(RegExp(r'\s*```\s*$'), '').trim();
    }
    final start = cleaned.indexOf('{');
    final end = cleaned.lastIndexOf('}');
    if (start >= 0 && end > start) {
      cleaned = cleaned.substring(start, end + 1);
    }
    try {
      final decoded = jsonDecode(cleaned);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return <String, dynamic>{};
  }

  static List<String> _extractList(dynamic raw, {int maxItems = 4}) {
    if (raw is! List) return const [];
    return raw
        .map((e) => e?.toString().trim() ?? '')
        .where((s) => s.isNotEmpty)
        .take(maxItems)
        .toList();
  }
}
