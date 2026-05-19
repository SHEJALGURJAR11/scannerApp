import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum BannerType { success, error, warning, info }

class StatusBanner extends StatelessWidget {
  const StatusBanner({
    super.key,
    required this.message,
    required this.type,
  });

  final String message;
  final BannerType type;

  @override
  Widget build(BuildContext context) {
    final (color, bg, icon) = switch (type) {
      BannerType.success => (
          AppColors.success,
          AppColors.success.withValues(alpha: 0.1),
          Icons.check_circle_outline,
        ),
      BannerType.error => (
          AppColors.error,
          AppColors.error.withValues(alpha: 0.1),
          Icons.error_outline,
        ),
      BannerType.warning => (
          AppColors.warning,
          AppColors.warning.withValues(alpha: 0.1),
          Icons.warning_amber_outlined,
        ),
      BannerType.info => (
          AppColors.primary,
          AppColors.primary.withValues(alpha: 0.1),
          Icons.info_outline,
        ),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w500,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
