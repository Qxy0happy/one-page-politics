import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/exam_question.dart';
import '../../providers/exam_bank_provider.dart';
import '../../providers/knowledge_provider.dart';
import '../../theme/app_theme.dart';
import '../knowledge/knowledge_detail_page.dart';

class ExamQuestionPage extends StatefulWidget {
  const ExamQuestionPage({super.key, required this.question});

  final ExamQuestion question;

  @override
  State<ExamQuestionPage> createState() => _ExamQuestionPageState();
}

class _ExamQuestionPageState extends State<ExamQuestionPage> {
  Set<String> _selected = {};
  var _submitted = false;

  @override
  void initState() {
    super.initState();
    final progress = context.read<ExamBankProvider>().progressFor(
      widget.question.id,
    );
    _selected = progress.selected.toSet();
    _submitted = progress.isAnswered;
  }

  void _toggle(String label) {
    if (_submitted) return;
    setState(() {
      if (widget.question.type == ExamType.single) {
        _selected = {label};
      } else if (_selected.contains(label)) {
        _selected.remove(label);
      } else {
        _selected.add(label);
      }
    });
  }

  Future<void> _submit() async {
    if (_selected.isEmpty) return;
    await context.read<ExamBankProvider>().answer(
      widget.question.id,
      _selected.toList(),
    );
    if (!mounted) return;
    setState(() => _submitted = true);
  }

  void _redo() {
    setState(() {
      _submitted = false;
      _selected = {};
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ExamBankProvider>();
    final knowledge = context.watch<KnowledgeProvider>();
    final progress = provider.progressFor(widget.question.id);
    final starred = progress.starred;
    final submitted = _submitted;
    final correct = progress.correct;
    final multiple = widget.question.type == ExamType.multiple;
    final question = widget.question;

    return Scaffold(
      appBar: AppBar(
        title: Text(question.id),
        actions: [
          IconButton(
            key: const Key('examQuestionStar'),
            tooltip: starred ? '取消标星' : '标星',
            onPressed: () => unawaited(provider.toggleStar(question.id)),
            icon: Icon(
              starred ? Icons.star : Icons.star_border,
              color: starred ? AppColors.amber : null,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _Tag(text: '${question.year} 年'),
              _Tag(text: question.subject.label),
              _Tag(text: question.type.label),
              if (question.kpIds.isEmpty)
                const _Tag(text: '未归类')
              else
                for (final kpId in question.kpIds)
                  _KnowledgeChip(
                    id: kpId,
                    onPressed: () {
                      final point = knowledge.pointById(kpId);
                      if (point == null) return;
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => KnowledgeDetailPage(point: point),
                        ),
                      );
                    },
                  ),
              for (final tag in question.tags) _Tag(text: tag),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            question.stem,
            style: const TextStyle(fontSize: 16, height: 1.6),
          ),
          const SizedBox(height: 16),
          for (final option in question.options)
            _OptionTile(
              option: option,
              multiple: multiple,
              selected: _selected.contains(option.label),
              submitted: submitted,
              correct: question.answer.contains(option.label),
              onTap: submitted ? null : () => _toggle(option.label),
            ),
          const SizedBox(height: 8),
          if (!submitted)
            FilledButton(
              onPressed: _selected.isEmpty ? null : () => unawaited(_submit()),
              child: const Text('提交答案'),
            )
          else ...[
            Row(
              children: [
                Expanded(child: _FeedbackCard(correct: correct)),
                const SizedBox(width: 8),
                TextButton(onPressed: _redo, child: const Text('重做')),
              ],
            ),
            if (progress.wrongCount > 0) ...[
              const SizedBox(height: 8),
              Text(
                '累计答错 ${progress.wrongCount} 次',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.muted(Theme.of(context).brightness),
                ),
              ),
            ],
            const SizedBox(height: 12),
            _AnswerCard(answer: question.answer.join()),
            const SizedBox(height: 12),
            _SectionCard(
              title: '解析摘要',
              child: Text(
                question.summary,
                style: const TextStyle(fontSize: 15, height: 1.6),
              ),
            ),
            if (question.analysis.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Card(
                child: ExpansionTile(
                  title: const Text('解析原文'),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  expandedCrossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      question.analysis,
                      style: const TextStyle(fontSize: 14, height: 1.6),
                    ),
                  ],
                ),
              ),
            ],
          ],
          const SizedBox(height: 16),
          Text(
            '来源：${question.source}',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.muted(Theme.of(context).brightness),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  const _OptionTile({
    required this.option,
    required this.multiple,
    required this.selected,
    required this.submitted,
    required this.correct,
    this.onTap,
  });

  final ExamOption option;
  final bool multiple;
  final bool selected;
  final bool submitted;
  final bool correct;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.muted(brightness);
    var border = muted.withValues(alpha: 0.25);
    Color? background;
    IconData icon;
    Color iconColor;
    if (submitted) {
      if (correct) {
        border = AppColors.green;
        background = AppColors.green.withValues(alpha: 0.10);
        icon = Icons.check_circle;
        iconColor = AppColors.green;
      } else if (selected) {
        border = AppColors.red;
        background = AppColors.red.withValues(alpha: 0.10);
        icon = Icons.cancel;
        iconColor = AppColors.red;
      } else {
        icon = multiple
            ? Icons.check_box_outline_blank
            : Icons.radio_button_unchecked;
        iconColor = muted;
      }
    } else {
      if (selected) {
        border = AppColors.blue;
        background = AppColors.blue.withValues(alpha: 0.10);
      }
      icon = multiple
          ? (selected ? Icons.check_box : Icons.check_box_outline_blank)
          : (selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked);
      iconColor = selected ? AppColors.blue : muted;
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: background ?? AppColors.card(brightness),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: iconColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${option.label}. ${option.text}',
                    style: const TextStyle(fontSize: 15, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FeedbackCard extends StatelessWidget {
  const _FeedbackCard({required this.correct});

  final bool correct;

  @override
  Widget build(BuildContext context) {
    final color = correct ? AppColors.green : AppColors.red;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            correct ? Icons.check_circle : Icons.cancel,
            color: color,
            size: 20,
          ),
          const SizedBox(width: 8),
          Text(
            correct ? '回答正确' : '回答错误',
            style: TextStyle(fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.answer});

  final String answer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.check_circle_outline,
            color: AppColors.amber,
            size: 20,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '答案：$answer',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.card(brightness),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: AppColors.muted(brightness),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _KnowledgeChip extends StatelessWidget {
  const _KnowledgeChip({required this.id, required this.onPressed});

  final String id;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      key: Key('examKnowledgeChip-$id'),
      label: Text(id),
      onPressed: onPressed,
    );
  }
}
