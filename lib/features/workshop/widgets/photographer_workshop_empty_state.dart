import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

class WorkshopEmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final double bottomInset;
  final Future<void> Function() onRefresh;

  const WorkshopEmptyState({
    super.key,
    required this.icon,
    required this.message,
    required this.bottomInset,
    required this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(32, 32, 32, 110 + bottomInset),
        children: [
          const SizedBox(height: 80),
          Icon(icon, size: 60, color: AppColors.textHint),
          const SizedBox(height: 16),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: context.textColor,
            ),
          ),
        ],
      ),
    );
  }
}
