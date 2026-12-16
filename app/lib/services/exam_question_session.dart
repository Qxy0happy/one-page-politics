import '../models/exam_progress.dart';
import '../models/exam_question.dart';

/// 单道**真题**在当前**答题会话**中的只读快照。
class ExamQuestionSessionItem {
  ExamQuestionSessionItem({
    required Set<String> selected,
    required this.submitted,
    this.highlightTechniques = false,
    this.analysisExpanded = false,
  }) : selected = Set.unmodifiable(selected);

  final Set<String> selected;
  final bool submitted;
  final bool highlightTechniques;
  final bool analysisExpanded;

  bool get canSubmit => !submitted && selected.isNotEmpty;
}

/// 真题答题页的逐题会话状态与规则。
///
/// 拥有每道真题的选择、提交/重做、选择题技巧高亮、解析展开，以及本次打开
/// 期间的滑动锁和一次性滑动提示；未提交选择只在会话内保留，不写入题目进度。
/// 进度读取与答题写入通过回调注入，不依赖 Provider 或 widget。
class ExamQuestionSession {
  ExamQuestionSession({
    required List<ExamQuestion> questions,
    required ExamProgress Function(String id) progressFor,
    required Future<void> Function(String id, List<String> selected) answer,
    int initialIndex = 0,
  }) : assert(questions.isNotEmpty),
       assert(initialIndex >= 0 && initialIndex < questions.length),
       _questions = List.unmodifiable(questions),
       _questionsById = {
         for (final question in questions) question.id: question,
       },
       // ignore: prefer_initializing_formals
       _progressFor = progressFor,
       // ignore: prefer_initializing_formals
       _answer = answer,
       _currentIndex = initialIndex;

  final List<ExamQuestion> _questions;
  final Map<String, ExamQuestion> _questionsById;
  final ExamProgress Function(String id) _progressFor;
  final Future<void> Function(String id, List<String> selected) _answer;
  final Map<String, _ExamQuestionSessionState> _states = {};

  int _currentIndex;
  var _swipeHintShown = false;
  String? _swipeHintQuestionId;

  int get length => _questions.length;
  int get currentIndex => _currentIndex;
  ExamQuestion get currentQuestion => _questions[_currentIndex];
  String? get swipeHintQuestionId => _swipeHintQuestionId;

  /// 当前允许滑到的最远页码：当前题未提交时锁在当前页。
  int get maxAllowedPage {
    final state = _stateFor(currentQuestion.id);
    return state.submitted ? _questions.length - 1 : _currentIndex;
  }

  ExamQuestionSessionItem itemFor(String questionId) {
    final state = _stateFor(questionId);
    return ExamQuestionSessionItem(
      selected: state.selected,
      submitted: state.submitted,
      highlightTechniques: state.highlightTechniques,
      analysisExpanded: state.analysisExpanded,
    );
  }

  void toggleOption(String questionId, String label) {
    final state = _stateFor(questionId);
    if (state.submitted) return;
    final question = _questionFor(questionId);
    if (question.type == ExamType.single) {
      state.selected = {label};
    } else if (!state.selected.remove(label)) {
      state.selected.add(label);
    }
  }

  Future<void> submit(String questionId) async {
    final state = _stateFor(questionId);
    if (state.submitted || state.selected.isEmpty) return;
    _questionFor(questionId);
    await _answer(questionId, state.selected.toList(growable: false));
    state.submitted = true;
    if (!_swipeHintShown && _questions.length > 1) {
      _swipeHintShown = true;
      _swipeHintQuestionId = questionId;
    }
  }

  void redo(String questionId) {
    final state = _stateFor(questionId);
    state.submitted = false;
    state.selected = <String>{};
    if (_swipeHintQuestionId == questionId) {
      _swipeHintQuestionId = null;
    }
  }

  void setTechniqueHighlight(String questionId, bool value) {
    _stateFor(questionId).highlightTechniques = value;
  }

  void setAnalysisExpanded(String questionId, bool value) {
    _stateFor(questionId).analysisExpanded = value;
  }

  void onPageChanged(int index) {
    if (index < 0 || index >= _questions.length) {
      throw RangeError.index(index, _questions, 'index');
    }
    if (index == _currentIndex) return;
    _currentIndex = index;
    _swipeHintQuestionId = null;
  }

  _ExamQuestionSessionState _stateFor(String questionId) {
    final existing = _states[questionId];
    if (existing != null) return existing;
    _questionFor(questionId);
    final progress = _progressFor(questionId);
    final state = _ExamQuestionSessionState(
      selected: progress.selected.toSet(),
      submitted: progress.isAnswered,
    );
    _states[questionId] = state;
    return state;
  }

  ExamQuestion _questionFor(String questionId) {
    final question = _questionsById[questionId];
    if (question == null) {
      throw ArgumentError.value(questionId, 'questionId', '未知真题');
    }
    return question;
  }
}

class _ExamQuestionSessionState {
  _ExamQuestionSessionState({required this.selected, required this.submitted});

  Set<String> selected;
  bool submitted;
  bool highlightTechniques = false;
  bool analysisExpanded = false;
}
