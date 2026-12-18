import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../../core/config/route_name.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/platform_image_source.dart';
import '../../../../../core/utils/price_formatter.dart';
import '../../../../../core/widgets/ai_settings_dialog.dart';
import '../../../../../core/widgets/cart_badge_icon.dart';
import '../../../bep_ai/presentation/screen/bep_ai_screen.dart';
import '../../domain/entities/ai_scan_result_entity.dart';
import '../cubit/ai_scanner_cubit.dart';
import '../cubit/ai_scanner_state.dart';

class AiScannerScreen extends StatelessWidget {
  const AiScannerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AiScannerCubit>(
      create: (_) => getIt<AiScannerCubit>()..loadHistory(),
      child: const AiScannerView(),
    );
  }
}

class AiScannerView extends StatefulWidget {
  const AiScannerView({super.key});

  @override
  State<AiScannerView> createState() => _AiScannerViewState();
}

class _AiScannerViewState extends State<AiScannerView> {
  final TextEditingController _ocrController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void dispose() {
    _ocrController.dispose();
    super.dispose();
  }

  String _inferMimeType(String? fileNameOrPath) {
    final lower = (fileNameOrPath ?? '').toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _pickImage(ImageSource source) async {
    final cubit = context.read<AiScannerCubit>();
    try {
      final file = await _imagePicker.pickImage(
        source: resolveSupportedImageSource(source),
        maxWidth: 1280,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final mime = _inferMimeType(file.name.isNotEmpty ? file.name : file.path);
      if (!mounted) return;
      await cubit.scanImage(
        file.path,
        hintName: file.name,
        imageBytes: bytes,
        mimeType: mime,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể truy cập ảnh: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: cs.surface,
      appBar: AppBar(
        backgroundColor: cs.surfaceContainerLowest,
        surfaceTintColor: cs.surfaceContainerLowest,
        title: const Text(
          'Quét AI Thực Phẩm',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Cài đặt & Kiểm tra AI',
            onPressed: () => showAiSettingsDialog(context),
            icon: const Icon(Icons.tune_rounded),
          ),
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: CartBadgeIcon(iconSize: 24),
          ),
        ],
      ),
      body: BlocConsumer<AiScannerCubit, AiScannerState>(
        listener: (context, state) {
          if (state.successMessage != null && state.successMessage!.isNotEmpty) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.successMessage!),
                backgroundColor: context.colorScheme.primary,
              ),
            );
          }
        },
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildHybridBanner(context),
              const SizedBox(height: 12),
              _buildModeTabs(context, state.mode),
              const SizedBox(height: 14),
              if (state.mode == AiScanMode.imageLabeling)
                _buildImageLabelingPanel(context, state)
              else
                _buildOcrPanel(context, state),
              if (state.selectedImageBytes != null) ...[
                const SizedBox(height: 12),
                _buildSelectedImagePreview(context, state),
              ],
              if (state.isScanning) ...[
                const SizedBox(height: 16),
                Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: context.colorScheme.primary),
                      const SizedBox(height: 8),
                      const Text('Đang phân tích bằng AI...'),
                    ],
                  ),
                ),
              ],
              if (state.errorMessage != null) ...[
                const SizedBox(height: 12),
                _buildErrorCard(context, state),
              ],
              if (state.result != null) ...[
                const SizedBox(height: 16),
                _buildResultSection(context, state.result!, state.isAddingToCart),
              ],
              if (state.history.isNotEmpty) ...[
                const SizedBox(height: 20),
                _buildHistorySection(context, state.history),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildHybridBanner(BuildContext context) {
    final primary = context.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.mintPillBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Hybrid AI • Gemini Vision (Online) + ML Kit (Offline)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: primary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Khi có mạng gửi ảnh thật lên Gemini Vision để nhận diện chính xác thực phẩm Việt & chữ viết tay (Android + Web). Mất mạng tự chuyển ML Kit On-Device.',
                  style: TextStyle(fontSize: 12, color: context.inkPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedImagePreview(
    BuildContext context,
    AiScannerState state,
  ) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.memory(
              state.selectedImageBytes!,
              width: 72,
              height: 72,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ảnh đã chọn',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: context.inkPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  state.selectedHintName?.isNotEmpty == true
                      ? state.selectedHintName!
                      : 'Ảnh thực phẩm / hóa đơn',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: context.inkSecondary),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Gỡ ảnh',
            onPressed: state.isScanning
                ? null
                : () => context.read<AiScannerCubit>().clearSelectedImage(),
            icon: const Icon(Icons.close_rounded, size: 19),
          ),
        ],
      ),
    );
  }

  Widget _buildModeTabs(BuildContext context, AiScanMode activeMode) {
    return Row(
      children: [
        Expanded(
          child: _ModeTabButton(
            label: 'Nhận diện ảnh',
            icon: Icons.camera_alt_outlined,
            selected: activeMode == AiScanMode.imageLabeling,
            onTap: () =>
                context.read<AiScannerCubit>().switchMode(AiScanMode.imageLabeling),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ModeTabButton(
            label: 'Quét danh sách OCR',
            icon: Icons.document_scanner_outlined,
            selected: activeMode == AiScanMode.receiptOcr,
            onTap: () =>
                context.read<AiScannerCubit>().switchMode(AiScanMode.receiptOcr),
          ),
        ),
      ],
    );
  }

  Widget _buildImageLabelingPanel(BuildContext context, AiScannerState state) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Chụp hoặc chọn ảnh thực phẩm thật',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: context.inkPrimary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: state.isScanning
                      ? null
                      : () => _pickImage(ImageSource.camera),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.colorScheme.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.photo_camera, size: 18),
                  label: const Text('Chụp ảnh'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: state.isScanning
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: const Text('Thư viện'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Thử nhanh không cần chụp ảnh (mô phỏng offline):',
            style: TextStyle(fontSize: 11.5, color: context.inkSecondary),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                label: const Text('Mẫu: Cà chua'),
                onPressed: state.isScanning
                    ? null
                    : () => context
                        .read<AiScannerCubit>()
                        .scanImage('sample_tomato.jpg', hintName: 'tomato'),
              ),
              ActionChip(
                label: const Text('Mẫu: Thịt bò'),
                onPressed: state.isScanning
                    ? null
                    : () => context
                        .read<AiScannerCubit>()
                        .scanImage('sample_beef.jpg', hintName: 'beef'),
              ),
              ActionChip(
                label: const Text('Mẫu: Tôm sú'),
                onPressed: state.isScanning
                    ? null
                    : () => context
                        .read<AiScannerCubit>()
                        .scanImage('sample_shrimp.jpg', hintName: 'shrimp'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOcrPanel(BuildContext context, AiScannerState state) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quét ảnh giấy đi chợ / hóa đơn hoặc dán danh sách',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14,
              color: context.inkPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _ocrController,
            maxLines: 3,
            style: TextStyle(color: context.inkPrimary),
            decoration: InputDecoration(
              hintText: 'Ví dụ:\n500g thịt ba chỉ bò\n1 bó rau muống\n2 quả cà chua',
              border: const OutlineInputBorder(),
              fillColor: context.subtleCardBg,
              filled: true,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              ActionChip(
                label: const Text('Mẫu: Bữa cơm gia đình'),
                onPressed: () {
                  _ocrController.text =
                      '500g thịt ba chỉ bò\n1 bó rau muống\n2 quả cà chua';
                },
              ),
              ActionChip(
                label: const Text('Mẫu: Lẩu hải sản'),
                onPressed: () {
                  _ocrController.text = '1kg tôm sú tươi\n10 quả trứng gà\n1 củ hành tây';
                },
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: state.isScanning
                      ? null
                      : () => context
                          .read<AiScannerCubit>()
                          .analyzeShoppingText(_ocrController.text),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: context.colorScheme.primary,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: const Text('Phân tích & Tìm nguyên liệu'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Quét chữ viết tay / hóa đơn từ ảnh',
                onPressed: state.isScanning
                    ? null
                    : () => _pickImage(ImageSource.gallery),
                icon: const Icon(Icons.image_search),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildErrorCard(BuildContext context, AiScannerState state) {
    final message = state.errorMessage ?? '';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.isDarkMode ? const Color(0xFF3F1517) : Colors.red.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: context.isDarkMode ? const Color(0xFF7F1D1D) : Colors.red.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.error_outline,
                color: context.isDarkMode
                    ? const Color(0xFFFCA5A5)
                    : Colors.red.shade700,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: TextStyle(
                    color: context.isDarkMode
                        ? const Color(0xFFFECACA)
                        : Colors.red.shade900,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          if (state.isCloudAiError) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  onPressed: state.isScanning
                      ? null
                      : () => context.read<AiScannerCubit>().retryLastImageScan(),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Thử lại'),
                ),
                TextButton.icon(
                  onPressed: () => showAiSettingsDialog(context),
                  icon: const Icon(Icons.settings_outlined, size: 16),
                  label: const Text('Cài đặt AI'),
                ),
                TextButton.icon(
                  onPressed: state.isScanning
                      ? null
                      : () => context.read<AiScannerCubit>().retryScanOffline(),
                  icon: const Icon(Icons.memory_rounded, size: 16),
                  label: const Text('Quét Offline (ML Kit)'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildResultSection(
    BuildContext context,
    AiScanResultEntity result,
    bool isAddingToCart,
  ) {
    final primary = context.colorScheme.primary;
    final badgeBg = result.isCloudAi
        ? context.mintPillBg
        : (context.isDarkMode
            ? const Color(0xFF3A2A12)
            : const Color(0xFFFFF4E5));
    final badgeFg = result.isCloudAi
        ? primary
        : (context.isDarkMode
            ? const Color(0xFFFBBF24)
            : AppColors.amberInk);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Kết quả (${result.engineName})',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: context.inkPrimary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: badgeBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.subtleBorder),
              ),
              child: Text(
                result.inferenceLatencyMs != null
                    ? '${result.inferenceLatencyMs} ms • ${result.isCloudAi ? 'Gemini Cloud' : 'Offline'}'
                    : (result.isCloudAi ? 'Gemini Cloud' : 'Offline'),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: badgeFg,
                ),
              ),
            ),
          ],
        ),
        if (result.freshnessNote != null && result.freshnessNote!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: context.mintPillBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: context.subtleBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.eco_outlined, color: primary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    result.freshnessNote!,
                    style: TextStyle(fontSize: 12.5, color: context.inkPrimary),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 8),
        if (result.detectedLabels.isNotEmpty)
          Card(
            elevation: 0,
            color: context.cardBg,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: context.subtleBorder),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    result.isCloudAi
                        ? 'Nhận diện từ Gemini Vision:'
                        : 'Nhãn ML Kit nhận diện:',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: context.inkPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...result.detectedLabels.map(
                    (label) => Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text('${label.label} (${label.vietnameseName})'),
                              ),
                              Text(
                                '${(label.confidence * 100).round()}%',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: primary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          LinearProgressIndicator(
                            value: label.confidence.clamp(0.0, 1.0),
                            color: primary,
                            backgroundColor: context.subtleBorder,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (result.extractedItems.isNotEmpty) ...[
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: result.extractedItems
                .map(
                  (e) => Chip(
                    label: Text(
                      e.unit != null
                          ? '${e.quantity.toStringAsFixed(e.quantity % 1 == 0 ? 0 : 1)} ${e.unit} • ${e.normalizedKeyword}'
                          : e.rawLine,
                      style: TextStyle(fontSize: 12, color: context.inkPrimary),
                    ),
                    backgroundColor: context.mintPillBg,
                    side: BorderSide(color: context.subtleBorder),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text(
                'Nguyên liệu khớp trên DNGO (${result.matchedIngredients.length})',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: context.inkPrimary,
                ),
              ),
            ),
            if (result.matchedIngredients.length >= 2)
              TextButton.icon(
                onPressed: isAddingToCart
                    ? null
                    : () => context.read<AiScannerCubit>().addAllMatchedToCart(),
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 17),
                label: const Text(
                  'Thêm tất cả',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (result.matchedIngredients.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Chưa tìm thấy nguyên liệu tương ứng trong kho chợ.',
              style: TextStyle(color: context.inkSecondary),
            ),
          )
        else ...[
          ...result.matchedIngredients.map((match) {
            final ing = match.ingredient;
            final price = ing.finalPrice ?? ing.originalPrice ?? 0;
            final seller =
                ing.sellers.isNotEmpty ? ing.sellers.first.stallName : ing.categoryName;
            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  ing.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: context.inkPrimary,
                  ),
                ),
                subtitle: Text(
                  '$seller • ${price > 0 ? PriceFormatter.formatPrice(price) : 'Liên hệ'} • Khớp ${(match.matchScore * 100).round()}%',
                  style: TextStyle(color: context.inkSecondary),
                ),
                trailing: ElevatedButton(
                  onPressed: isAddingToCart
                      ? null
                      : () => context.read<AiScannerCubit>().addMatchedToCart(match),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primary,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Thêm giỏ'),
                ),
              ),
            );
          }),
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                final names = result.matchedIngredients
                    .map((m) => m.ingredient.name)
                    .take(4)
                    .join(', ');
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    settings: const RouteSettings(name: RouteName.bepAi),
                    builder: (_) => BepAiScreen(
                      initialPrompt:
                          'Tủ lạnh có sẵn $names, gợi ý món ngon và nguyên liệu còn thiếu',
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.restaurant_menu_rounded, size: 18),
              label: const Text('Hỏi Bếp AI nấu món từ nguyên liệu này'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildHistorySection(
    BuildContext context,
    List<AiScanHistoryEntryEntity> history,
  ) {
    final primary = context.colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Lịch sử quét gần đây',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: context.inkPrimary,
          ),
        ),
        const SizedBox(height: 6),
        ...history.take(5).map(
              (entry) => ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  entry.mode == AiScanMode.imageLabeling
                      ? Icons.image_outlined
                      : Icons.receipt_long_outlined,
                  color: primary,
                ),
                title: Text(
                  entry.summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: context.inkPrimary),
                ),
                trailing: Text(
                  '${entry.matchedCount} SP',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: primary,
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = context.colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? primary : context.subtleCardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? primary : context.subtleBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? Colors.white : context.inkPrimary,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : context.inkPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
