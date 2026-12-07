import 'package:flutter/services.dart' show rootBundle;

import '../models/exam_question.dart';
import 'exam_question_parser.dart';

/// 读取题库 assets：`index.md` 列出年份文件，每个 `YYYY.md` 由解析器读取。
class ExamBankSeedService {
  ExamBankSeedService({Future<String> Function(String assetKey)? loadAsset})
    : _loadAsset = loadAsset ?? ((key) => rootBundle.loadString(key));

  static const indexKey = 'assets/exam_bank/index.md';
  static const assetDirectory = 'assets/exam_bank/';
  static final _indexEntry = RegExp(r'^- (\d{4})\.md$');

  final Future<String> Function(String assetKey) _loadAsset;

  Future<ExamParseResult> load() async {
    final errors = <ExamParseError>[];
    String indexText;
    try {
      indexText = await _loadAsset(indexKey);
    } catch (error) {
      return ExamParseResult(
        questions: const [],
        errors: [
          ExamParseError(
            fileName: 'index.md',
            line: 1,
            message: '无法读取题库索引：$error',
          ),
        ],
      );
    }

    final years = _parseIndex(indexText, errors);
    if (years.isEmpty) {
      if (errors.isEmpty) {
        errors.add(
          const ExamParseError(
            fileName: 'index.md',
            line: 1,
            message: '题库索引为空',
          ),
        );
      }
      return ExamParseResult(
        questions: const [],
        errors: List.unmodifiable(errors),
      );
    }

    final parser = ExamQuestionParser();
    final questions = <ExamQuestion>[];
    for (final year in years) {
      final fileName = '$year.md';
      String text;
      try {
        text = await _loadAsset('$assetDirectory$fileName');
      } catch (error) {
        errors.add(
          ExamParseError(
            fileName: fileName,
            line: 1,
            message: '无法读取题目文件：$error',
          ),
        );
        continue;
      }
      final result = parser.parse(text, fileName: fileName, year: year);
      questions.addAll(result.questions);
      errors.addAll(result.errors);
    }

    final seen = <String>{};
    final unique = <ExamQuestion>[];
    for (final question in questions) {
      if (!seen.add(question.id)) {
        errors.add(
          ExamParseError(
            fileName: 'index.md',
            line: 0,
            message: '重复题目 ID：${question.id}',
          ),
        );
      } else {
        unique.add(question);
      }
    }

    return ExamParseResult(
      questions: List.unmodifiable(unique),
      errors: List.unmodifiable(errors),
    );
  }

  List<int> _parseIndex(String text, List<ExamParseError> errors) {
    final years = <int>[];
    final seen = <int>{};
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final match = _indexEntry.firstMatch(line);
      if (match == null) {
        errors.add(
          ExamParseError(
            fileName: 'index.md',
            line: i + 1,
            message: '无法识别的索引行：$line',
          ),
        );
        continue;
      }
      final year = int.parse(match.group(1)!);
      if (!seen.add(year)) {
        errors.add(
          ExamParseError(
            fileName: 'index.md',
            line: i + 1,
            message: '重复年份：$year',
          ),
        );
        continue;
      }
      years.add(year);
    }
    return years;
  }
}
