import 'dart:math' as math;
import 'package:film_photography_platform/core/localization/app_locale.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/primary_button.dart';

class SpaceDetailBottomBar extends StatelessWidget {
  final double pricePerHour;
  final VoidCallback onBookPressed;
  final VoidCallback? onDisabledBookPressed;
  final bool isBookEnabled;
  final String? priceLabel;
  final String? buttonText;

  const SpaceDetailBottomBar({
    super.key,
    required this.pricePerHour,
    required this.onBookPressed,
    this.onDisabledBookPressed,
    this.isBookEnabled = true,
    this.priceLabel,
    this.buttonText,
  });

  String _formatPrice(double price) {
    return price.toInt().toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}.',
        );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = math.max(
      MediaQuery.paddingOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final resolvedPriceLabel =
        priceLabel ?? context.tr('Giá chỉ từ', 'Starting from');
    final resolvedButtonText =
        buttonText ?? context.tr('Đặt Ngay', 'Book Now');

    return Container(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 16 + bottomInset),
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 5,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  resolvedPriceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: context.textSecColor),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    pricePerHour > 0
                        ? '${_formatPrice(pricePerHour)}đ'
                        : context.tr('Liên hệ', 'Contact'),
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w900,
                      color: context.textColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 6,
            child: SizedBox(
              height: 52,
              child: isBookEnabled
                  ? PrimaryButton(
                      text: resolvedButtonText,
                      onPressed: onBookPressed,
                    )
                  : GestureDetector(
                      onTap: onDisabledBookPressed,
                      child: Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: context.inputColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Text(
                          resolvedButtonText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: context.textSecColor.withValues(alpha: 0.65),
                          ),
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
