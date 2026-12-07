import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/exam_progress.dart';
import '../../models/exam_question.dart';
import '../../providers/exam_bank_provider.dart';
import '../../theme/app_theme.dart';
import 'exam_question_page.dart';

enum ExamStatusFilter { all, unseen, correct, wrong, starred }

extension ExamStatusFilterX on ExamStatusFilter {
  String get label => switch (this) {
    ExamStatusFilter.all => '全部',
    ExamStatusFilter.unseen => '未做',
    ExamStatusFilter.correct => '做对',
    ExamStatusFilter.wrong => '做错',
    ExamStatusFilter.starred => '标星',
  };
}

enum ExamMappingFilter { all, mapped, unmapped }

extension ExamMappingFilterX on ExamMappingFilter {
  String get label => switch (this) {
    ExamMappingFilter.all => '全部',
    ExamMappingFilter.mapped => '已映射',
    ExamMappingFilter.unmapped => '未归类',
  };
}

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

  bool _matchesStatus(ExamQuestion question, ExamBankProvider provider) {
    final progress = provider.progressFor(question.id);
    return switch (_status) {
      ExamStatusFilter.all => true,
      ExamStatusFilter.unseen => !progress.isAnswered,
      ExamStatusFilter.correct => progress.status == ExamAnswerStatus.correct,
      ExamStatusFilter.wrong => progress.status == ExamAnswerStatus.wrong,
      ExamStatusFilter.starred => progress.starred,
    };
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
            return const Center(child: Text('题库还没有题目'));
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
          final filtered = provider.questions
              .where((question) {
                if (_year != null && question.year != _year) {
                  return false;
                }
                if (_subject != null && question.subject != _subject) {
                  return false;
                }
                if (_type != null && question.type != _type) {
                  return false;
                }
                if (_mapping == ExamMappingFilter.mapped &&
                    question.kpIds.isEmpty) {
                  return false;
                }
                if (_mapping == ExamMappingFilter.unmapped &&
                    question.kpIds.isNotEmpty) {
                  return false;
                }
                if (_tag != null && !question.tags.contains(_tag)) {
                  return false;
                }
                return _matchesStatus(question, provider);
              })
              .toList(growable: false);

          return Column(
            children: [
              _Summary(provider: provider),
              _YearFilter(
                years: years,
                value: _year,
                onChanged: (value) => setState(() => _year = value),
              ),
              _SubjectFilter(
                value: _subject,
                onChanged: (value) => setState(() => _subject = value),
              ),
              _TypeFilter(
                value: _type,
                onChanged: (value) => setState(() => _type = value),
              ),
              _StatusFilterBar(
                provider: provider,
                value: _status,
                onChanged: (value) => setState(() => _status = value),
              ),
              _MappingFilterBar(
                provider: provider,
                value: _mapping,
                onChanged: (value) => setState(() => _mapping = value),
              ),
              _TagFilter(
                tags: tags,
                value: _tag,
                onChanged: (value) => setState(() => _tag = value),
              ),
              if (provider.progressError != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Text(
                    provider.progressError!,
                    style: const TextStyle(color: AppColors.red, fontSize: 12),
                  ),
                ),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(child: Text('没有符合筛选的题目'))
                    : ListView.builder(
                        padding: const EdgeInsets.only(top: 4, bottom: 16),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) => _QuestionTile(
                          question: filtered[index],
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
  const _Summary({required this.provider});

  final ExamBankProvider provider;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          '共 ${provider.questions.length} 道 · 已做 ${provider.doneCount} · '
          '正确率 ${(provider.accuracy * 100).round()}%',
          style: TextStyle(
            color: AppColors.muted(Theme.of(context).brightness),
          ),
        ),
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('examYearFilter-all'),
            label: const Text('全部年份'),
            selected: value == null,
            onSelected: (_) => onChanged(null),
          ),
          for (final year in years) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              key: Key('examYearFilter-$year'),
              label: Text('$year'),
              selected: value == year,
              onSelected: (_) => onChanged(year),
            ),
          ],
        ],
      ),
    );
  }
}

class _SubjectFilter extends StatelessWidget {
  const _SubjectFilter({required this.value, required this.onChanged});

  final ExamSubject? value;
  final ValueChanged<ExamSubject?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('examSubjectFilter-all'),
            label: const Text('全部科目'),
            selected: value == null,
            onSelected: (_) => onChanged(null),
          ),
          for (final subject in ExamSubject.values) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              key: Key('examSubjectFilter-${subject.name}'),
              label: Text(subject.label),
              selected: value == subject,
              onSelected: (_) => onChanged(subject),
            ),
          ],
        ],
      ),
    );
  }
}

class _TypeFilter extends StatelessWidget {
  const _TypeFilter({required this.value, required this.onChanged});

  final ExamType? value;
  final ValueChanged<ExamType?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('examTypeFilter-all'),
            label: const Text('全部题型'),
            selected: value == null,
            onSelected: (_) => onChanged(null),
          ),
          for (final type in ExamType.values) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              key: Key('examTypeFilter-${type.name}'),
              label: Text(type.label),
              selected: value == type,
              onSelected: (_) => onChanged(type),
            ),
          ],
        ],
      ),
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        children: [
          for (final filter in ExamStatusFilter.values) ...[
            if (filter.index > 0) const SizedBox(width: 8),
            ChoiceChip(
              key: Key('examStatusFilter-${filter.name}'),
              label: Text('${filter.label} ${counts[filter]}'),
              selected: value == filter,
              onSelected: (_) => onChanged(filter),
            ),
          ],
        ],
      ),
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
    final mapped = provider.questions
        .where((question) => question.kpIds.isNotEmpty)
        .length;
    final counts = {
      ExamMappingFilter.all: provider.questions.length,
      ExamMappingFilter.mapped: mapped,
      ExamMappingFilter.unmapped: provider.questions.length - mapped,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        children: [
          for (final filter in ExamMappingFilter.values) ...[
            if (filter.index > 0) const SizedBox(width: 8),
            ChoiceChip(
              key: Key('examMappingFilter-${filter.name}'),
              label: Text('${filter.label} ${counts[filter]}'),
              selected: value == filter,
              onSelected: (_) => onChanged(filter),
            ),
          ],
        ],
      ),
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
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('examTagFilter-all'),
            label: const Text('全部标签'),
            selected: value == null,
            onSelected: (_) => onChanged(null),
          ),
          for (final tag in tags) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              key: Key('examTagFilter-$tag'),
              label: Text(tag),
              selected: value == tag,
              onSelected: (_) => onChanged(tag),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuestionTile extends StatelessWidget {
  const _QuestionTile({
    required this.question,
    required this.status,
    required this.starred,
  });

  final ExamQuestion question;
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
            builder: (context) => ExamQuestionPage(question: question),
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
