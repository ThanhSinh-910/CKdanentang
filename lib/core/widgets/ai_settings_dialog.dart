import 'package:flutter/material.dart';
import '../dependency/injection.dart';
import '../services/ai_gateway_service.dart';
import '../services/local_storage_service.dart';
import '../theme/app_colors.dart';

/// Mở hộp thoại cấu hình & kiểm tra kết nối Gemini AI dùng chung cho Người mua, Tiểu thương và Quản lý chợ.
Future<void> showAiSettingsDialog(BuildContext context) async {
  final storage = isDependencyRegistered<LocalStorageService>()
      ? getIt<LocalStorageService>()
      : null;

  final initialProxy = storage?.getAiProxyUrl() ?? '';
  final initialKey = await storage?.getGeminiApiKey() ?? '';
  final initialModel = storage?.getAiModel() ?? AiGatewayService.defaultModel;
  if (!context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) => _AiSettingsDialog(
      storage: storage,
      initialProxy: initialProxy,
      initialKey: initialKey,
      initialModel: AiGatewayService.supportedModels.contains(initialModel)
          ? initialModel
          : AiGatewayService.defaultModel,
    ),
  );
}

class _AiSettingsDialog extends StatefulWidget {
  final LocalStorageService? storage;
  final String initialProxy;
  final String initialKey;
  final String initialModel;

  const _AiSettingsDialog({
    required this.storage,
    required this.initialProxy,
    required this.initialKey,
    required this.initialModel,
  });

  @override
  State<_AiSettingsDialog> createState() => _AiSettingsDialogState();
}

class _AiSettingsDialogState extends State<_AiSettingsDialog> {
  late final TextEditingController _proxyCtrl;
  late final TextEditingController _keyCtrl;
  late String _selectedModel;
  bool _obscureKey = true;
  bool _isTesting = false;
  bool _isSaving = false;
  AiConnectionTestResult? _testResult;

  @override
  void initState() {
    super.initState();
    _proxyCtrl = TextEditingController(text: widget.initialProxy);
    _keyCtrl = TextEditingController(text: widget.initialKey);
    _selectedModel = widget.initialModel;
  }

  @override
  void dispose() {
    _proxyCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _runConnectionTest() async {
    if (_isTesting) return;
    setState(() {
      _isTesting = true;
      _testResult = null;
    });

    final typedProxy = _proxyCtrl.text.trim();
    final typedKey = _keyCtrl.text.trim();

    final gateway = AiGatewayService(
      localStorage: widget.storage,
      overrideProxyUrl:
          typedProxy.isNotEmpty ? typedProxy : AiGatewayService.envAiProxyUrl,
      overrideApiKey:
          typedKey.isNotEmpty ? typedKey : AiGatewayService.envGeminiApiKey,
      overrideModel: _selectedModel,
    );

    final result = await gateway.testConnection();
    if (!mounted) return;
    setState(() {
      _isTesting = false;
      _testResult = result;
    });
  }

  Future<void> _resetDefaults() async {
    final storage = widget.storage;
    if (storage != null) {
      await storage.removeAiProxyUrl();
      await storage.removeGeminiApiKey();
      await storage.removeAiModel();
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã khôi phục cấu hình AI mặc định (DNGO AI Proxy).'),
      ),
    );
  }

  Future<void> _saveSettings() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    final storage = widget.storage;
    if (storage != null) {
      final proxy = _proxyCtrl.text.trim();
      final key = _keyCtrl.text.trim();
      if (proxy.isEmpty) {
        await storage.removeAiProxyUrl();
      } else {
        await storage.saveAiProxyUrl(proxy);
      }
      if (key.isEmpty) {
        await storage.removeGeminiApiKey();
      } else {
        await storage.saveGeminiApiKey(key);
      }
      await storage.saveAiModel(_selectedModel);
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.primaryLight,
        content: const Text('Đã lưu cấu hình Gemini AI.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primary = context.colorScheme.primary;
    return AlertDialog(
      backgroundColor: context.cardBg,
      title: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: primary, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Cài đặt & Kiểm tra AI',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 17,
                color: context.inkPrimary,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'DNGO hỗ trợ 3 kênh Gemini AI thật 0đ: (1) AI Proxy (Cloudflare Worker), (2) Firebase AI Logic (Spark), và (3) Gemini API Key dự phòng.',
              style: TextStyle(fontSize: 12.5, color: context.inkSecondary),
            ),
            if (AiGatewayService.envAiProxyUrl.trim().isNotEmpty &&
                _proxyCtrl.text.trim().isEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Mặc định: ${AiGatewayService.envAiProxyUrl}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: primary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _proxyCtrl,
              onChanged: (_) => setState(() {}),
              style: TextStyle(color: context.inkPrimary, fontSize: 13.5),
              decoration: InputDecoration(
                labelText: 'AI Proxy URL (Khuyến nghị)',
                hintText: AiGatewayService.envAiProxyUrl.trim().isNotEmpty
                    ? AiGatewayService.envAiProxyUrl.trim()
                    : 'https://dngo-ai-proxy.<ten>.workers.dev',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _keyCtrl,
              obscureText: _obscureKey,
              style: TextStyle(color: context.inkPrimary, fontSize: 13.5),
              decoration: InputDecoration(
                labelText: 'GEMINI_API_KEY dự phòng (AQ... hoặc AIza...)',
                hintText: 'AQ.Ab8RN... hoặc AIza...',
                border: const OutlineInputBorder(),
                isDense: true,
                suffixIcon: IconButton(
                  tooltip: _obscureKey ? 'Hiện key' : 'Ẩn key',
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                  icon: Icon(
                    _obscureKey ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    size: 19,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _selectedModel,
              decoration: const InputDecoration(
                labelText: 'Model Gemini',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: AiGatewayService.supportedModels
                  .map(
                    (m) => DropdownMenuItem(
                      value: m,
                      child: Text(m, style: const TextStyle(fontSize: 13.5)),
                    ),
                  )
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _selectedModel = val);
              },
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _isTesting ? null : _runConnectionTest,
                icon: _isTesting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.network_check_rounded, size: 18),
                label: Text(
                  _isTesting ? 'Đang kiểm tra kết nối...' : 'Kiểm tra kết nối AI',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            if (_testResult != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: _testResult!.ok
                      ? (context.isDarkMode
                          ? const Color(0xFF0B3B2A)
                          : const Color(0xFFECFDF5))
                      : (context.isDarkMode
                          ? const Color(0xFF3F1517)
                          : Colors.red.shade50),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: _testResult!.ok
                        ? primary.withValues(alpha: 0.5)
                        : Colors.red.shade300,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      _testResult!.ok
                          ? Icons.check_circle_rounded
                          : Icons.error_outline_rounded,
                      size: 18,
                      color: _testResult!.ok ? primary : Colors.red.shade700,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _testResult!.message,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _testResult!.ok
                              ? context.inkPrimary
                              : (context.isDarkMode
                                  ? Colors.red.shade200
                                  : Colors.red.shade900),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _resetDefaults,
          child: const Text('Đặt lại mặc định'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Đóng'),
        ),
        ElevatedButton(
          onPressed: _isSaving ? null : _saveSettings,
          style: ElevatedButton.styleFrom(
            backgroundColor: primary,
            foregroundColor: Colors.white,
          ),
          child: const Text('Lưu'),
        ),
      ],
    );
  }
}

/// Thẻ menu mở Cài đặt & Kiểm tra kết nối AI (dùng chung cho Tiểu thương & Quản lý chợ).
class AiSettingsMenuTile extends StatelessWidget {
  const AiSettingsMenuTile({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.6)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        onTap: () => showAiSettingsDialog(context),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: const Color(0xFF7C3AED).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(
            Icons.auto_awesome_outlined,
            color: Color(0xFF7C3AED),
          ),
        ),
        title: Text(
          'Cài đặt & Kiểm tra AI',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 15.5,
            color: cs.onSurface,
          ),
        ),
        subtitle: Text(
          'AI Proxy, Firebase AI Logic & GEMINI_API_KEY',
          style: TextStyle(
            fontSize: 12,
            color: cs.onSurfaceVariant,
          ),
        ),
        trailing: Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
      ),
    );
  }
}
