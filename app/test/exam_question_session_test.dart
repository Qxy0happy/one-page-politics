import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/exam_progress.dart';
import 'package:one_page_politics/models/exam_question.dart';
import 'package:one_page_politics/services/exam_question_session.dart';

ExamQuestion _question(String id, {ExamType type = ExamType.single}) {
  return ExamQuestion(
    id: id,
    year: 2025,
    number: int.parse(id.split('-').last),
    type: type,
    subject: ExamSubject.mayuan,
    stem: '题干 $id',
    options: const [
      ExamOption(label: 'A', text: '选项 A'),
      ExamOption(label: 'B', text: '选项 B'),
      ExamOption(label: 'C', text: '选项 C'),
    ],
    answer: const ['A'],
    summary: '摘要',
    source: '2025 真题',
  );
}

List<ExamQuestion> _threeQuestions() => [
  _question('2025-01'),
  _question('2025-02'),
  _question('2025-03'),
];

ExamQuestionSession _session({
  List<ExamQuestion>? questions,
  Map<String, ExamProgress> progress = const {},
  Future<void> Function(String id, List<String> selected)? answer,
  int initialIndex = 0,
}) {
  return ExamQuestionSession(
    questions: questions ?? _threeQuestions(),
    initialIndex: initialIndex,
    progressFor: (id) => progress[id] ?? ExamProgress(id: id),
    answer:
        answer ??
        (id, selected) async {
          // 默认回调不写入外部状态。
        },
  );
}

void main() {
  test('初始状态来自题目进度，未作答时锁定当前页', () {
    final session = _session(
      progress: {
        '2025-01': ExamProgress(
          id: '2025-01',
          selected: const ['B'],
          correct: false,
          answeredAt: DateTime.utc(2025, 1, 1),
        ),
      },
    );

    final answered = session.itemFor('2025-01');
    expect(answered.submitted, isTrue);
    expect(answered.selected, {'B'});
    expect(answered.canSubmit, isFalse);
    expect(session.maxAllowedPage, 2);

    final fresh = _session();
    final unseen = fresh.itemFor('2025-01');
    expect(unseen.submitted, isFalse);
    expect(unseen.selected, isEmpty);
    expect(unseen.canSubmit, isFalse);
    expect(fresh.maxAllowedPage, 0);
  });

  test('单选替换选择，多选切换选择，提交后忽略操作', () async {
    final calls = <List<String>>[];
    final single = _session(
      answer: (id, selected) async {
        calls.add(List.of(selected));
      },
    );

    single.toggleOption('2025-01', 'A');
    expect(single.itemFor('2025-01').selected, {'A'});
    expect(single.itemFor('2025-01').canSubmit, isTrue);
    single.toggleOption('2025-01', 'B');
    expect(single.itemFor('2025-01').selected, {'B'});
    single.toggleOption('2025-01', 'B');
    expect(single.itemFor('2025-01').selected, {'B'}, reason: '单选重复点击仍保留该项');

    await single.submit('2025-01');
    expect(calls, [
      ['B'],
    ]);
    final submitted = single.itemFor('2025-01');
    expect(submitted.submitted, isTrue);
    expect(submitted.canSubmit, isFalse);
    expect(single.maxAllowedPage, 2);

    single.toggleOption('2025-01', 'A');
    expect(single.itemFor('2025-01').selected, {'B'});

    final multiple = _session(
      questions: [_question('2025-01', type: ExamType.multiple)],
    );
    multiple.toggleOption('2025-01', 'A');
    multiple.toggleOption('2025-01', 'B');
    expect(multiple.itemFor('2025-01').selected, {'A', 'B'});
    multiple.toggleOption('2025-01', 'A');
    expect(multiple.itemFor('2025-01').selected, {'B'});
  });

  test('空选择提交不调用回调也不改变状态', () async {
    var calls = 0;
    final session = _session(
      answer: (id, selected) async {
        calls++;
      },
    );

    await session.submit('2025-01');

    expect(calls, 0);
    expect(session.itemFor('2025-01').submitted, isFalse);
  });

  test('首次提交显示一次滑动提示，换页或重做清除且不再重复', () async {
    final session = _session();
    session.toggleOption('2025-01', 'A');
    await session.submit('2025-01');
    expect(session.swipeHintQuestionId, '2025-01');

    session.onPageChanged(1);
    expect(session.swipeHintQuestionId, isNull);

    session.toggleOption('2025-02', 'A');
    await session.submit('2025-02');
    expect(session.swipeHintQuestionId, isNull);

    final redoSession = _session();
    redoSession.toggleOption('2025-01', 'A');
    await redoSession.submit('2025-01');
    expect(redoSession.swipeHintQuestionId, '2025-01');

    redoSession.redo('2025-01');
    expect(redoSession.swipeHintQuestionId, isNull);
    expect(redoSession.itemFor('2025-01').submitted, isFalse);
    expect(redoSession.itemFor('2025-01').selected, isEmpty);

    redoSession.toggleOption('2025-01', 'B');
    await redoSession.submit('2025-01');
    expect(redoSession.swipeHintQuestionId, isNull);
  });

  test('只有一道真题时不显示滑动提示', () async {
    final session = _session(questions: [_question('2025-01')]);
    session.toggleOption('2025-01', 'A');
    await session.submit('2025-01');

    expect(session.swipeHintQuestionId, isNull);
  });

  test('未提交锁定前进，提交解锁，重做重新锁定', () async {
    final session = _session();
    expect(session.maxAllowedPage, 0);

    session.toggleOption('2025-01', 'A');
    await session.submit('2025-01');
    expect(session.maxAllowedPage, 2);

    session.onPageChanged(1);
    expect(session.maxAllowedPage, 1);

    session.toggleOption('2025-02', 'B');
    await session.submit('2025-02');
    expect(session.maxAllowedPage, 2);

    session.redo('2025-02');
    expect(session.maxAllowedPage, 1);

    session.onPageChanged(0);
    expect(session.maxAllowedPage, 2, reason: '回到已提交的上一题可继续向后滑');
  });

  test('选择题技巧高亮与解析展开按题保存且隔离', () {
    final session = _session();

    expect(session.itemFor('2025-01').highlightTechniques, isFalse);
    expect(session.itemFor('2025-01').analysisExpanded, isFalse);

    session.setTechniqueHighlight('2025-01', true);
    session.setAnalysisExpanded('2025-01', true);
    session.onPageChanged(1);
    session.onPageChanged(0);

    expect(session.itemFor('2025-01').highlightTechniques, isTrue);
    expect(session.itemFor('2025-01').analysisExpanded, isTrue);
    expect(session.itemFor('2025-02').highlightTechniques, isFalse);
    expect(session.itemFor('2025-02').analysisExpanded, isFalse);
  });

  test('未知真题 ID 抛出 ArgumentError', () {
    final session = _session();

    expect(() => session.itemFor('2099-01'), throwsArgumentError);
  });
}
