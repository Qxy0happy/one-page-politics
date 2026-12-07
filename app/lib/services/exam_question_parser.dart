import '../models/exam_question.dart';

/// 解析错误；[line] 从 1 开始，索引类错误用 1，跨文件错误用 0。
class ExamParseError {
  const ExamParseError({
    required this.fileName,
    required this.line,
    required this.message,
  });

  final String fileName;
  final int line;
  final String message;

  @override
  String toString() => '$fileName:$line: $message';
}

class ExamParseResult {
  const ExamParseResult({required this.questions, required this.errors});

  final List<ExamQuestion> questions;
  final List<ExamParseError> errors;

  bool get isValid => errors.isEmpty;
}

final _optionLine = RegExp(r'^- ([A-E])\.(?: (.*))?$');

/// 独立解析题库 Markdown；不依赖 Flutter 与 Provider。
class ExamQuestionParser {
  static final _fileHeading = RegExp(r'^# (\d{4}) 真题(?: · .+)?$');
  static final _questionHeading = RegExp(r'^## (\d{4})-(\d{2,})$');
  static final _kpId = RegExp(r'^\d{3}$');

  ExamParseResult parse(
    String text, {
    required String fileName,
    required int year,
  }) {
    final errors = <ExamParseError>[];
    final questions = <ExamQuestion>[];
    final seenIds = <String>{};
    final lines = text.split('\n');
    if (lines.isEmpty || lines.first.trim().isEmpty) {
      return ExamParseResult(
        questions: const [],
        errors: [
          ExamParseError(fileName: fileName, line: 1, message: '文件为空，缺少题库文件头'),
        ],
      );
    }

    final header = _fileHeading.firstMatch(lines.first.trim());
    if (header == null) {
      errors.add(
        ExamParseError(
          fileName: fileName,
          line: 1,
          message: '缺少文件头「# YYYY 真题 · 精选」',
        ),
      );
    } else if (int.parse(header.group(1)!) != year) {
      errors.add(
        ExamParseError(
          fileName: fileName,
          line: 1,
          message: '文件头年份 ${header.group(1)} 与文件名年份 $year 不一致',
        ),
      );
    }

    _QuestionDraft? draft;
    for (var i = 1; i < lines.length; i++) {
      final raw = lines[i];
      final lineNo = i + 1;
      final heading = _questionHeading.firstMatch(raw.trim());
      if (heading != null) {
        if (draft != null) {
          _finish(draft, year, fileName, questions, errors, seenIds);
        }
        final headingYear = int.parse(heading.group(1)!);
        final number = int.parse(heading.group(2)!);
        final id = '$headingYear-${number.toString().padLeft(2, '0')}';
        draft = _QuestionDraft(
          headingLine: lineNo,
          year: headingYear,
          number: number,
          id: id,
        );
        continue;
      }
      if (raw.trim().startsWith('## ')) {
        errors.add(
          ExamParseError(
            fileName: fileName,
            line: lineNo,
            message: '题目标题格式非法：${raw.trim()}',
          ),
        );
        continue;
      }
      if (draft == null) continue;
      draft.addLine(raw, lineNo);
    }
    if (draft != null) {
      _finish(draft, year, fileName, questions, errors, seenIds);
    }
    if (questions.isEmpty && errors.isEmpty) {
      errors.add(
        ExamParseError(fileName: fileName, line: 1, message: '文件没有题目'),
      );
    }
    return ExamParseResult(
      questions: List.unmodifiable(questions),
      errors: List.unmodifiable(errors),
    );
  }

  void _finish(
    _QuestionDraft draft,
    int fileYear,
    String fileName,
    List<ExamQuestion> questions,
    List<ExamParseError> errors,
    Set<String> seenIds,
  ) {
    final localErrors = <ExamParseError>[];
    void fail(int line, String message) {
      localErrors.add(
        ExamParseError(fileName: fileName, line: line, message: message),
      );
    }

    if (draft.year != fileYear) {
      fail(draft.headingLine, '题目年份 ${draft.year} 与文件名年份 $fileYear 不一致');
    }
    if (!seenIds.add(draft.id)) {
      fail(draft.headingLine, '重复题目 ID：${draft.id}');
    }

    var type = ExamType.single;
    var subject = ExamSubject.mayuan;
    var kpIds = <String>[];
    var tags = <String>[];
    final metadata = draft.metadataRaw;
    final metadataLine = draft.metadataLine ?? draft.headingLine;
    if (metadata == null) {
      fail(metadataLine, '缺少元数据行');
    } else {
      final fields = metadata
          .split(' · ')
          .map((field) => field.trim())
          .toList(growable: false);
      if (fields.length < 3 || fields.length > 4) {
        fail(metadataLine, '元数据需要 3–4 个字段，实际 ${fields.length} 个');
      } else {
        final values = <String>[];
        for (final field in fields) {
          if (field.length < 2 ||
              !field.startsWith('`') ||
              !field.endsWith('`')) {
            fail(metadataLine, '元数据字段需要用反引号包裹：$field');
            values.clear();
            break;
          }
          values.add(field.substring(1, field.length - 1).trim());
        }
        if (values.length == fields.length) {
          final parsedType = examTypeForLabel(values[0]);
          if (parsedType == null) {
            fail(metadataLine, '未知题型：${values[0]}');
          } else {
            type = parsedType;
          }
          final parsedSubject = examSubjectForLabel(values[1]);
          if (parsedSubject == null) {
            fail(metadataLine, '未知科目：${values[1]}');
          } else {
            subject = parsedSubject;
          }

          final kpField = values[2];
          if (kpField == '未归类') {
            kpIds = const [];
          } else if (kpField.startsWith('知识点 ')) {
            final rawIds = kpField
                .substring(3)
                .split(RegExp('[,，]'))
                .map((id) => id.trim())
                .where((id) => id.isNotEmpty);
            final seenKpIds = <String>{};
            for (final id in rawIds) {
              if (!_kpId.hasMatch(id)) {
                fail(metadataLine, '知识点编号非法：$id');
                continue;
              }
              if (!seenKpIds.add(id)) {
                fail(metadataLine, '知识点编号重复：$id');
                continue;
              }
              kpIds.add(id);
            }
            if (kpIds.isEmpty) {
              fail(metadataLine, '知识点字段为空');
            }
          } else {
            fail(metadataLine, '知识点字段需要「知识点 001, 002」或「未归类」');
          }

          if (fields.length == 4) {
            final tagsField = values[3];
            if (!tagsField.startsWith('标签：')) {
              fail(metadataLine, '标签字段需要「标签：...」');
            } else {
              tags = tagsField
                  .substring(3)
                  .split(RegExp('[,，]'))
                  .map((tag) => tag.trim())
                  .where((tag) => tag.isNotEmpty)
                  .toList(growable: false);
              if (tags.isEmpty) fail(metadataLine, '标签字段为空');
            }
          }
        }
      }
    }

    final stem = draft.stemLines.join('\n').trim();
    if (stem.isEmpty) {
      fail(metadataLine, '题干为空');
    }

    if (draft.options.length < 4 || draft.options.length > 5) {
      fail(draft.headingLine, '选项数量必须为 4 或 5，实际 ${draft.options.length}');
    }
    for (var i = 0; i < draft.options.length; i++) {
      final option = draft.options[i];
      final expected = String.fromCharCode(65 + i);
      if (option.label != expected) {
        fail(draft.headingLine, '选项字母必须连续：期望 $expected，实际 ${option.label}');
        break;
      }
      if (option.text.trim().isEmpty) {
        fail(draft.headingLine, '选项 ${option.label} 内容为空');
      }
    }

    final answerField = draft.answer;
    final answerLine = draft.answerLine ?? draft.headingLine;
    var answer = <String>[];
    if (answerField == null) {
      fail(answerLine, '缺少答案');
    } else {
      final letters = answerField
          .replaceAll(RegExp(r'[\s,，、]'), '')
          .toUpperCase()
          .split('');
      final seenLetters = <String>{};
      for (final letter in letters) {
        if (!draft.options.any((option) => option.label == letter)) {
          fail(answerLine, '答案字母 $letter 不在选项中');
          continue;
        }
        if (!seenLetters.add(letter)) {
          fail(answerLine, '答案字母重复：$letter');
          continue;
        }
        answer.add(letter);
      }
      answer.sort();
      if (answer.isEmpty) {
        fail(answerLine, '答案不能为空');
      } else if (type == ExamType.single && answer.length != 1) {
        fail(answerLine, '单选题必须有 1 个答案');
      } else if (type == ExamType.multiple && answer.length < 2) {
        fail(answerLine, '多选题至少要有 2 个答案');
      }
    }

    final summary = draft.summary?.trim() ?? '';
    if (summary.isEmpty) {
      fail(draft.summaryLine ?? draft.headingLine, '解析摘要为空');
    }
    final source = draft.source?.trim() ?? '';
    if (source.isEmpty) {
      fail(draft.sourceLine ?? draft.headingLine, '来源为空');
    }
    if (draft.unknownLines.isNotEmpty) {
      fail(draft.unknownLines.first, '选项后无法识别的内容');
    }

    if (localErrors.isEmpty) {
      questions.add(
        ExamQuestion(
          id: draft.id,
          year: draft.year,
          number: draft.number,
          type: type,
          subject: subject,
          stem: stem,
          options: List.unmodifiable(draft.options),
          answer: List.unmodifiable(answer),
          summary: summary,
          analysis: draft.analysisLines.join('\n').trim(),
          kpIds: List.unmodifiable(kpIds),
          tags: List.unmodifiable(tags),
          source: source,
        ),
      );
    } else {
      errors.addAll(localErrors);
    }
  }
}

class _QuestionDraft {
  _QuestionDraft({
    required this.headingLine,
    required this.year,
    required this.number,
    required this.id,
  });

  final int headingLine;
  final int year;
  final int number;
  final String id;

  String? metadataRaw;
  int? metadataLine;
  final List<String> stemLines = [];
  final List<ExamOption> options = [];
  String? answer;
  int? answerLine;
  String? summary;
  int? summaryLine;
  final List<String> analysisLines = [];
  String? source;
  int? sourceLine;
  final List<int> unknownLines = [];
  var _metadataSeen = false;
  var _optionsStarted = false;
  var _inAnalysis = false;

  void addLine(String raw, int lineNo) {
    final line = raw.trim();
    if (!_metadataSeen) {
      if (line.isEmpty) return;
      _metadataSeen = true;
      metadataLine = lineNo;
      metadataRaw = line;
      return;
    }

    final option = _optionLine.firstMatch(line);
    if (!_optionsStarted) {
      if (option != null) {
        _optionsStarted = true;
        options.add(
          ExamOption(
            label: option.group(1)!,
            text: option.group(2)?.trim() ?? '',
          ),
        );
        return;
      }
      if (line.isEmpty) return;
      stemLines.add(line);
      return;
    }

    if (option != null) {
      options.add(
        ExamOption(
          label: option.group(1)!,
          text: (option.group(2) ?? '').trim(),
        ),
      );
      return;
    }
    if (line.isEmpty) return;
    if (line.startsWith('> 答案：')) {
      answer = line.substring('> 答案：'.length).trim();
      answerLine = lineNo;
      _inAnalysis = false;
      return;
    }
    if (line.startsWith('> 解析摘要：')) {
      summary = line.substring('> 解析摘要：'.length).trim();
      summaryLine = lineNo;
      _inAnalysis = false;
      return;
    }
    if (line.startsWith('> 解析原文：')) {
      analysisLines.add(line.substring('> 解析原文：'.length).trim());
      _inAnalysis = true;
      return;
    }
    if (line.startsWith('> 来源：')) {
      source = line.substring('> 来源：'.length).trim();
      sourceLine = lineNo;
      _inAnalysis = false;
      return;
    }
    if (_inAnalysis && line.startsWith('> ')) {
      analysisLines.add(line.substring(2).trim());
      return;
    }
    unknownLines.add(lineNo);
  }
}
