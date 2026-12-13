import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/exam_question.dart';
import '../../providers/exam_bank_provider.dart';
import '../../providers/knowledge_provider.dart';
import '../../services/exam_technique_rules.dart';
import '../../theme/app_theme.dart';
import '../../widgets/exam_technique_sheet.dart';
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
  var _highlightTechniques = false;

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

  void _showTombstoneDetail(TombstoneMatch match) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        final muted = AppColors.muted(theme.brightness);
        return SafeArea(
          top: false,
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
            children: [
              Text('墓碑词：${match.word}', style: theme.textTheme.headlineSmall),
              const SizedBox(height: 4),
              Text(
                '同一词可能属于多个类别，全部列出；最终以设问、主体与材料为准。',
                style: TextStyle(fontSize: 12, color: muted, height: 1.5),
              ),
              const SizedBox(height: 12),
              for (final category in match.categories)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '处理：${category.strategy}',
                          style: const TextStyle(fontSize: 14, height: 1.5),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '边界：${category.boundary}',
                          style: const TextStyle(fontSize: 13, height: 1.5),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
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
            key: const Key('examTechniqueButton'),
            tooltip: '选择题技巧',
            onPressed: () => showExamTechniqueSheet(
              context,
              question: question,
              highlight: _highlightTechniques,
              onHighlightChanged: (value) =>
                  setState(() => _highlightTechniques = value),
            ),
            icon: const Icon(Icons.lightbulb_outline),
          ),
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
          if (_highlightTechniques)
            _HighlightedText(
              text: question.stem,
              textKey: const Key('examQuestionStem'),
              style: const TextStyle(fontSize: 16, height: 1.6),
              onTap: _showTombstoneDetail,
            )
          else
            Text(
              question.stem,
              key: const Key('examQuestionStem'),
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
              highlight: _highlightTechniques,
              onTombstoneTap: _showTombstoneDetail,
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

class _OptionTile extends StatefulWidget {
  const _OptionTile({
    required this.option,
    required this.multiple,
    required this.selected,
    required this.submitted,
    required this.correct,
    required this.highlight,
    required this.onTombstoneTap,
    this.onTap,
  });

  final ExamOption option;
  final bool multiple;
  final bool selected;
  final bool submitted;
  final bool correct;
  final bool highlight;
  final ValueChanged<TombstoneMatch> onTombstoneTap;
  final VoidCallback? onTap;

  @override
  State<_OptionTile> createState() => _OptionTileState();
}

class _OptionTileState extends State<_OptionTile> {
  final _textRenderKey = GlobalKey();

  void _handleTapUp(Offset globalPosition) {
    final render = _textRenderKey.currentContext?.findRenderObject();
    if (render is RenderParagraph) {
      final local = render.globalToLocal(globalPosition);
      if (render.size.contains(local)) {
        final position = render.getPositionForOffset(local);
        final prefixLength = '${widget.option.label}. '.length;
        final offset = position.offset - prefixLength;
        if (offset >= 0) {
          for (final match in findTombstoneMatches(widget.option.text)) {
            if (offset >= match.start && offset < match.end) {
              widget.onTombstoneTap(match);
              return;
            }
          }
        }
      }
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final option = widget.option;
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.muted(brightness);
    var border = muted.withValues(alpha: 0.25);
    Color? background;
    IconData icon;
    Color iconColor;
    if (widget.submitted) {
      if (widget.correct) {
        border = AppColors.green;
        background = AppColors.green.withValues(alpha: 0.10);
        icon = Icons.check_circle;
        iconColor = AppColors.green;
      } else if (widget.selected) {
        border = AppColors.red;
        background = AppColors.red.withValues(alpha: 0.10);
        icon = Icons.cancel;
        iconColor = AppColors.red;
      } else {
        icon = widget.multiple
            ? Icons.check_box_outline_blank
            : Icons.radio_button_unchecked;
        iconColor = muted;
      }
    } else {
      if (widget.selected) {
        border = AppColors.blue;
        background = AppColors.blue.withValues(alpha: 0.10);
      }
      icon = widget.multiple
          ? (widget.selected ? Icons.check_box : Icons.check_box_outline_blank)
          : (widget.selected
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked);
      iconColor = widget.selected ? AppColors.blue : muted;
    }

    final content = Container(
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
            child: KeyedSubtree(
              key: Key('examOptionText-${option.label}'),
              child: widget.highlight
                  ? _HighlightedText(
                      prefix: '${option.label}. ',
                      text: option.text,
                      textKey: _textRenderKey,
                      style: const TextStyle(fontSize: 15, height: 1.5),
                      onTap: widget.onTombstoneTap,
                    )
                  : Text(
                      '${option.label}. ${option.text}',
                      style: const TextStyle(fontSize: 15, height: 1.5),
                    ),
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: background ?? AppColors.card(brightness),
        borderRadius: BorderRadius.circular(12),
        child: widget.highlight
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: widget.onTap == null
                    ? null
                    : (details) => _handleTapUp(details.globalPosition),
                child: content,
              )
            : InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: widget.onTap,
                child: content,
              ),
      ),
    );
  }
}

class _HighlightedText extends StatefulWidget {
  const _HighlightedText({
    required this.text,
    required this.style,
    required this.onTap,
    this.prefix = '',
    this.textKey,
  });

  final String text;
  final String prefix;
  final TextStyle? style;
  final ValueChanged<TombstoneMatch> onTap;
  final Key? textKey;

  @override
  State<_HighlightedText> createState() => _HighlightedTextState();
}

class _HighlightedTextState extends State<_HighlightedText> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  void _disposeRecognizers() {
    for (final recognizer in _recognizers) {
      recognizer.dispose();
    }
    _recognizers.clear();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final spans = <InlineSpan>[];
    if (widget.prefix.isNotEmpty) {
      spans.add(TextSpan(text: widget.prefix));
    }
    final text = widget.text;
    final matches = findTombstoneMatches(text);
    var cursor = 0;
    for (final match in matches) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      final recognizer = TapGestureRecognizer()
        ..onTap = () => widget.onTap(match);
      _recognizers.add(recognizer);
      spans.add(
        TextSpan(
          text: text.substring(match.start, match.end),
          recognizer: recognizer,
          style: TextStyle(
            backgroundColor: AppColors.amber.withValues(alpha: 0.32),
            decoration: TextDecoration.underline,
            decorationColor: AppColors.amber,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return Text.rich(
      TextSpan(style: widget.style, children: spans),
      key: widget.textKey,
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
