import 'package:flutter/material.dart';

/// Định nghĩa màu sắc cho ứng dụng
/// Hỗ trợ cả Light Mode và Dark Mode
class AppColors {
  AppColors._();

  // Primary Colors - Light Mode (Figma DNGO Emerald Design Tokens)
  static const Color primaryLight = Color(0xFF047857); // Figma Primary Emerald
  static const Color primaryVariantLight = Color(0xFF064E3B); // Figma Deep Emerald
  static const Color secondaryLight = Color(0xFF10B981);
  static const Color secondaryVariantLight = Color(0xFF059669);

  // Extended Market Design Tokens (Figma week-7)
  static const Color forestDeep = Color(0xFF063426); // Figma Hero Dark Emerald
  static const Color forestMid = Color(0xFF206651); // Figma Mid Forest
  static const Color accentOrange = Color(0xFFEA580C);
  static const Color accentOrangeSoft = Color(0xFFFFF0DA); // Figma Amber Pill BG
  static const Color amberInk = Color(0xFFAE450D); // Figma Amber Pill Ink
  static const Color mintSurface = Color(0xFFDCF6EA); // Figma Mint Pill Surface
  static const Color mintBorder = Color(0xFFB6EAD7); // Figma Mint Border
  static const Color limeHighlight = Color(0xFFC9F68F); // Figma Lime Highlight
  static const Color forestInk = Color(0xFF064E3B);

  // Primary Colors - Dark Mode (Harmonious Dark Emerald)
  static const Color primaryDark = Color(0xFF10B981);
  static const Color primaryVariantDark = Color(0xFF059669);
  static const Color secondaryDark = Color(0xFF34D399);
  static const Color secondaryVariantDark = Color(0xFF10B981);

  // Background Colors
  static const Color backgroundLight = Color(0xFFF6F8F6); // Figma Soft Mint Canvas
  static const Color backgroundDark = Color(0xFF0D1412);
  static const Color surfaceLight = Color(0xFFDCF6EA);
  static const Color surfaceDark = Color(0xFF141F1C);

  // Text Colors
  static const Color textPrimaryLight = Color(0xFF102F28); // Figma Ink Primary
  static const Color textSecondaryLight = Color(0xFF586D66); // Figma Ink Secondary
  static const Color textPrimaryDark = Color(0xFFEEF6F3);
  static const Color textSecondaryDark = Color(0xFF9DB5AC);

  // Common Colors
  static const Color white = Color(0xFFFFFFFF);
  static const Color black = Color(0xFF000000);
  static const Color transparent = Colors.transparent;

  // Status Colors
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF3B82F6);

  // Semantic Colors
  static const Color successBackground = Color(0xFFD1FAE5);
  static const Color warningBackground = Color(0xFFFEF3C7);
  static const Color errorBackground = Color(0xFFFEE2E2);
  static const Color infoBackground = Color(0xFFDBEAFE);

  // Border Colors
  static const Color borderLight = Color(0xFFDEE7E2); // Figma Hairline Card Border
  static const Color borderDark = Color(0xFF263B34);

  // Divider Colors
  static const Color dividerLight = Color(0xFFDEE7E2);
  static const Color dividerDark = Color(0xFF24352F);

  // Card Colors
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardDark = Color(0xFF192723);

  // Shimmer Colors
  static const Color shimmerBaseLight = Color(0xFFE5E7EB);
  static const Color shimmerHighlightLight = Color(0xFFF3F4F6);
  static const Color shimmerBaseDark = Color(0xFF374151);
  static const Color shimmerHighlightDark = Color(0xFF4B5563);

  // Shadow Colors
  static const Color shadowLight = Color(0x1A000000);
  static const Color shadowDark = Color(0x33000000);

  // Overlay Colors
  static const Color overlayLight = Color(0x4D000000);
  static const Color overlayDark = Color(0x66000000);

  // E-commerce Specific Colors
  static const Color price = Color(0xFFEF4444);
  static const Color discount = Color(0xFFDC2626);
  static const Color inStock = Color(0xFF10B981);
  static const Color outOfStock = Color(0xFF6B7280);
  static const Color rating = Color(0xFFFBBF24);
  
  // App Specific Colors
  static const Color primaryGreen = Color(0xFF2F8000);
  static const Color lightGreenBackground = Color(0xFFD7FFBD);
  static const Color cardBackground = Color(0xFFD7FFBD); // Same as lightGreenBackground for consistency

  // Social Media Colors
  static const Color facebook = Color(0xFF1877F2);
  static const Color google = Color(0xFFDB4437);
  static const Color apple = Color(0xFF000000);
  static const Color twitter = Color(0xFF1DA1F2);
  
  // Helper methods
  /// Get card background color with alpha
  static Color getCardBackground({double alpha = 0.5}) {
    return cardBackground.withValues(alpha: alpha);
  }
  
  /// Get primary green with alpha
  static Color getPrimaryGreen({double alpha = 1.0}) {
    return primaryGreen.withValues(alpha: alpha);
  }
}

/// Extension truy cập nhanh token màu Material 3 theo Light / Dark Mode.
extension DngoThemeX on BuildContext {
  ThemeData get appTheme => Theme.of(this);
  ColorScheme get colorScheme => Theme.of(this).colorScheme;
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  Color get canvasBg =>
      isDarkMode ? AppColors.backgroundDark : AppColors.backgroundLight;
  Color get surfaceBg => colorScheme.surface;
  Color get cardBg =>
      isDarkMode ? AppColors.cardDark : AppColors.cardLight;
  Color get subtleCardBg =>
      isDarkMode ? const Color(0xFF1E302A) : const Color(0xFFF1F6F3);
  Color get mintPillBg =>
      isDarkMode ? const Color(0xFF12382B) : AppColors.mintSurface;
  Color get amberPillBg =>
      isDarkMode ? const Color(0xFF3A2410) : AppColors.accentOrangeSoft;
  Color get amberPillInk =>
      isDarkMode ? const Color(0xFFFDBA74) : AppColors.amberInk;
  Color get inkPrimary => colorScheme.onSurface;
  Color get inkSecondary => colorScheme.onSurfaceVariant;
  Color get subtleBorder =>
      isDarkMode ? AppColors.borderDark : AppColors.borderLight;
}
