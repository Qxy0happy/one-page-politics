import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/exam_question.dart';
import 'package:one_page_politics/services/exam_bank_seed_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('内置题库满足内容契约', () async {
    final service = ExamBankSeedService(
      loadAsset: (key) => File(key).readAsString(),
    );
    final result = await service.load();

    expect(
      result.errors,
      isEmpty,
      reason: result.errors.map((error) => error.toString()).join('\n'),
    );
    final questions = result.questions;
    expect(questions.length, inInclusiveRange(150, 250));
    expect(
      questions.where((question) => question.year >= 2010).length,
      greaterThanOrEqualTo(questions.length - 25),
      reason: '2010–2026 应为主力，2003–2009 只保留少量经典题',
    );

    final ids = <String>{};
    final years = <int>{};
    for (final question in questions) {
      final where = question.id;
      expect(ids.add(question.id), isTrue, reason: '$where 重复');
      years.add(question.year);
      expect(
        question.id,
        '${question.year}-${question.number.toString().padLeft(2, '0')}',
        reason: where,
      );
      expect(question.number, inInclusiveRange(1, 33), reason: '$where 不是选择题材');
      expect(question.stem.trim(), isNotEmpty, reason: '$where 题干为空');
      expect(question.summary.trim(), isNotEmpty, reason: '$where 摘要为空');
      expect(question.source.trim(), isNotEmpty, reason: '$where 来源为空');
      expect(question.options.length, anyOf(4, 5), reason: '$where 选项数量');
      final labels = <String>{};
      for (var index = 0; index < question.options.length; index++) {
        final option = question.options[index];
        expect(
          option.label,
          String.fromCharCode(65 + index),
          reason: '$where 选项字母必须连续',
        );
        expect(
          option.text.trim(),
          isNotEmpty,
          reason: '$where ${option.label} 为空',
        );
        labels.add(option.label);
      }
      expect(question.answer, isNotEmpty, reason: '$where 缺少答案');
      expect(
        question.answer.toSet().length,
        question.answer.length,
        reason: where,
      );
      for (final letter in question.answer) {
        expect(labels, contains(letter), reason: '$where 答案字母不在选项中');
      }
      if (question.type == ExamType.single) {
        expect(question.answer.length, 1, reason: '$where 单选答案数');
      } else {
        expect(
          question.answer.length,
          greaterThanOrEqualTo(2),
          reason: '$where 多选答案数',
        );
      }
      for (final kpId in question.kpIds) {
        expect(
          RegExp(r'^\d{3}$').hasMatch(kpId),
          isTrue,
          reason: '$where 知识点编号',
        );
      }
      for (final tag in question.tags) {
        expect(tag.trim(), isNotEmpty, reason: '$where 标签为空');
      }
    }

    final bankDirectory = Directory('assets/exam_bank');
    final bankFiles = bankDirectory
        .listSync()
        .whereType<File>()
        .map((file) => file.uri.pathSegments.last)
        .where((name) => name.endsWith('.md') && name != 'index.md')
        .toSet();
    final indexLines = File('assets/exam_bank/index.md')
        .readAsLinesSync()
        .map((line) => line.trim());
    final indexedFiles = <String>{};
    for (final line in indexLines) {
      final match = RegExp(r'^- (\d{4})\.md$').firstMatch(line);
      if (match != null) indexedFiles.add('${match.group(1)}.md');
    }
    expect(indexedFiles, bankFiles, reason: 'index.md 必须覆盖且只覆盖题库年份文件');
    for (final name in bankFiles) {
      final head = File('assets/exam_bank/$name')
          .readAsLinesSync()
          .take(8)
          .join('\n');
      expect(head, contains('> 来源：'), reason: '$name 缺少来源说明');
      expect(head, contains('> 说明：'), reason: '$name 缺少内容说明');
      expect(head, contains('> 下架：'), reason: '$name 缺少下架说明');
    }
    expect(
      years,
      indexedFiles.map((name) => int.parse(name.substring(0, 4))).toSet(),
      reason: '每个年份文件都要有真题',
    );

    final knownKpIds = <String>{};
    for (final subject in ['马原', '史纲', '其他']) {
      for (final line in File(
        'assets/knowledge_points/$subject.md',
      ).readAsLinesSync()) {
        final match = RegExp(r'^## (\d{3}) · ').firstMatch(line);
        if (match != null) knownKpIds.add(match.group(1)!);
      }
    }
    expect(knownKpIds, hasLength(100));
    for (final question in questions) {
      for (final kpId in question.kpIds) {
        expect(
          knownKpIds,
          contains(kpId),
          reason: '${question.id} 引用了不存在的知识点 $kpId',
        );
      }
    }

    expect(
      questions.any((question) => question.id == '2026-01'),
      isTrue,
      reason: '保留 ticket 02 的首道样题',
    );
    expect(
      questions.any((question) => question.id == '2026-17'),
      isTrue,
      reason: '保留 ticket 02 的多选样题',
    );
  });
}
