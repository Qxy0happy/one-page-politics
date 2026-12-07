import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/exam_question.dart';

void main() {
  test('ExamType / ExamSubject 中文标签与反查', () {
    expect(ExamType.single.label, '单选');
    expect(ExamType.multiple.label, '多选');
    expect(examTypeForLabel('多选'), ExamType.multiple);
    expect(examTypeForLabel('判断'), isNull);

    expect(ExamSubject.mayuan.label, '马原');
    expect(ExamSubject.shigang.label, '史纲');
    expect(ExamSubject.sixiu.label, '思修');
    expect(ExamSubject.shizheng.label, '时政');
    expect(ExamSubject.dangdai.label, '当代');
    expect(examSubjectForLabel('史纲'), ExamSubject.shigang);
    expect(examSubjectForLabel('其他'), isNull);
  });

  test('ExamQuestion JSON 往返', () {
    const question = ExamQuestion(
      id: '2025-07',
      year: 2025,
      number: 7,
      type: ExamType.single,
      subject: ExamSubject.mayuan,
      stem: '题干',
      options: [
        ExamOption(label: 'A', text: '甲'),
        ExamOption(label: 'B', text: '乙'),
        ExamOption(label: 'C', text: '丙'),
        ExamOption(label: 'D', text: '丁'),
      ],
      answer: ['C'],
      summary: '摘要',
      analysis: '原文',
      kpIds: ['003', '012'],
      tags: ['墓碑词'],
      source: '2025 真题第 7 题',
    );

    final restored = ExamQuestion.fromJson(question.toJson());

    expect(restored.id, question.id);
    expect(restored.year, question.year);
    expect(restored.number, question.number);
    expect(restored.type, question.type);
    expect(restored.subject, question.subject);
    expect(restored.stem, question.stem);
    expect(restored.options.map((option) => option.text), ['甲', '乙', '丙', '丁']);
    expect(restored.answer, ['C']);
    expect(restored.summary, '摘要');
    expect(restored.analysis, '原文');
    expect(restored.kpIds, ['003', '012']);
    expect(restored.tags, ['墓碑词']);
    expect(restored.source, '2025 真题第 7 题');
  });

  test('ExamQuestion.fromJson 对缺失字段使用安全默认', () {
    final question = ExamQuestion.fromJson(const {});

    expect(question.id, '');
    expect(question.year, 0);
    expect(question.number, 0);
    expect(question.type, ExamType.single);
    expect(question.subject, ExamSubject.mayuan);
    expect(question.stem, '');
    expect(question.options, isEmpty);
    expect(question.answer, isEmpty);
    expect(question.summary, '');
    expect(question.analysis, '');
    expect(question.kpIds, isEmpty);
    expect(question.tags, isEmpty);
    expect(question.source, '');
  });

  test('copyWith 只改指定字段', () {
    const question = ExamQuestion(
      id: '2025-07',
      year: 2025,
      number: 7,
      type: ExamType.single,
      subject: ExamSubject.mayuan,
      stem: '题干',
      options: [],
      answer: ['C'],
      summary: '摘要',
      source: '来源',
    );

    final copy = question.copyWith(type: ExamType.multiple, analysis: '原文');

    expect(copy.type, ExamType.multiple);
    expect(copy.analysis, '原文');
    expect(copy.id, '2025-07');
    expect(copy.summary, '摘要');
  });
}
