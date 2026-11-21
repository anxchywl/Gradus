import 'package:flutter/material.dart';
import 'package:numer_ui/compat.dart';

// the card takes no colour of its own, so the selection is painted inside it
class GradusSelectableCard extends StatelessWidget {
  const GradusSelectableCard({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return AppCard(
      onTap: onTap,
      // the kit's own small-control height, so the target is reachable
      height: AppSpacing.buttonHeightSm,
      padding: AppSpacing.zero,
      child: Ink(
        color: isSelected ? colors.primary : null,
        padding: AppSpacing.buttonPaddingCompact,
        // without a width factor the centre would claim the whole wrap line
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            style: AppTextStyles.of(context).chip.copyWith(
              color: isSelected ? colors.white : colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}
