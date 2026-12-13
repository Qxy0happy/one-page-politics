import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// 「先看最后一句设问」提示卡，供抄材料页与选择题技巧面板复用。
class LastQuestionCard extends StatelessWidget {
  const LastQuestionCard({super.key, required this.sentence, this.textKey});

  final String sentence;
  final Key? textKey;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '先看最后一句设问',
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '材料很长时，先看这里',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.muted(Theme.of(context).brightness),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              sentence,
              key: textKey,
              style: const TextStyle(fontSize: 15, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}
