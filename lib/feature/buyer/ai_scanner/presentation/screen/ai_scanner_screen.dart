import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../../core/dependency/injection.dart';
import '../../../../../core/utils/platform_image_source.dart';
import '../../../../../core/utils/price_formatter.dart';
import '../../../../../core/widgets/cart_badge_icon.dart';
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

  Future<void> _pickImage(ImageSource source) async {
    final cubit = context.read<AiScannerCubit>();
    try {
      final file = await _imagePicker.pickImage(
        source: resolveSupportedImageSource(source),
        maxWidth: 1280,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      await cubit.scanImage(file.path, hintName: file.name);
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
          'Quét AI On-Device',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: const [
          Padding(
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
                backgroundColor: const Color(0xFF00B40F),
              ),
            );
          }
        },
        builder: (context, state) {
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildOnDeviceBanner(),
              const SizedBox(height: 12),
              _buildModeTabs(context, state.mode),
              const SizedBox(height: 14),
              if (state.mode == AiScanMode.imageLabeling)
                _buildImageLabelingPanel(context, state)
              else
                _buildOcrPanel(context, state),
              if (state.isScanning) ...[
                const SizedBox(height: 16),
                const Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: Color(0xFF00B40F)),
                      SizedBox(height: 8),
                      Text('Đang suy luận AI trên thiết bị...'),
                    ],
                  ),
                ),
              ],
              if (state.errorMessage != null) ...[
                const SizedBox(height: 12),
                _buildErrorCard(state.errorMessage!),
              ],
              if (state.result != null) ...[
                const SizedBox(height: 16),
                _buildResultSection(context, state.result!, state.isAddingToCart),
              ],
              if (state.history.isNotEmpty) ...[
                const SizedBox(height: 20),
                _buildHistorySection(state.history),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildOnDeviceBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFDCF9E4),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2CCE75)),
      ),
      child: const Row(
        children: [
          Icon(Icons.memory, color: Color(0xFF008A0B)),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'On-Device AI • Google ML Kit (Offline Ready)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: Color(0xFF008A0B),
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Nhận diện ảnh nguyên liệu & bóc tách ghi chú đi chợ ngay trên thiết bị, không cần API key.',
                  style: TextStyle(fontSize: 12, color: Colors.black87),
                ),
              ],
            ),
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
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Chụp hoặc chọn ảnh thực phẩm',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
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
                    backgroundColor: const Color(0xFF00B40F),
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
          const Text(
            'Hoặc thử nhanh với mẫu dữ liệu:',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 8),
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
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Quét hóa đơn hoặc dán danh sách đi chợ',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _ocrController,
            maxLines: 3,
            decoration: const InputDecoration(
              hintText: 'Ví dụ:\n500g thịt ba chỉ bò\n1 bó rau muống\n2 quả cà chua',
              border: OutlineInputBorder(),
              fillColor: Colors.white,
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
                    backgroundColor: const Color(0xFF00B40F),
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.auto_awesome, size: 18),
                  label: const Text('Phân tích & Tìm nguyên liệu'),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Quét từ ảnh',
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

  Widget _buildErrorCard(String message) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: Colors.red.shade700),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: Colors.red.shade900, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResultSection(
    BuildContext context,
    AiScanResultEntity result,
    bool isAddingToCart,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Kết quả (${result.engineName})',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        const SizedBox(height: 8),
        if (result.detectedLabels.isNotEmpty)
          Card(
            elevation: 0,
            color: const Color(0xFFF9FAFB),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Nhãn ML Kit nhận diện:',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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
                              Text('${label.label} (${label.vietnameseName})'),
                              Text(
                                '${(label.confidence * 100).round()}%',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF008A0B),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          LinearProgressIndicator(
                            value: label.confidence.clamp(0.0, 1.0),
                            color: const Color(0xFF00B40F),
                            backgroundColor: Colors.grey.shade200,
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
                      style: const TextStyle(fontSize: 12),
                    ),
                    backgroundColor: const Color(0xFFDCF9E4),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 12),
        Text(
          'Nguyên liệu khớp trên DNGO (${result.matchedIngredients.length})',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        const SizedBox(height: 8),
        if (result.matchedIngredients.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Chưa tìm thấy nguyên liệu tương ứng trong kho chợ.',
              style: TextStyle(color: Colors.black54),
            ),
          )
        else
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
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  '$seller • ${price > 0 ? PriceFormatter.formatPrice(price) : 'Liên hệ'} • Khớp ${(match.matchScore * 100).round()}%',
                ),
                trailing: ElevatedButton(
                  onPressed: isAddingToCart
                      ? null
                      : () => context.read<AiScannerCubit>().addMatchedToCart(match),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF00B40F),
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Thêm giỏ'),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildHistorySection(List<AiScanHistoryEntryEntity> history) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Lịch sử quét gần đây',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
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
                  color: const Color(0xFF0272BA),
                ),
                title: Text(
                  entry.summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: Text(
                  '${entry.matchedCount} SP',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF008A0B),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF00B40F) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 18,
              color: selected ? Colors.white : Colors.black87,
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
                  color: selected ? Colors.white : Colors.black87,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
