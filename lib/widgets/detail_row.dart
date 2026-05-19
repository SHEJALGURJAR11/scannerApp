import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class DetailRow extends StatelessWidget {
  const DetailRow({
    super.key,
    required this.label,
    required this.value,
    this.icon,
    this.highlight = false,
    this.isMasked = false,
  });

  final String label;
  final String? value;
  final IconData? icon;
  final bool highlight;
  final bool isMasked;

  @override
  Widget build(BuildContext context) {
    final display = value?.trim().isNotEmpty == true ? value! : '—';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: AppColors.primary),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  display,
                  style: TextStyle(
                    fontSize: highlight ? 18 : 16,
                    fontWeight: highlight ? FontWeight.w700 : FontWeight.w600,
                    color: AppColors.textPrimary,
                    letterSpacing: isMasked ? 1.2 : 0,
                    fontFamily: isMasked ? 'monospace' : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
