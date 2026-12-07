import 'package:flutter/foundation.dart';

import '../models/exam_progress.dart';
import '../models/exam_question.dart';
import '../services/exam_bank_seed_service.dart';
import '../services/exam_progress_storage.dart';
import '../services/exam_question_parser.dart';

/// 题库与单题进度；解析失败时不暴露半套题目。
class ExamBankProvider extends ChangeNotifier {
  ExamBankProvider({required this.seedService, required this.progressStorage});

  final ExamBankSeedService seedService;
  final ExamProgressStorage progressStorage;

  List<ExamQuestion> _questions = const [];
  List<ExamParseError> _errors = const [];
  Map<String, ExamProgress> _progress = const {};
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

  Future<void> clearProgress() async {
    _progress = const {};
    notifyListeners();
    try {
      await progressStorage.clear();
      _progressError = null;
    } catch (error) {
      _progressError = '题目进度清空失败：$error';
    }
    notifyListeners();
  }

  Future<void> _persistProgress() async {
    final snapshot = Map<String, ExamProgress>.unmodifiable(_progress);
    try {
      await progressStorage.save(snapshot);
      if (_progressError == null) return;
      _progressError = null;
      notifyListeners();
    } catch (error) {
      _progressError = '题目进度保存失败：$error';
      notifyListeners();
    }
  }
}
