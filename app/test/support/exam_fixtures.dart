import 'dart:io';

import 'package:one_page_politics/models/exam_progress.dart';
import 'package:one_page_politics/services/exam_progress_storage.dart';

String examBlock({
  String id = '2025-07',
  String metadata = '`单选` · `马原` · `知识点 003, 012` · `标签：墓碑词, 绝对化`',
  String stem = '题干第一段。',
  String options = '- A. 选项 A\n- B. 选项 B\n- C. 选项 C\n- D. 选项 D',
  String? answer = '> 答案：C',
  String? summary = '> 解析摘要：这是摘要。',
  String? analysis = '> 解析原文：这是原文第一段。\n> 这是原文第二段。',
  String source = '> 来源：2025 真题第 7 题',
}) {
  return [
    '## $id',
    '',
    metadata,
    '',
    stem,
    '',
    options,
    '',
    if (answer != null) ...[answer, ''],
    if (summary != null) ...[summary, ''],
    if (analysis != null) ...[analysis, ''],
    source,
    '',
  ].join('\n');
}

String examFile({
  String header = '# 2025 真题 · 精选',
  List<String> blocks = const [],
}) {
  return [header, '', '> 来源：合成测试', '', ...blocks].join('\n');
}

class MemoryExamProgressStorage extends ExamProgressStorage {
  MemoryExamProgressStorage()
    : super(directory: () async => Directory.systemTemp);

  Map<String, ExamProgress>? saved;

  @override
  Future<Map<String, ExamProgress>> load() async => saved ?? const {};

  @override
  Future<void> save(Map<String, ExamProgress> progress) async {
    saved = Map.unmodifiable(progress);
  }

  @override
  Future<void> clear() async {
    saved = null;
  }
}
