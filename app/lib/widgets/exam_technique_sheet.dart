import 'package:material_ui/material_ui.dart';

import '../data/toolbox_seed_data.dart';
import '../models/exam_question.dart';
import '../services/exam_technique_rules.dart';
import '../theme/app_theme.dart';

Future<void> showExamTechniqueSheet(
  BuildContext context, {
  required ExamQuestion question,
  required bool highlight,
  required ValueChanged<bool> onHighlightChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => ExamTechniqueSheet(
      question: question,
      highlight: highlight,
      onHighlightChanged: onHighlightChanged,
    ),
  );
}

/// 真题答题页的「选择题技巧」底部面板。
class ExamTechniqueSheet extends StatefulWidget {
  const ExamTechniqueSheet({
    super.key,
    required this.question,
    required this.highlight,
    required this.onHighlightChanged,
  });

  final ExamQuestion question;
  final bool highlight;
  final ValueChanged<bool> onHighlightChanged;

  @override
  State<ExamTechniqueSheet> createState() => _ExamTechniqueSheetState();
}

class _ExamTechniqueSheetState extends State<ExamTechniqueSheet> {
  late bool _highlight = widget.highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppColors.muted(theme.brightness);
    final question = widget.question;
    final multiple = question.type == ExamType.multiple;
    final matches = _collectMatches(question);
    final grouped = _groupByCategory(matches);

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: ListView(
        key: const Key('examTechniqueSheet'),
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          Text('选择题技巧', style: theme.textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text(
            '轻提示：不强制流程，不阻断答题，也不改判分。',
            style: TextStyle(fontSize: 12, color: muted),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: '先看最后一句设问',
            subtitle: '材料很长时，先看这里',
            child: Text(
              lastQuestionSentence(question.stem),
              key: const Key('examTechniqueLastQuestion'),
              style: const TextStyle(fontSize: 15, height: 1.6),
            ),
          ),
          const SizedBox(height: 10),
          _SectionCard(
            title: multiple ? '多选疑罪从无' : '单选四步',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final step in _stepsFor(multiple))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '· $step',
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _SectionCard(
            title: '本题墓碑词',
            child: grouped.isEmpty
                ? Text(
                    '本题没有命中墓碑词表，仍按设问与主体判断',
                    style: TextStyle(fontSize: 13, color: muted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final category in tombstoneCategories)
                        if (grouped[category.name] case final words?)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  category.name,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final entry in words.entries)
                                      _WordChip(
                                        text: '${entry.key} ×${entry.value}',
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
          ),
          const SizedBox(height: 6),
          Card(
            child: SwitchListTile(
              key: const Key('examTechniqueHighlightSwitch'),
              value: _highlight,
              onChanged: (value) {
                setState(() => _highlight = value);
                widget.onHighlightChanged(value);
              },
              title: const Text('在题目中标出墓碑词'),
              subtitle: const Text('只加背景与下划线，不改选项底色'),
            ),
          ),
          const SizedBox(height: 6),
          Card(
            child: ExpansionTile(
              key: const Key('examTechniqueAbang'),
              title: const Text('阿榜补充'),
              subtitle: const Text('默认折叠，需要时展开'),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                _AbangBlock(title: '主体匹配', text: '先看题干问的是谁；选项主体与题干不一致，直接排除。'),
                _AbangBlock(title: '感情色彩', text: '褒义题不选贬义表述，反之亦然。'),
                _AbangBlock(title: '选项间逻辑', text: '互相矛盾的选项至少一错；表述相近的选项找共同点。'),
                _AbangBlock(title: '判断顺序', text: '先排必错（唯心、范围错配），再比程度，最后回到设问。'),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '墓碑词是信号，不是自动死刑；最终以设问、主体与材料为准。',
            style: TextStyle(fontSize: 12, height: 1.5, color: muted),
          ),
        ],
      ),
    );
  }

  static List<String> _stepsFor(bool multiple) {
    if (multiple) {
      return const [
        '至少选两个：多选题不选满两个多半丢分。',
        '找错不找对：对的选项太多，只找明显错误项；排不掉就选。',
        '每排除一项都要有理由。',
        '「有利于 / 有助于」是白名单：含正反两面仍选。',
      ];
    }
    return const [
      '读题画圈：勾出设问主体与墓碑词。',
      '先错后对、夹逼：先排明显错误项，排完三个即选剩下。',
      '三项连连看：选项之间互相印证，找共同指向。',
      '二选一选最对应题干的。',
    ];
  }

  static List<TombstoneMatch> _collectMatches(ExamQuestion question) {
    return [
      ...findTombstoneMatches(question.stem),
      for (final option in question.options)
        ...findTombstoneMatches(option.text),
    ];
  }

  static Map<String, Map<String, int>> _groupByCategory(
    List<TombstoneMatch> matches,
  ) {
    final grouped = <String, Map<String, int>>{};
    for (final match in matches) {
      for (final category in match.categories) {
        final words = grouped.putIfAbsent(category.name, () => <String, int>{});
        words[match.word] = (words[match.word] ?? 0) + 1;
      }
    }
    return grouped;
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, this.subtitle, required this.child});

  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.muted(Theme.of(context).brightness);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: Theme.of(context).textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle!, style: TextStyle(fontSize: 12, color: muted)),
            ],
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _WordChip extends StatelessWidget {
  const _WordChip({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.amber,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _AbangBlock extends StatelessWidget {
  const _AbangBlock({required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(text, style: const TextStyle(fontSize: 13, height: 1.5)),
        ],
      ),
    );
  }
}
