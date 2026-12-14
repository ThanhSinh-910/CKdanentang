import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

class HomeSearchBar extends StatelessWidget {
  final TextEditingController controller;
  final Function(String) onChanged;
  final VoidCallback onSubmitted;
  final VoidCallback onSendPressed;

  const HomeSearchBar({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onSubmitted,
    required this.onSendPressed,
  });

  @override
  Widget build(BuildContext context) {
    final primary = context.colorScheme.primary;
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 50,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: context.subtleBorder),
            ),
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              onSubmitted: (_) => onSubmitted(),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 15,
                color: context.inkPrimary,
              ),
              decoration: InputDecoration(
                hintText: 'Nhập câu hỏi ...',
                hintStyle: TextStyle(
                  fontFamily: 'Inter',
                  fontSize: 15,
                  color: context.inkSecondary,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: primary.withValues(alpha: 0.12),
            border: Border.all(color: primary, width: 1.5),
          ),
          child: IconButton(
            onPressed: onSendPressed,
            icon: Icon(
              Icons.send_rounded,
              color: primary,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }
}
