import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/exam_question.dart';
import 'package:one_page_politics/services/exam_question_parser.dart';

import 'support/exam_fixtures.dart';

ExamParseResult _parse(String text, {int year = 2025}) {
  return ExamQuestionParser().parse(text, fileName: '$year.md', year: year);
}

void main() {
  test('解析单选、知识点映射、标签与多行原文', () {
    final result = _parse(examFile(blocks: [examBlock()]));

    expect(result.isValid, isTrue);
    final question = result.questions.single;
    expect(question.id, '2025-07');
    expect(question.year, 2025);
    expect(question.number, 7);
    expect(question.type, ExamType.single);
    expect(question.subject, ExamSubject.mayuan);
    expect(question.stem, '题干第一段。');
    expect(question.options.map((option) => option.label), [
      'A',
      'B',
      'C',
      'D',
    ]);
    expect(question.options.first.text, '选项 A');
    expect(question.answer, ['C']);
    expect(question.summary, '这是摘要。');
    expect(question.analysis, '这是原文第一段。\n这是原文第二段。');
    expect(question.kpIds, ['003', '012']);
    expect(question.tags, ['墓碑词', '绝对化']);
    expect(question.source, '2025 真题第 7 题');
  });

  test('解析 5 选项多选、未归类与缺失原文', () {
    final result = _parse(
      examFile(
        header: '# 2003 真题 · 精选',
        blocks: [
          examBlock(
            id: '2003-16',
            metadata: '`多选` · `马原` · `未归类`',
            options: '- A. 甲\n- B. 乙\n- C. 丙\n- D. 丁\n- E. 戊',
            answer: '> 答案：ABCE',
            analysis: null,
          ),
        ],
      ),
      year: 2003,
    );

    expect(result.isValid, isTrue);
    final question = result.questions.single;
    expect(question.options, hasLength(5));
    expect(question.answer, ['A', 'B', 'C', 'E']);
    expect(question.kpIds, isEmpty);
    expect(question.analysis, '');
  });

  test('重复真题 ID 报错并保留第一条', () {
    final result = _parse(examFile(blocks: [examBlock(), examBlock()]));

    expect(result.questions, hasLength(1));
    expect(
      result.errors.map((error) => error.message).join(),
      contains('重复真题 ID'),
    );
  });

  test('缺答案、非法答案、空题干、空摘要、缺来源分别报错', () {
    final cases = <String, String>{
      '缺少答案': examBlock(answer: null),
      '答案字母 E': examBlock(answer: '> 答案：E'),
      '题干为空': examBlock(stem: ''),
      '解析摘要为空': examBlock(summary: '> 解析摘要：'),
      '来源为空': examBlock(source: ''),
    };

    for (final entry in cases.entries) {
      final result = _parse(examFile(blocks: [entry.value]));
      expect(
        result.errors.map((error) => error.message).join(),
        contains(entry.key),
        reason: entry.key,
      );
    }
  });

  test('坏元数据、选项数量、选项字母与多选单答案报错', () {
    final cases = <String, String>{
      '元数据需要': examBlock(metadata: '`单选` · `马原`'),
      '选项数量': examBlock(options: '- A. 甲\n- B. 乙\n- C. 丙'),
      '选项字母': examBlock(options: '- A. 甲\n- C. 丙\n- D. 丁\n- E. 戊'),
      '多选题': examBlock(metadata: '`多选` · `马原` · `未归类`', answer: '> 答案：A'),
      '选项 A 内容为空': examBlock(options: '- A. \n- B. 乙\n- C. 丙\n- D. 丁'),
      '选项 B 内容为空': examBlock(options: '- A. 甲\n- B.\n- C. 丙\n- D. 丁'),
      '答案字母重复': examBlock(answer: '> 答案：CC'),
    };

    for (final entry in cases.entries) {
      final result = _parse(examFile(blocks: [entry.value]));
      expect(
        result.errors.map((error) => error.message).join(),
        contains(entry.key),
        reason: entry.key,
      );
    }
  });

  test('文件头年份、真题年份与无真题分别报错', () {
    final headerMismatch = _parse(
      examFile(header: '# 2024 真题 · 精选', blocks: [examBlock()]),
    );
    expect(
      headerMismatch.errors.map((error) => error.message).join(),
      contains('不一致'),
    );

    final questionMismatch = _parse(
      examFile(blocks: [examBlock(id: '2024-07')]),
    );
    expect(
      questionMismatch.errors.map((error) => error.message).join(),
      contains('真题年份'),
    );

    final empty = _parse(examFile(blocks: const []));
    expect(empty.errors.map((error) => error.message).join(), contains('没有真题'));
  });

  test('空文件与非法题目标题报错', () {
    final empty = _parse('');
    expect(empty.errors.map((error) => error.message).join(), contains('文件为空'));

    final badHeading = _parse(
      examFile(blocks: ['## 2025-7', '', '`单选` · `马原` · `未归类`']),
    );
    expect(
      badHeading.errors.map((error) => error.message).join(),
      contains('题目标题格式非法'),
    );

    final threeDigit = _parse(
      '# 2025 真题 · 精选\n\n> 来源：合成测试\n\n'
      '## 2025-001\n\n`单选` · `马原` · `未归类`\n',
    );
    expect(threeDigit.questions, isEmpty);
    final headingError = threeDigit.errors.singleWhere(
      (error) => error.message.contains('题目标题格式非法'),
    );
    expect(headingError.line, 5);
    expect(headingError.message, contains('## 2025-001'));
  });
}
