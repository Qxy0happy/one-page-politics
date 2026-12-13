import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../services/exam_technique_rules.dart';
import '../theme/app_theme.dart';

/// 抄材料技巧：2026 考研第 34 题样例与粘贴材料分析。
class CopyMaterialPage extends StatefulWidget {
  const CopyMaterialPage({super.key});

  @override
  State<CopyMaterialPage> createState() => _CopyMaterialPageState();
}

class _CopyMaterialPageState extends State<CopyMaterialPage> {
  var _segment = 0;
  final _material = TextEditingController();
  final _stem = TextEditingController();
  CopyMaterialAnalysis? _analysis;

  @override
  void dispose() {
    _material.dispose();
    _stem.dispose();
    super.dispose();
  }

  void _analyze() {
    final text = _material.text.trim();
    if (text.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() => _analysis = analyzeCopyMaterial(text));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('抄材料技巧')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(
                    value: 0,
                    label: Text('真题样例', key: Key('copyMaterialSegmentSample')),
                    icon: Icon(Icons.menu_book_outlined),
                  ),
                  ButtonSegment(
                    value: 1,
                    label: Text('粘贴材料', key: Key('copyMaterialSegmentPaste')),
                    icon: Icon(Icons.content_paste),
                  ),
                ],
                selected: {_segment},
                showSelectedIcon: false,
                onSelectionChanged: (value) =>
                    setState(() => _segment = value.first),
              ),
            ),
            Expanded(
              child: IndexedStack(
                index: _segment,
                children: [
                  const _SampleView(),
                  _PasteView(
                    material: _material,
                    stem: _stem,
                    analysis: _analysis,
                    onMaterialChanged: () => setState(() {}),
                    onAnalyze: _analyze,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

const _sampleMaterial =
    '在资本主义生产过程中，资本的技术构成与资本的价值构成之间存在密切联系。'
    '资本技术构成的这一变化，即生产资料与劳动力比例的变化，又反映在资本的价值构成上，'
    '即不变资本与可变资本比例的变化。\n\n'
    '《马克思恩格斯文集》第五卷指出：「资本的不变部分比可变部分日益相对增长。」'
    '例如，在某一生产部门中，起初生产资料与劳动力的比例为 50% 对 50%，'
    '后来随着技术进步提高到 80% 对 20%。\n\n'
    '马克思在分析资本积累时强调，资本技术构成的变化会引起资本价值构成的变化，'
    '但二者并不是简单的线性对应关系。';

const _sampleTerms = [
  _SampleTerm('50%', _SampleMark.number),
  _SampleTerm('80%', _SampleMark.number),
  _SampleTerm('20%', _SampleMark.number),
  _SampleTerm('《马克思恩格斯文集》第五卷', _SampleMark.citation),
  _SampleTerm('例如', _SampleMark.example),
];

enum _SampleMark { number, citation, example }

class _SampleTerm {
  const _SampleTerm(this.term, this.mark);

  final String term;
  final _SampleMark mark;
}

class _SampleView extends StatelessWidget {
  const _SampleView();

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.muted(Theme.of(context).brightness);
    return ListView(
      key: const Key('copyMaterialSampleList'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Pill('2026 考研'),
            _Pill('第 34 题'),
            _Pill('马原'),
            _Pill('材料分析'),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '材料 1',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    style: const TextStyle(fontSize: 15, height: 1.7),
                    children: _materialSpans(),
                  ),
                  key: const Key('copyMaterialSampleText'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _LegendCard(muted: muted),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '设问',
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                const Text(
                  '（1）说明资本的技术构成与资本价值构成的内在联系及发展趋势。（5 分）',
                  style: TextStyle(fontSize: 15, height: 1.6),
                ),
                const SizedBox(height: 6),
                const Text(
                  '（2）运用科学技术是第一生产力的观点，说明以数字技术为核心的新兴技术如何推动生产力的发展。（5 分）',
                  style: TextStyle(fontSize: 15, height: 1.6),
                ),
                const SizedBox(height: 8),
                Text(
                  '本演示以第（1）问为例',
                  style: TextStyle(fontSize: 12, color: muted),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        const _SampleStepCard(
          title: '四不抄',
          icon: Icons.block_outlined,
          children: [
            _BulletLine('文学化表达'),
            _BulletLine('比喻修辞'),
            _BulletLine('普通人的讲话'),
            _BulletLine('具体数字或过于具体的例子'),
            SizedBox(height: 6),
            _BulletLine('材料高亮与下方图例对应；数字、出处、例子都不照抄。'),
          ],
        ),
        const SizedBox(height: 10),
        const _SampleStepCard(
          title: '定位',
          icon: Icons.center_focus_strong_outlined,
          children: [
            _TargetLine(
              text: '「资本技术构成的这一变化……又反映在资本的价值构成上」',
              status: '可抄',
              note: '回答内在联系。',
            ),
            _TargetLine(
              text: '「资本的不变部分比可变部分日益相对增长」',
              status: '可抄',
              note: '回答发展趋势。',
            ),
            _TargetLine(
              text: '「起初 50% 对 50%……后来 80% 对 20%」',
              status: '需改写',
              note: '不照抄数字，改成比例变化。',
            ),
          ],
        ),
        const SizedBox(height: 10),
        const _SampleStepCard(
          title: '降重',
          icon: Icons.swap_horiz,
          children: [
            _RewriteLine(
              before: '起初 50% 对 50%，后来 80% 对 20%',
              after: '生产资料占资本的比例提高，劳动力占资本的比例降低，资本有机构成呈提高趋势。',
            ),
            SizedBox(height: 10),
            _RewriteLine(
              before: '例如，在某一生产部门中……',
              after: '删除具体例子，保留「技术进步推动资本技术构成提高」的规律。',
            ),
          ],
        ),
        const SizedBox(height: 10),
        const _TemplateGenerator(),
        const SizedBox(height: 12),
        Text(
          '来源：2026 考研真题第 34 题；材料摘自《马克思恩格斯文集》第五卷。',
          style: TextStyle(fontSize: 12, color: muted, height: 1.5),
        ),
        const SizedBox(height: 8),
        Text(
          '标记是启发式提示，不判断语义；最终以题目、材料与设问为准。',
          style: TextStyle(fontSize: 12, color: muted, height: 1.5),
        ),
      ],
    );
  }

  List<InlineSpan> _materialSpans() {
    final hits = <({int start, int end, _SampleMark mark})>[];
    for (final term in _sampleTerms) {
      for (final match in RegExp(
        RegExp.escape(term.term),
      ).allMatches(_sampleMaterial)) {
        hits.add((start: match.start, end: match.end, mark: term.mark));
      }
    }
    hits.sort((left, right) => left.start.compareTo(right.start));
    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final hit in hits) {
      if (hit.start < cursor) continue;
      if (hit.start > cursor) {
        spans.add(TextSpan(text: _sampleMaterial.substring(cursor, hit.start)));
      }
      spans.add(
        TextSpan(
          text: _sampleMaterial.substring(hit.start, hit.end),
          style: TextStyle(
            backgroundColor: _markColor(hit.mark).withValues(alpha: 0.22),
            fontWeight: FontWeight.w600,
          ),
        ),
      );
      cursor = hit.end;
    }
    if (cursor < _sampleMaterial.length) {
      spans.add(TextSpan(text: _sampleMaterial.substring(cursor)));
    }
    return spans;
  }
}

Color _markColor(_SampleMark mark) => switch (mark) {
  _SampleMark.number => AppColors.amber,
  _SampleMark.citation => AppColors.blue,
  _SampleMark.example => AppColors.green,
};

class _LegendCard extends StatelessWidget {
  const _LegendCard({required this.muted});

  final Color muted;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '四不抄图例',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            _LegendLine(
              color: AppColors.amber,
              label: '具体数字',
              text: '50%、50%、80%、20% → 改写为比例变化',
            ),
            _LegendLine(
              color: AppColors.blue,
              label: '出处',
              text: '《马克思恩格斯文集》第五卷 → 不抄',
            ),
            _LegendLine(
              color: AppColors.green,
              label: '具体例子',
              text: '「例如」 → 概括或省略',
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendLine extends StatelessWidget {
  const _LegendLine({
    required this.color,
    required this.label,
    required this.text,
  });

  final Color color;
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 4, right: 8),
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$label：',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  TextSpan(text: text),
                ],
              ),
              style: const TextStyle(fontSize: 13, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _SampleStepCard extends StatelessWidget {
  const _SampleStepCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: AppColors.amber),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _BulletLine extends StatelessWidget {
  const _BulletLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text('· $text', style: const TextStyle(fontSize: 14, height: 1.5)),
    );
  }
}

class _TargetLine extends StatelessWidget {
  const _TargetLine({
    required this.text,
    required this.status,
    required this.note,
  });

  final String text;
  final String status;
  final String note;

  @override
  Widget build(BuildContext context) {
    final copyable = status == '可抄';
    final color = copyable ? AppColors.green : AppColors.amber;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StatusBadge(text: status, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 52, top: 2),
            child: Text(
              note,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.muted(Theme.of(context).brightness),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _RewriteLine extends StatelessWidget {
  const _RewriteLine({required this.before, required this.after});

  final String before;
  final String after;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.muted(Theme.of(context).brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'before',
          style: TextStyle(
            fontSize: 11,
            color: muted,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(before, style: TextStyle(fontSize: 13, height: 1.5, color: muted)),
        const SizedBox(height: 4),
        const Text(
          'after',
          style: TextStyle(
            fontSize: 11,
            color: AppColors.green,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(after, style: const TextStyle(fontSize: 14, height: 1.5)),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text);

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

class _PasteView extends StatelessWidget {
  const _PasteView({
    required this.material,
    required this.stem,
    required this.analysis,
    required this.onMaterialChanged,
    required this.onAnalyze,
  });

  final TextEditingController material;
  final TextEditingController stem;
  final CopyMaterialAnalysis? analysis;
  final VoidCallback onMaterialChanged;
  final VoidCallback onAnalyze;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.muted(Theme.of(context).brightness);
    final enabled = material.text.trim().isNotEmpty;
    return ListView(
      key: const Key('copyMaterialPasteList'),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        Text('粘贴材料', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 6),
        Text(
          '把材料与题干粘贴进来，应用只按表面特征标记，不判断语义。',
          style: TextStyle(fontSize: 13, color: muted, height: 1.5),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('copyMaterialInput'),
          controller: material,
          onChanged: (_) => onMaterialChanged(),
          minLines: 4,
          maxLines: 8,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          decoration: InputDecoration(
            labelText: '材料（必填）',
            hintText: '粘贴材料原文，按句末标点与换行分句。',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('copyMaterialStemInput'),
          controller: stem,
          onChanged: (_) => onMaterialChanged(),
          minLines: 1,
          maxLines: 3,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          decoration: InputDecoration(
            labelText: '题干（选填）',
            hintText: '只用于提取最后一句设问，不参与四不抄标记。',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          key: const Key('copyMaterialAnalyzeButton'),
          onPressed: enabled ? onAnalyze : null,
          icon: const Icon(Icons.search),
          label: const Text('分析'),
        ),
        if (analysis != null) ...[
          const SizedBox(height: 14),
          if (stem.text.trim().isNotEmpty)
            _LastQuestionCard(sentence: lastQuestionSentence(stem.text)),
          if (stem.text.trim().isNotEmpty) const SizedBox(height: 10),
          _SummaryCard(analysis: analysis!),
          const SizedBox(height: 10),
          _RewriteSection(analysis: analysis!),
          const SizedBox(height: 10),
          _CopyableSection(analysis: analysis!),
          const SizedBox(height: 10),
          const _TemplateGenerator(),
        ],
        const SizedBox(height: 12),
        Text(
          '标记是启发式提示，不判断语义；最终以题目、材料与设问为准。',
          style: TextStyle(fontSize: 12, color: muted, height: 1.5),
        ),
      ],
    );
  }
}

class _LastQuestionCard extends StatelessWidget {
  const _LastQuestionCard({required this.sentence});

  final String sentence;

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
              key: const Key('copyMaterialLastQuestion'),
              style: const TextStyle(fontSize: 15, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.analysis});

  final CopyMaterialAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        '共 ${analysis.totalSentences} 句 · 可直接抄 ${analysis.copyableCount} 句 · '
        '需改写 ${analysis.rewriteCount} 句 · 共 ${analysis.characterCount} 字',
        key: const Key('copyMaterialSummary'),
        style: const TextStyle(
          fontSize: 14,
          height: 1.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _RewriteSection extends StatelessWidget {
  const _RewriteSection({required this.analysis});

  final CopyMaterialAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final sentences = analysis.rewriteSentences;
    return _AnalysisCard(
      title: '需改写 / 不抄',
      count: sentences.length,
      emptyText: '没有命中四不抄规则的句子。',
      children: [
        for (final sentence in sentences)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sentence.text,
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final issue in sentence.issues)
                      _IssueChip(issue: issue),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _IssueChip extends StatelessWidget {
  const _IssueChip({required this.issue});

  final CopyMaterialIssue issue;

  @override
  Widget build(BuildContext context) {
    final color = switch (issue) {
      CopyMaterialIssue.number => AppColors.amber,
      CopyMaterialIssue.citation => AppColors.blue,
      CopyMaterialIssue.quotation => AppColors.purple,
      CopyMaterialIssue.metaphor => AppColors.teal,
      CopyMaterialIssue.example => AppColors.green,
      CopyMaterialIssue.longSentence => AppColors.red,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '${issue.label}：${issue.hint}',
        style: TextStyle(fontSize: 11, color: color, height: 1.4),
      ),
    );
  }
}

class _CopyableSection extends StatelessWidget {
  const _CopyableSection({required this.analysis});

  final CopyMaterialAnalysis analysis;

  @override
  Widget build(BuildContext context) {
    final sentences = analysis.copyableSentences;
    return _AnalysisCard(
      title: '可抄句',
      count: sentences.length,
      emptyText: '没有可直接照抄的句子，先概括再改写',
      children: [
        for (var index = 0; index < sentences.length; index++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    sentences[index].text,
                    style: const TextStyle(fontSize: 14, height: 1.5),
                  ),
                ),
                IconButton(
                  key: Key('copySentenceButton-$index'),
                  visualDensity: VisualDensity.compact,
                  tooltip: '复制可抄句',
                  onPressed: () => _copyText(context, sentences[index].text),
                  icon: const Icon(Icons.copy, size: 18),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _AnalysisCard extends StatelessWidget {
  const _AnalysisCard({
    required this.title,
    required this.count,
    required this.emptyText,
    required this.children,
  });

  final String title;
  final int count;
  final String emptyText;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count 句',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.muted(Theme.of(context).brightness),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (children.isEmpty)
              Text(
                emptyText,
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.muted(Theme.of(context).brightness),
                ),
              )
            else
              ...children,
          ],
        ),
      ),
    );
  }
}

class _TemplateGenerator extends StatefulWidget {
  const _TemplateGenerator();

  @override
  State<_TemplateGenerator> createState() => _TemplateGeneratorState();
}

class _TemplateGeneratorState extends State<_TemplateGenerator> {
  final _a = TextEditingController(text: '资本技术构成');
  final _b = TextEditingController(text: '资本价值构成');

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final templates = buildCopyMaterialTemplates(_a.text, _b.text);
    return Card(
      key: const Key('copyMaterialTemplates'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '帽子 / 车轱辘',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '填两个概念，生成帽子句与关系句。',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.muted(Theme.of(context).brightness),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('copyTemplateConceptA'),
                    controller: _a,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: '概念 A',
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const Key('copyTemplateConceptB'),
                    controller: _b,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: '概念 B',
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (!templates.isComplete)
              Text(
                '先填两个概念',
                key: const Key('copyTemplateEmpty'),
                style: TextStyle(
                  fontSize: 13,
                  color: AppColors.muted(Theme.of(context).brightness),
                ),
              )
            else ...[
              _TemplateLine(
                label: '帽子',
                text: templates.hat,
                textKey: const Key('copyTemplateHatText'),
                copyKey: const Key('copyTemplateCopyHat'),
              ),
              const SizedBox(height: 8),
              _TemplateLine(
                label: '车轱辘',
                text: templates.relation,
                textKey: const Key('copyTemplateRelationText'),
                copyKey: const Key('copyTemplateCopyRelation'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TemplateLine extends StatelessWidget {
  const _TemplateLine({
    required this.label,
    required this.text,
    required this.textKey,
    required this.copyKey,
  });

  final String label;
  final String text;
  final Key textKey;
  final Key copyKey;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _StatusBadge(text: label, color: AppColors.blue),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            key: textKey,
            style: const TextStyle(fontSize: 14, height: 1.5),
          ),
        ),
        IconButton(
          key: copyKey,
          visualDensity: VisualDensity.compact,
          tooltip: '复制 $label 句',
          onPressed: () => _copyText(context, text),
          icon: const Icon(Icons.copy, size: 18),
        ),
      ],
    );
  }
}

void _copyText(BuildContext context, String text) {
  Clipboard.setData(ClipboardData(text: text));
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(const SnackBar(content: Text('已复制')));
}
