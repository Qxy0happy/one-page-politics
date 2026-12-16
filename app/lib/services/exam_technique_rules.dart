/// 选择题技巧与抄材料技巧的确定性规则；不依赖 Flutter，便于单元测试。
library;

import '../data/toolbox_seed_data.dart';
import '../models/toolbox_models.dart';

/// 墓碑词的一个非重叠命中，[categories] 保存该词所属的全部类别。
class TombstoneMatch {
  const TombstoneMatch({
    required this.word,
    required this.start,
    required this.end,
    required this.categories,
  });

  final String word;
  final int start;
  final int end;
  final List<TombstoneCategory> categories;
}

/// 在 [text] 中查找墓碑词。
///
/// 所有类别的词按长度从长到短扫描：每个位置优先匹配最长词，命中后跳过该
/// 词长度，因此结果互不重叠。同一个词属于多个类别时只产生一个匹配，但
/// [TombstoneMatch.categories] 会列出全部类别。
List<TombstoneMatch> findTombstoneMatches(String text) {
  if (text.isEmpty) return const [];
  final byWord = <String, List<TombstoneCategory>>{};
  for (final category in tombstoneCategories) {
    for (final word in category.words) {
      if (word.isEmpty) continue;
      byWord.putIfAbsent(word, () => <TombstoneCategory>[]).add(category);
    }
  }
  if (byWord.isEmpty) return const [];
  final words = byWord.keys.toList(growable: false)
    ..sort((left, right) => right.length.compareTo(left.length));

  final matches = <TombstoneMatch>[];
  var index = 0;
  while (index < text.length) {
    String? matched;
    for (final word in words) {
      if (text.startsWith(word, index)) {
        matched = word;
        break;
      }
    }
    if (matched == null) {
      index += 1;
      continue;
    }
    matches.add(
      TombstoneMatch(
        word: matched,
        start: index,
        end: index + matched.length,
        categories: List<TombstoneCategory>.unmodifiable(byWord[matched]!),
      ),
    );
    index += matched.length;
  }
  return matches;
}

/// 在 [text] 的字符偏移处查找墓碑词命中；偏移越界或未命中返回 null。
TombstoneMatch? tombstoneMatchAt(String text, int offset) {
  if (offset < 0 || offset >= text.length) return null;
  for (final match in findTombstoneMatches(text)) {
    if (offset >= match.start && offset < match.end) return match;
  }
  return null;
}

/// 取题干最后一个非空句并保留句末标点；没有句末标点时返回整段。
String lastQuestionSentence(String stem) {
  final sentences = splitMaterialSentences(stem);
  return sentences.isEmpty ? '' : sentences.last;
}

/// 按句末标点与换行分句，保留标点，去掉首尾空白与空句。
List<String> splitMaterialSentences(String text) {
  if (text.trim().isEmpty) return const [];
  final matches = RegExp(r'[^。！？!?\n\r]+[。！？!?]*[”’」』）)]*').allMatches(text);
  final sentences = <String>[];
  for (final match in matches) {
    final sentence = match.group(0)?.trim() ?? '';
    if (sentence.isNotEmpty) sentences.add(sentence);
  }
  return sentences;
}

/// 抄材料分析中的改写原因；顺序决定界面标签的展示顺序。
enum CopyMaterialIssue {
  number,
  citation,
  quotation,
  metaphor,
  example,
  longSentence,
}

extension CopyMaterialIssueX on CopyMaterialIssue {
  String get label => switch (this) {
    CopyMaterialIssue.number => '具体数字',
    CopyMaterialIssue.citation => '出处',
    CopyMaterialIssue.quotation => '引语/讲话',
    CopyMaterialIssue.metaphor => '比喻/文学化',
    CopyMaterialIssue.example => '具体例子',
    CopyMaterialIssue.longSentence => '句子过长',
  };

  String get hint => switch (this) {
    CopyMaterialIssue.number => '改写为比例、趋势或「一部分」',
    CopyMaterialIssue.citation => '出处不抄，抄后面的内容',
    CopyMaterialIssue.quotation => '谨慎抄；抄内容，不抄人名与套话',
    CopyMaterialIssue.metaphor => '不抄比喻，改成直陈',
    CopyMaterialIssue.example => '概括规律，省略具体例子',
    CopyMaterialIssue.longSentence => '拆句或概括，避免整句照抄',
  };
}

class CopyMaterialSentence {
  const CopyMaterialSentence({required this.text, required this.issues});

  final String text;
  final List<CopyMaterialIssue> issues;

  bool get copyable => issues.isEmpty;
}

class CopyMaterialAnalysis {
  const CopyMaterialAnalysis({
    required this.sentences,
    required this.characterCount,
  });

  final List<CopyMaterialSentence> sentences;
  final int characterCount;

  int get totalSentences => sentences.length;
  int get copyableCount => copyableSentences.length;
  int get rewriteCount => rewriteSentences.length;

  List<CopyMaterialSentence> get copyableSentences =>
      sentences.where((sentence) => sentence.copyable).toList(growable: false);

  List<CopyMaterialSentence> get rewriteSentences =>
      sentences.where((sentence) => !sentence.copyable).toList(growable: false);

  bool get isEmpty => sentences.isEmpty;
}

/// 对材料做确定性启发式分析：分句、标记四不抄候选、统计可抄句与字数。
///
/// 只识别表面特征，不判断语义；字数按 Unicode 码点统计且不计空白。
CopyMaterialAnalysis analyzeCopyMaterial(String text) {
  final sentences = splitMaterialSentences(text);
  if (sentences.isEmpty) {
    return const CopyMaterialAnalysis(sentences: [], characterCount: 0);
  }
  final analyzed = <CopyMaterialSentence>[];
  for (final sentence in sentences) {
    analyzed.add(
      CopyMaterialSentence(text: sentence, issues: _issuesFor(sentence)),
    );
  }
  final characterCount = text.runes
      .where((rune) => !RegExp(r'\s').hasMatch(String.fromCharCode(rune)))
      .length;
  return CopyMaterialAnalysis(
    sentences: List<CopyMaterialSentence>.unmodifiable(analyzed),
    characterCount: characterCount,
  );
}

List<CopyMaterialIssue> _issuesFor(String sentence) {
  final issues = <CopyMaterialIssue>[];
  if (_numberPattern.hasMatch(sentence)) {
    issues.add(CopyMaterialIssue.number);
  }
  if (_citationPattern.hasMatch(sentence)) {
    issues.add(CopyMaterialIssue.citation);
  }
  if (_quotationPattern.hasMatch(sentence)) {
    issues.add(CopyMaterialIssue.quotation);
  }
  if (_metaphorPattern.hasMatch(sentence)) {
    issues.add(CopyMaterialIssue.metaphor);
  }
  if (_examplePattern.hasMatch(sentence)) {
    issues.add(CopyMaterialIssue.example);
  }
  if (sentence.runes.length > 80) {
    issues.add(CopyMaterialIssue.longSentence);
  }
  return List<CopyMaterialIssue>.unmodifiable(issues);
}

final _numberPattern = RegExp(r'[0-9０-９]|百分之|[%％]');
final _citationPattern = RegExp(r'《[^》]+》');
final _quotationPattern = RegExp(r'[“”"「」『』]|说(?!明|服|法)|指出|强调|认为|表示|写道');
final _metaphorPattern = RegExp('像|如同|仿佛|犹如|好比|宛如|似');
final _examplePattern = RegExp('例如|比如|譬如|为例');

class CopyMaterialTemplates {
  const CopyMaterialTemplates({required this.hat, required this.relation});

  const CopyMaterialTemplates.empty() : hat = '', relation = '';

  final String hat;
  final String relation;

  bool get isComplete => hat.isNotEmpty && relation.isNotEmpty;
}

/// 根据两个概念生成帽子句与车轱辘关系句；任一概念为空时返回空模板。
CopyMaterialTemplates buildCopyMaterialTemplates(String a, String b) {
  final left = a.trim();
  final right = b.trim();
  if (left.isEmpty || right.isEmpty) {
    return const CopyMaterialTemplates.empty();
  }
  return CopyMaterialTemplates(
    hat: '$left是$right的重要基础。',
    relation: '$left决定$right，$right反作用于$left，二者紧密联系、不可分割。',
  );
}
