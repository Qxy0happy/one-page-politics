import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/exam_progress.dart';
import '../../models/exam_question.dart';
import '../../providers/exam_bank_provider.dart';
import '../../theme/app_theme.dart';
import 'exam_question_page.dart';

/// 真题列表排序偏好的 SharedPreferences 键，值为 [ExamSort.name]。
const String examSortPreferenceKey = 'exam.sort';

class ExamBankPage extends StatefulWidget {
  const ExamBankPage({super.key});

  @override
  State<ExamBankPage> createState() => _ExamBankPageState();
}

class _ExamBankPageState extends State<ExamBankPage> {
  int? _year;
  ExamSubject? _subject;
  ExamType? _type;
  var _status = ExamStatusFilter.all;
  var _mapping = ExamMappingFilter.all;
  String? _tag;
  var _sort = ExamSort.yearDesc;
  SharedPreferences? _prefs;
  var _sortTouched = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadSortPreference());
  }

  Future<void> _loadSortPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    _prefs = prefs;
    if (_sortTouched) return;
    final saved = examSortFromName(prefs.getString(examSortPreferenceKey));
    if (saved != _sort) setState(() => _sort = saved);
  }

  Future<void> _changeSort(ExamSort sort) async {
    if (sort == _sort) return;
    _sortTouched = true;
    setState(() => _sort = sort);
    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.setString(examSortPreferenceKey, sort.name);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('真题')),
      body: Consumer<ExamBankProvider>(
        builder: (context, provider, _) {
          if (provider.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          final error = provider.error;
          if (error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(error, textAlign: TextAlign.center),
              ),
            );
          }
          if (provider.questions.isEmpty) {
            return const Center(child: Text('题库还没有真题'));
          }

          final years =
              provider.questions
                  .map((question) => question.year)
                  .toSet()
                  .toList()
                ..sort((a, b) => b.compareTo(a));
          final tags =
              provider.questions
                  .expand((question) => question.tags)
                  .toSet()
                  .toList()
                ..sort();
          final filtered = provider.filtered(
            year: _year,
            subject: _subject,
            type: _type,
            status: _status,
            mapping: _mapping,
            tag: _tag,
            sort: _sort,
          );

          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: _Summary(
                  provider: provider,
                  sort: _sort,
                  onSortChanged: (sort) => unawaited(_changeSort(sort)),
                ),
              ),
              SliverToBoxAdapter(
                child: _YearFilter(
                  years: years,
                  value: _year,
                  onChanged: (value) => setState(() => _year = value),
                ),
              ),
              SliverToBoxAdapter(
                child: _SubjectFilter(
                  value: _subject,
                  onChanged: (value) => setState(() => _subject = value),
                ),
              ),
              SliverToBoxAdapter(
                child: _TypeFilter(
                  value: _type,
                  onChanged: (value) => setState(() => _type = value),
                ),
              ),
              SliverToBoxAdapter(
                child: _StatusFilterBar(
                  provider: provider,
                  value: _status,
                  onChanged: (value) => setState(() => _status = value),
                ),
              ),
              SliverToBoxAdapter(
                child: _MappingFilterBar(
                  provider: provider,
                  value: _mapping,
                  onChanged: (value) => setState(() => _mapping = value),
                ),
              ),
              SliverToBoxAdapter(
                child: _TagFilter(
                  tags: tags,
                  value: _tag,
                  onChanged: (value) => setState(() => _tag = value),
                ),
              ),
              if (provider.progressError != null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Text(
                      provider.progressError!,
                      style: const TextStyle(
                        color: AppColors.red,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              if (filtered.isEmpty)
                const SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(child: Text('没有符合筛选的真题')),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.only(top: 4, bottom: 16),
                  sliver: SliverList.builder(
                    itemCount: filtered.length,
                    itemBuilder: (context, index) => _QuestionTile(
                      question: filtered[index],
                      sequence: filtered,
                      index: index,
                      status: provider.statusFor(filtered[index].id),
                      starred: provider.isStarred(filtered[index].id),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.provider,
    required this.sort,
    required this.onSortChanged,
  });

  final ExamBankProvider provider;
  final ExamSort sort;
  final ValueChanged<ExamSort> onSortChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppColors.muted(theme.brightness);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '共 ${provider.questions.length} 道 · 已做 ${provider.doneCount} · '
              '正确率 ${(provider.accuracy * 100).round()}%',
              style: TextStyle(color: muted),
            ),
          ),
          PopupMenuButton<ExamSort>(
            key: const Key('examSortButton'),
            tooltip: '切换排序',
            initialValue: sort,
            onSelected: onSortChanged,
            itemBuilder: (context) => [
              for (final option in ExamSort.values)
                PopupMenuItem<ExamSort>(
                  key: Key('examSortOption-${option.name}'),
                  value: option,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: option == sort
                            ? const Icon(Icons.check, size: 18)
                            : null,
                      ),
                      Text(option.label),
                    ],
                  ),
                ),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '排序：${sort.label}',
                    style: TextStyle(color: theme.colorScheme.primary),
                  ),
                  Icon(
                    Icons.arrow_drop_down,
                    size: 20,
                    color: theme.colorScheme.primary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

typedef _FilterChipItem = ({
  Key key,
  String label,
  bool selected,
  VoidCallback onSelected,
});

/// 横向筛选行；六组筛选共用，Key 由各筛选自行提供。
class _FilterChipRow extends StatelessWidget {
  const _FilterChipRow({
    required this.items,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 0),
  });

  final List<_FilterChipItem> items;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (var index = 0; index < items.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            ChoiceChip(
              key: items[index].key,
              label: Text(items[index].label),
              selected: items[index].selected,
              onSelected: (_) => items[index].onSelected(),
            ),
          ],
        ],
      ),
    );
  }
}

class _YearFilter extends StatelessWidget {
  const _YearFilter({
    required this.years,
    required this.value,
    required this.onChanged,
  });

  final List<int> years;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    return _FilterChipRow(
      items: [
        (
          key: const Key('examYearFilter-all'),
          label: '全部年份',
          selected: value == null,
          onSelected: () => onChanged(null),
        ),
        for (final year in years)
          (
            key: Key('examYearFilter-$year'),
            label: '$year',
            selected: value == year,
            onSelected: () => onChanged(year),
          ),
      ],
    );
  }
}

class _SubjectFilter extends StatelessWidget {
  const _SubjectFilter({required this.value, required this.onChanged});

  final ExamSubject? value;
  final ValueChanged<ExamSubject?> onChanged;

  @override
  Widget build(BuildContext context) {
    return _FilterChipRow(
      items: [
        (
          key: const Key('examSubjectFilter-all'),
          label: '全部科目',
          selected: value == null,
          onSelected: () => onChanged(null),
        ),
        for (final subject in ExamSubject.values)
          (
            key: Key('examSubjectFilter-${subject.name}'),
            label: subject.label,
            selected: value == subject,
            onSelected: () => onChanged(subject),
          ),
      ],
    );
  }
}

class _TypeFilter extends StatelessWidget {
  const _TypeFilter({required this.value, required this.onChanged});

  final ExamType? value;
  final ValueChanged<ExamType?> onChanged;

  @override
  Widget build(BuildContext context) {
    return _FilterChipRow(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      items: [
        (
          key: const Key('examTypeFilter-all'),
          label: '全部题型',
          selected: value == null,
          onSelected: () => onChanged(null),
        ),
        for (final type in ExamType.values)
          (
            key: Key('examTypeFilter-${type.name}'),
            label: type.label,
            selected: value == type,
            onSelected: () => onChanged(type),
          ),
      ],
    );
  }
}

class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({
    required this.provider,
    required this.value,
    required this.onChanged,
  });

  final ExamBankProvider provider;
  final ExamStatusFilter value;
  final ValueChanged<ExamStatusFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final counts = {
      ExamStatusFilter.all: provider.questions.length,
      ExamStatusFilter.unseen: provider.questions.length - provider.doneCount,
      ExamStatusFilter.correct: provider.correctCount,
      ExamStatusFilter.wrong: provider.wrongCount,
      ExamStatusFilter.starred: provider.starredCount,
    };
    return _FilterChipRow(
      items: [
        for (final filter in ExamStatusFilter.values)
          (
            key: Key('examStatusFilter-${filter.name}'),
            label: '${filter.label} ${counts[filter]}',
            selected: value == filter,
            onSelected: () => onChanged(filter),
          ),
      ],
    );
  }
}

class _MappingFilterBar extends StatelessWidget {
  const _MappingFilterBar({
    required this.provider,
    required this.value,
    required this.onChanged,
  });

  final ExamBankProvider provider;
  final ExamMappingFilter value;
  final ValueChanged<ExamMappingFilter> onChanged;

  @override
  Widget build(BuildContext context) {
    final counts = {
      ExamMappingFilter.all: provider.questions.length,
      ExamMappingFilter.mapped: provider.mappedQuestionCount,
      ExamMappingFilter.unmapped: provider.unmappedQuestionCount,
    };
    return _FilterChipRow(
      items: [
        for (final filter in ExamMappingFilter.values)
          (
            key: Key('examMappingFilter-${filter.name}'),
            label: '${filter.label} ${counts[filter]}',
            selected: value == filter,
            onSelected: () => onChanged(filter),
          ),
      ],
    );
  }
}

class _TagFilter extends StatelessWidget {
  const _TagFilter({
    required this.tags,
    required this.value,
    required this.onChanged,
  });

  final List<String> tags;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) return const SizedBox.shrink();
    return _FilterChipRow(
      items: [
        (
          key: const Key('examTagFilter-all'),
          label: '全部标签',
          selected: value == null,
          onSelected: () => onChanged(null),
        ),
        for (final tag in tags)
          (
            key: Key('examTagFilter-$tag'),
            label: tag,
            selected: value == tag,
            onSelected: () => onChanged(tag),
          ),
      ],
    );
  }
}

class _QuestionTile extends StatelessWidget {
  const _QuestionTile({
    required this.question,
    required this.sequence,
    required this.index,
    required this.status,
    required this.starred,
  });

  final ExamQuestion question;
  final List<ExamQuestion> sequence;
  final int index;
  final ExamAnswerStatus status;
  final bool starred;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.muted(brightness);
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) =>
                ExamQuestionPage(questions: sequence, initialIndex: index),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${question.id} · ${question.subject.label} · '
                      '${question.type.label}',
                      style: Theme.of(context).textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      question.stem,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: muted, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Tooltip(
                    message: status.label,
                    child: _statusIcon(status, muted),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    starred ? Icons.star : Icons.star_border,
                    size: 18,
                    color: starred ? AppColors.amber : muted,
                  ),
                  Icon(Icons.chevron_right, color: muted),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _statusIcon(ExamAnswerStatus status, Color muted) {
  return switch (status) {
    ExamAnswerStatus.unseen => Icon(
      Icons.radio_button_unchecked,
      size: 18,
      color: muted,
    ),
    ExamAnswerStatus.correct => const Icon(
      Icons.check_circle,
      size: 18,
      color: AppColors.green,
    ),
    ExamAnswerStatus.wrong => const Icon(
      Icons.cancel,
      size: 18,
      color: AppColors.red,
    ),
  };
}
