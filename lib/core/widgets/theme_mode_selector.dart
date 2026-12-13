import 'package:flutter/material.dart';
import '../dependency/injection.dart';
import '../services/theme_service.dart';

/// Mở bottom sheet chọn chế độ hiển thị Sáng / Tối / Theo hệ thống.
Future<void> showThemeModePickerSheet(BuildContext context) async {
  if (!isDependencyRegistered<ThemeService>()) return;
  final themeService = getIt<ThemeService>();
  final cs = Theme.of(context).colorScheme;

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: cs.surfaceContainerLowest,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetCtx) {
      return ValueListenableBuilder<ThemeMode>(
        valueListenable: themeService.themeModeNotifier,
        builder: (ctx, currentMode, _) {
          final sheetCs = Theme.of(ctx).colorScheme;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: sheetCs.outlineVariant,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Giao diện hiển thị',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: sheetCs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Chuẩn Material 3 hỗ trợ Dark Mode êm mắt ban đêm',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: sheetCs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _modeOptionTile(
                    ctx: sheetCtx,
                    cs: sheetCs,
                    mode: ThemeMode.system,
                    currentMode: currentMode,
                    icon: Icons.brightness_auto_rounded,
                    title: 'Theo hệ thống',
                    subtitle: 'Tự động đổi Sáng / Tối theo cài đặt thiết bị',
                    onSelect: () => themeService.setThemeMode(ThemeMode.system),
                  ),
                  _modeOptionTile(
                    ctx: sheetCtx,
                    cs: sheetCs,
                    mode: ThemeMode.light,
                    currentMode: currentMode,
                    icon: Icons.light_mode_rounded,
                    title: 'Chế độ Sáng (Light Mode)',
                    subtitle: 'Nền sáng tươi mới cho ban ngày',
                    onSelect: () => themeService.setThemeMode(ThemeMode.light),
                  ),
                  _modeOptionTile(
                    ctx: sheetCtx,
                    cs: sheetCs,
                    mode: ThemeMode.dark,
                    currentMode: currentMode,
                    icon: Icons.dark_mode_rounded,
                    title: 'Chế độ Tối (Dark Mode)',
                    subtitle: 'Giảm chói mắt và tiết kiệm pin màn hình OLED',
                    onSelect: () => themeService.setThemeMode(ThemeMode.dark),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Widget _modeOptionTile({
  required BuildContext ctx,
  required ColorScheme cs,
  required ThemeMode mode,
  required ThemeMode currentMode,
  required IconData icon,
  required String title,
  required String subtitle,
  required Future<void> Function() onSelect,
}) {
  final selected = mode == currentMode;
  return Container(
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(
      color: selected
          ? cs.primaryContainer.withValues(alpha: 0.55)
          : cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(
        color: selected ? cs.primary : cs.outlineVariant,
        width: selected ? 1.5 : 1,
      ),
    ),
    child: ListTile(
      onTap: () async {
        await onSelect();
        if (ctx.mounted) Navigator.of(ctx).pop();
      },
      leading: Icon(
        icon,
        color: selected ? cs.primary : cs.onSurfaceVariant,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 14.5,
          color: cs.onSurface,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          fontSize: 12,
          color: cs.onSurfaceVariant,
        ),
      ),
      trailing: selected
          ? Icon(Icons.check_circle_rounded, color: cs.primary)
          : null,
    ),
  );
}

/// Thẻ chọn nhanh Light / Dark Mode dùng trong màn hình Tài khoản / Cài đặt.
class ThemeModeToggleTile extends StatelessWidget {
  const ThemeModeToggleTile({super.key});

  @override
  Widget build(BuildContext context) {
    if (!isDependencyRegistered<ThemeService>()) {
      return const SizedBox.shrink();
    }
    final themeService = getIt<ThemeService>();
    final cs = Theme.of(context).colorScheme;

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeService.themeModeNotifier,
      builder: (ctx, mode, _) {
        final effectiveDark = mode == ThemeMode.dark ||
            (mode == ThemeMode.system &&
                MediaQuery.platformBrightnessOf(ctx) == Brightness.dark);

        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
          child: InkWell(
            onTap: () => showThemeModePickerSheet(ctx),
            borderRadius: BorderRadius.circular(12),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  effectiveDark
                      ? Icons.dark_mode_rounded
                      : Icons.light_mode_rounded,
                  color: cs.primary,
                ),
              ),
              title: Text(
                'Giao diện tối (Dark Mode)',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 15.5,
                  color: cs.onSurface,
                ),
              ),
              subtitle: Text(
                'Hiện tại: ${ThemeService.labelForMode(mode)} (chạm để chọn)',
                style: TextStyle(
                  fontSize: 12,
                  color: cs.onSurfaceVariant,
                ),
              ),
              activeThumbColor: cs.primary,
              value: effectiveDark,
              onChanged: (_) => themeService.toggleDarkMode(
                MediaQuery.platformBrightnessOf(ctx),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Nút icon nhỏ trên AppBar / Header để bật tắt hoặc mở bảng chọn Dark Mode.
class ThemeModeActionButton extends StatelessWidget {
  final Color iconColor;

  const ThemeModeActionButton({
    super.key,
    this.iconColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    if (!isDependencyRegistered<ThemeService>()) {
      return const SizedBox.shrink();
    }
    final themeService = getIt<ThemeService>();

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeService.themeModeNotifier,
      builder: (ctx, mode, _) {
        final effectiveDark = mode == ThemeMode.dark ||
            (mode == ThemeMode.system &&
                MediaQuery.platformBrightnessOf(ctx) == Brightness.dark);
        return IconButton(
          tooltip: 'Đổi giao diện Sáng / Tối (${ThemeService.labelForMode(mode)})',
          onPressed: () => showThemeModePickerSheet(ctx),
          icon: Icon(
            effectiveDark
                ? Icons.light_mode_rounded
                : Icons.dark_mode_outlined,
            color: iconColor,
          ),
          visualDensity: VisualDensity.compact,
        );
      },
    );
  }
}
