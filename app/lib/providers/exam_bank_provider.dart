import 'package:flutter/foundation.dart';

import '../models/exam_progress.dart';
import '../models/exam_question.dart';
import '../services/exam_bank_seed_service.dart';
import '../services/exam_progress_storage.dart';
import '../services/exam_question_parser.dart';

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
  ExamBankProvider({required this.seedService, required this.progressStorage});

  final ExamBankSeedService seedService;
  final ExamProgressStorage progressStorage;

  List<ExamQuestion> _questions = const [];
  List<ExamParseError> _errors = const [];
  Map<String, ExamProgress> _progress = const {};
  Future<void>? _progressWrite;
  bool _loading = true;
  String? _error;
  String? _progressError;

  List<ExamQuestion> get questions => _questions;
  List<ExamParseError> get errors => _errors;
  bool get loading => _loading;
  String? get error => _error;
  String? get progressError => _progressError;

  ExamProgress progressFor(String id) => _progress[id] ?? ExamProgress(id: id);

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
    try {
      _progress = await progressStorage.load();
      _progressError = null;
    } catch (error) {
      _progress = const {};
      _progressError = '题目进度读取失败：$error';
    }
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
    _progress = {
      ..._progress,
      id: current.copyWith(
        selected: normalized,
        correct: correct,
        wrongCount: correct ? current.wrongCount : current.wrongCount + 1,
        answeredAt: DateTime.now(),
      ),
    };
    notifyListeners();
    await _persistProgress();
  }

  Future<void> toggleStar(String id) async {
    final current = progressFor(id);
    _progress = {..._progress, id: current.copyWith(starred: !current.starred)};
    notifyListeners();
    await _persistProgress();
  }

  Future<void> clearProgress() {
    _progress = const {};
    notifyListeners();
    final previous = _progressWrite;
    final write =
        (previous == null
                ? Future<void>.value()
                : previous.catchError((Object _) {}))
            .then((_) => progressStorage.clear())
            .then<void>(
              (_) {
                if (_progressError == null) return;
                _progressError = null;
                notifyListeners();
              },
              onError: (Object error) {
                _progressError = '题目进度清空失败：$error';
                notifyListeners();
              },
            );
    _progressWrite = write;
    return write;
  }

  /// 串行写入完整进度快照，避免快速连续操作互相覆盖；失败只暴露错误，不抛出。
  Future<void> _persistProgress() {
    final snapshot = Map<String, ExamProgress>.unmodifiable(_progress);
    final previous = _progressWrite;
    final write =
        (previous == null
                ? Future<void>.value()
                : previous.catchError((Object _) {}))
            .then((_) => progressStorage.save(snapshot))
            .then<void>(
              (_) {
                if (_progressError == null) return;
                _progressError = null;
                notifyListeners();
              },
              onError: (Object error) {
                _progressError = '题目进度保存失败：$error';
                notifyListeners();
              },
            );
    _progressWrite = write;
    return write;
  }
}
