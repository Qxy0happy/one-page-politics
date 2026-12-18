import 'package:material_ui/material_ui.dart';

import '../data/big_question_sentences_data.dart';

/// 大题句式：从知识点首页 AppBar 打开的只读速查页。
class BigQuestionSentencesPage extends StatelessWidget {
  const BigQuestionSentencesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('大题句式')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < bigQuestionSentenceSections.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                _SectionCard(section: bigQuestionSentenceSections[i]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section});

  final BigQuestionSentenceSection section;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(section.title, style: theme.textTheme.titleLarge),
            const SizedBox(height: 10),
            for (var i = 0; i < section.lines.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _SentenceLine(line: section.lines[i]),
            ],
          ],
        ),
      ),
    );
  }
}

class _SentenceLine extends StatelessWidget {
  const _SentenceLine({required this.line});

  final BigQuestionSentenceLine line;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = Text(line.text, style: theme.textTheme.bodyLarge);
    final label = line.label;
    if (label == null) return text;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: const BoxConstraints(minWidth: 64),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: theme.colorScheme.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.primary,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(child: text),
      ],
    );
  }
}
