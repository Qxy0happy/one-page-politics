import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/exam_progress.dart';
import '../../models/exam_question.dart';
import '../../providers/exam_bank_provider.dart';
import '../../providers/knowledge_provider.dart';
import '../../services/exam_technique_rules.dart';
import '../../theme/app_theme.dart';
import '../../widgets/exam_technique_sheet.dart';
import '../knowledge/knowledge_detail_page.dart';

class ExamQuestionPage extends StatefulWidget {
  const ExamQuestionPage({
    super.key,
    required this.questions,
    this.initialIndex = 0,
  }) : assert(questions.length > 0),
       assert(initialIndex >= 0 && initialIndex < questions.length);

  final List<ExamQuestion> questions;
  final int initialIndex;

  @override
  State<ExamQuestionPage> createState() => _ExamQuestionPageState();
}

class _ExamQuestionPageState extends State<ExamQuestionPage> {
  late final PageController _pageController;
  late final _SwipeLockPhysics _swipePhysics;
  late int _currentIndex;
  final Map<String, _QuestionSessionState> _sessions = {};
  var _swipeHintShown = false;
  String? _hintQuestionId;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _swipePhysics = _SwipeLockPhysics(_maxAllowedPage);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  int _maxAllowedPage() {
    final question = widget.questions[_currentIndex];
    final session = _sessions[question.id];
    if (session?.submitted ?? false) {
      return widget.questions.length - 1;
    }
    return _currentIndex;
  }

  _QuestionSessionState _sessionFor(
    ExamQuestion question,
    ExamBankProvider provider,
  ) {
    return _sessions.putIfAbsent(question.id, () {
      final progress = provider.progressFor(question.id);
      return _QuestionSessionState(
        selected: progress.selected.toSet(),
        submitted: progress.isAnswered,
      );
    });
  }

  void _toggleOption(
    ExamQuestion question,
    _QuestionSessionState session,
    String label,
  ) {
    if (session.submitted) return;
    setState(() {
      if (question.type == ExamType.single) {
        session.selected = {label};
      } else if (session.selected.contains(label)) {
        session.selected.remove(label);
      } else {
        session.selected.add(label);
      }
    });
  }

  Future<void> _submit(
    ExamQuestion question,
    _QuestionSessionState session,
  ) async {
    if (session.selected.isEmpty) return;
    await context.read<ExamBankProvider>().answer(
      question.id,
      session.selected.toList(),
    );
    if (!mounted) return;
    final showHint = !_swipeHintShown && widget.questions.length > 1;
    setState(() {
      session.submitted = true;
      if (showHint) {
        _swipeHintShown = true;
        _hintQuestionId = question.id;
      }
    });
  }

  void _redo(ExamQuestion question, _QuestionSessionState session) {
    setState(() {
      session.submitted = false;
      session.selected = {};
      if (_hintQuestionId == question.id) {
        _hintQuestionId = null;
      }
    });
  }

  void _handlePageChanged(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
      _hintQuestionId = null;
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
    final question = widget.questions[_currentIndex];
    final session = _sessionFor(question, provider);
    final progress = provider.progressFor(question.id);
    final starred = progress.starred;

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
              highlight: session.highlightTechniques,
              onHighlightChanged: (value) =>
                  setState(() => session.highlightTechniques = value),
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
      body: PageView.builder(
        key: const Key('examQuestionPager'),
        controller: _pageController,
        physics: _swipePhysics,
        onPageChanged: _handlePageChanged,
        itemCount: widget.questions.length,
        itemBuilder: (context, index) {
          final pageQuestion = widget.questions[index];
          final pageSession = _sessionFor(pageQuestion, provider);
          return _buildQuestionBody(
            context,
            question: pageQuestion,
            session: pageSession,
            progress: provider.progressFor(pageQuestion.id),
            knowledge: knowledge,
          );
        },
      ),
    );
  }

  Widget _buildQuestionBody(
    BuildContext context, {
    required ExamQuestion question,
    required _QuestionSessionState session,
    required ExamProgress progress,
    required KnowledgeProvider knowledge,
  }) {
    final theme = Theme.of(context);
    final muted = AppColors.muted(theme.brightness);
    final submitted = session.submitted;
    final correct = progress.correct;
    final multiple = question.type == ExamType.multiple;

    return ListView(
      key: PageStorageKey<String>('examQuestionScroll-${question.id}'),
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
                    final points = knowledge.points;
                    final index = points.indexWhere(
                      (candidate) => candidate.id == kpId,
                    );
                    if (index < 0) return;
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => KnowledgeDetailPage(
                          points: points,
                          initialIndex: index,
                        ),
                      ),
                    );
                  },
                ),
            for (final tag in question.tags) _Tag(text: tag),
          ],
        ),
        const SizedBox(height: 16),
        if (session.highlightTechniques)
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
            selected: session.selected.contains(option.label),
            submitted: submitted,
            correct: question.answer.contains(option.label),
            highlight: session.highlightTechniques,
            onTombstoneTap: _showTombstoneDetail,
            onTap: submitted
                ? null
                : () => _toggleOption(question, session, option.label),
          ),
        const SizedBox(height: 8),
        if (!submitted)
          FilledButton(
            onPressed: session.selected.isEmpty
                ? null
                : () => unawaited(_submit(question, session)),
            child: const Text('提交答案'),
          )
        else ...[
          Row(
            children: [
              Expanded(child: _FeedbackCard(correct: correct)),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _redo(question, session),
                child: const Text('重做'),
              ),
            ],
          ),
          if (progress.wrongCount > 0) ...[
            const SizedBox(height: 8),
            Text(
              '累计答错 ${progress.wrongCount} 次',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ],
          if (_hintQuestionId == question.id) ...[
            const SizedBox(height: 8),
            Text(
              '左右滑动切换题目',
              key: const Key('examSwipeHint'),
              style: TextStyle(fontSize: 12, color: muted, height: 1.5),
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
                // Flutter 3.50 的 ExpansionTile 按最近的 PageStorageKey 找槽位；
                // 自带 key 以免与 ListView 的滚动偏移共用同一槽位。
                key: PageStorageKey<String>('examAnalysis-${question.id}'),
                title: const Text('解析原文'),
                initiallyExpanded: session.analysisExpanded,
                onExpansionChanged: (value) => session.analysisExpanded = value,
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
          style: TextStyle(fontSize: 12, color: muted, height: 1.5),
        ),
      ],
    );
  }
}

class _QuestionSessionState {
  _QuestionSessionState({required this.selected, required this.submitted});

  Set<String> selected;
  bool submitted;
  bool highlightTechniques = false;
  bool analysisExpanded = false;
}

class _SwipeLockPhysics extends ClampingScrollPhysics {
  const _SwipeLockPhysics(this.maxPage, {super.parent});

  final int Function() maxPage;

  @override
  _SwipeLockPhysics applyTo(ScrollPhysics? ancestor) {
    return _SwipeLockPhysics(maxPage, parent: buildParent(ancestor));
  }

  @override
  double applyBoundaryConditions(ScrollMetrics position, double value) {
    final maxOffset = maxPage() * position.viewportDimension;
    if (value > maxOffset && position.pixels <= maxOffset) {
      return value - maxOffset;
    }
    return super.applyBoundaryConditions(position, value);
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

  String get _prefix => '${widget.option.label}. ';

  void _handleTapUp(Offset globalPosition) {
    final render = _textRenderKey.currentContext?.findRenderObject();
    if (render is RenderParagraph) {
      final local = render.globalToLocal(globalPosition);
      if (render.size.contains(local)) {
        final position = render.getPositionForOffset(local);
        final offset = position.offset - _prefix.length;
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

    final prefix = _prefix;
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
                      prefix: prefix,
                      text: option.text,
                      textKey: _textRenderKey,
                      style: const TextStyle(fontSize: 15, height: 1.5),
                      onTap: widget.onTombstoneTap,
                    )
                  : Text(
                      '$prefix${option.text}',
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
