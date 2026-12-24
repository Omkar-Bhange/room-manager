import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.color,
    required this.backgroundColor,
    this.icon,
  });

  final String label;
  final Color color;
  final Color backgroundColor;
  final IconData? icon;

  factory StatusPill.due(String label) => StatusPill(
        label: label,
        color: AppColors.due,
        backgroundColor: AppColors.dueSoft,
      );

  factory StatusPill.settled(String label) => StatusPill(
        label: label,
        color: AppColors.settled,
        backgroundColor: AppColors.settledSoft,
      );

  factory StatusPill.advance(String label) => StatusPill(
        label: label,
        color: AppColors.advance,
        backgroundColor: AppColors.advanceSoft,
      );

  factory StatusPill.warning(String label) => StatusPill(
        label: label,
        color: AppColors.warning,
        backgroundColor: AppColors.warningSoft,
      );

  factory StatusPill.brand(String label, {IconData? icon}) => StatusPill(
        label: label,
        color: AppColors.primaryDark,
        backgroundColor: AppColors.primarySoft,
        icon: icon,
      );

  factory StatusPill.neutral(String label, {IconData? icon}) => StatusPill(
        label: label,
        color: AppColors.textSecondary,
        backgroundColor: AppColors.surfaceMuted,
        icon: icon,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
