import 'package:flutter/foundation.dart';

import '../models/exam_progress.dart';
import '../models/exam_question.dart';
import '../services/exam_bank_seed_service.dart';
import '../services/exam_question_parser.dart';
import '../services/progress_persistence.dart';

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

/// 题库与单题进度；解析失败时不暴露半套真题。
class ExamBankProvider extends ChangeNotifier {
  ExamBankProvider({
    required this.seedService,
    required ProgressStorage<ExamProgress> progressStorage,
  }) : _progress = ProgressPersistence<ExamProgress>(
         storage: progressStorage,
         empty: (id) => ExamProgress(id: id),
         label: '题目进度',
       ) {
    _progress.addListener(_onProgressChanged);
  }

  final ExamBankSeedService seedService;
  final ProgressPersistence<ExamProgress> _progress;

  List<ExamQuestion> _questions = const [];
  List<ExamParseError> _errors = const [];
  bool _loading = true;
  String? _error;

  List<ExamQuestion> get questions => _questions;
  List<ExamParseError> get errors => _errors;
  bool get loading => _loading;
  String? get error => _error;
  String? get progressError => _progress.error;

  ExamProgress progressFor(String id) => _progress.valueFor(id);

  ExamAnswerStatus statusFor(String id) => progressFor(id).status;

  bool isStarred(String id) => progressFor(id).starred;

  List<ExamQuestion> questionsForPoint(String pointId) => _questions
      .where((question) => question.kpIds.contains(pointId))
      .toList(growable: false);

  /// 按年份、科目、题型、状态、映射与标签组合筛选；默认返回全部。
  List<ExamQuestion> filtered({
    int? year,
    ExamSubject? subject,
    ExamType? type,
    ExamStatusFilter status = ExamStatusFilter.all,
    ExamMappingFilter mapping = ExamMappingFilter.all,
    String? tag,
  }) {
    return _questions
        .where((question) {
          if (year != null && question.year != year) return false;
          if (subject != null && question.subject != subject) return false;
          if (type != null && question.type != type) return false;
          if (mapping == ExamMappingFilter.mapped && question.kpIds.isEmpty) {
            return false;
          }
          if (mapping == ExamMappingFilter.unmapped &&
              question.kpIds.isNotEmpty) {
            return false;
          }
          if (tag != null && !question.tags.contains(tag)) return false;
          final progress = progressFor(question.id);
          return switch (status) {
            ExamStatusFilter.all => true,
            ExamStatusFilter.unseen => !progress.isAnswered,
            ExamStatusFilter.correct =>
              progress.status == ExamAnswerStatus.correct,
            ExamStatusFilter.wrong => progress.status == ExamAnswerStatus.wrong,
            ExamStatusFilter.starred => progress.starred,
          };
        })
        .toList(growable: false);
  }

  Set<String> get mappedKpIds {
    final ids = <String>{};
    for (final question in _questions) {
      ids.addAll(question.kpIds);
    }
    return ids;
  }

  int get doneCount => _questions
      .where((question) => progressFor(question.id).isAnswered)
      .length;

  int get correctCount => _questions
      .where((question) => statusFor(question.id) == ExamAnswerStatus.correct)
      .length;

  int get wrongCount => _questions
      .where((question) => statusFor(question.id) == ExamAnswerStatus.wrong)
      .length;

  int get starredCount =>
      _questions.where((question) => isStarred(question.id)).length;

  int get mappedQuestionCount =>
      _questions.where((question) => question.kpIds.isNotEmpty).length;

  int get unmappedQuestionCount => _questions.length - mappedQuestionCount;

  double get accuracy => doneCount == 0 ? 0 : correctCount / doneCount;

  Future<void> load() async {
    _loading = true;
    notifyListeners();
    await _progress.load();
    try {
      final result = await seedService.load();
      if (result.isValid) {
        _questions = List.unmodifiable(result.questions);
        _errors = const [];
        _error = null;
      } else {
        _questions = const [];
        _errors = List.unmodifiable(result.errors);
        _error = result.errors.map((error) => error.toString()).join('\n');
      }
    } catch (error) {
      _questions = const [];
      _errors = const [];
      _error = '题库加载失败：$error';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> answer(String id, List<String> selected) async {
    ExamQuestion? question;
    for (final item in _questions) {
      if (item.id == id) {
        question = item;
        break;
      }
    }
    if (question == null) return;

    final normalized = [...selected]..sort();
    final correct = listEquals(normalized, question.answer);
    final current = progressFor(id);
    await _progress.put(
      id,
      current.copyWith(
        selected: normalized,
        correct: correct,
        wrongCount: correct ? current.wrongCount : current.wrongCount + 1,
        answeredAt: DateTime.now(),
      ),
    );
  }

  Future<void> toggleStar(String id) {
    final current = progressFor(id);
    return _progress.put(id, current.copyWith(starred: !current.starred));
  }

  Future<void> clearProgress() => _progress.clear();

  void _onProgressChanged() => notifyListeners();

  @override
  void dispose() {
    _progress.removeListener(_onProgressChanged);
    _progress.dispose();
    super.dispose();
  }
}
