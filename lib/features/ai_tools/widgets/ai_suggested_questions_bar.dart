import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';

class AiSuggestedQuestionsBar extends StatelessWidget {
  final List<String> questions;
  final bool enabled;
  final ValueChanged<String> onQuestionTap;

  const AiSuggestedQuestionsBar({
    super.key,
    required this.questions,
    required this.onQuestionTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: context.cardColor,
        border: Border(bottom: BorderSide(color: context.borderColor)),
      ),
      child: SizedBox(
        height: 36,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          physics: const BouncingScrollPhysics(),
          itemCount: questions.length,
          itemBuilder: (context, index) {
            return Padding(
              padding: const EdgeInsets.only(right: 8.0),
              child: ActionChip(
                label: Text(questions[index]),
                backgroundColor: AppColors.primarySoft,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                labelStyle: const TextStyle(
                  fontSize: 12,
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.bold,
                ),
                onPressed:
                    enabled ? () => onQuestionTap(questions[index]) : null,
              ),
            );
          },
        ),
      ),
    );
  }
}
