/// 题库的真题模型：一道真题是最小练习单元，ID 为 `YYYY-NN`。
library;

enum ExamType { single, multiple }

extension ExamTypeX on ExamType {
  String get label => switch (this) {
    ExamType.single => '单选',
    ExamType.multiple => '多选',
  };
}

ExamType? examTypeForLabel(String label) {
  for (final type in ExamType.values) {
    if (type.label == label) return type;
  }
  return null;
}

enum ExamSubject { mayuan, shigang, sixiu, shizheng, dangdai }

extension ExamSubjectX on ExamSubject {
  String get label => switch (this) {
    ExamSubject.mayuan => '马原',
    ExamSubject.shigang => '史纲',
    ExamSubject.sixiu => '思修',
    ExamSubject.shizheng => '时政',
    ExamSubject.dangdai => '当代',
  };
}

ExamSubject? examSubjectForLabel(String label) {
  for (final subject in ExamSubject.values) {
    if (subject.label == label) return subject;
  }
  return null;
}

/// 真题选项；[label] 为 A–E，[text] 不含字母前缀。
class ExamOption {
  const ExamOption({required this.label, required this.text});

  final String label;
  final String text;

  ExamOption copyWith({String? label, String? text}) {
    return ExamOption(label: label ?? this.label, text: text ?? this.text);
  }

  Map<String, dynamic> toJson() => {'label': label, 'text': text};

  factory ExamOption.fromJson(Map<String, dynamic> json) {
    return ExamOption(
      label: json['label'] as String? ?? '',
      text: json['text'] as String? ?? '',
    );
  }
}

/// 一道真题：题干、选项、答案、摘要、原文、知识点映射与来源。
class ExamQuestion {
  const ExamQuestion({
    required this.id,
    required this.year,
    required this.number,
    required this.type,
    required this.subject,
    required this.stem,
    required this.options,
    required this.answer,
    required this.summary,
    this.analysis = '',
    this.kpIds = const [],
    this.tags = const [],
    required this.source,
  });

  final String id;
  final int year;
  final int number;
  final ExamType type;
  final ExamSubject subject;
  final String stem;
  final List<ExamOption> options;
  final List<String> answer;
  final String summary;
  final String analysis;
  final List<String> kpIds;
  final List<String> tags;
  final String source;

  ExamQuestion copyWith({
    String? id,
    int? year,
    int? number,
    ExamType? type,
    ExamSubject? subject,
    String? stem,
    List<ExamOption>? options,
    List<String>? answer,
    String? summary,
    String? analysis,
    List<String>? kpIds,
    List<String>? tags,
    String? source,
  }) {
    return ExamQuestion(
      id: id ?? this.id,
      year: year ?? this.year,
      number: number ?? this.number,
      type: type ?? this.type,
      subject: subject ?? this.subject,
      stem: stem ?? this.stem,
      options: options ?? this.options,
      answer: answer ?? this.answer,
      summary: summary ?? this.summary,
      analysis: analysis ?? this.analysis,
      kpIds: kpIds ?? this.kpIds,
      tags: tags ?? this.tags,
      source: source ?? this.source,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'year': year,
    'number': number,
    'type': type.name,
    'subject': subject.name,
    'stem': stem,
    'options': options.map((option) => option.toJson()).toList(growable: false),
    'answer': answer,
    'summary': summary,
    'analysis': analysis,
    'kpIds': kpIds,
    'tags': tags,
    'source': source,
  };

  factory ExamQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    final rawAnswer = json['answer'];
    final rawKpIds = json['kpIds'];
    final rawTags = json['tags'];
    return ExamQuestion(
      id: json['id'] as String? ?? '',
      year: json['year'] as int? ?? 0,
      number: json['number'] as int? ?? 0,
      type: _typeByName(json['type']) ?? ExamType.single,
      subject: _subjectByName(json['subject']) ?? ExamSubject.mayuan,
      stem: json['stem'] as String? ?? '',
      options: rawOptions is List
          ? rawOptions
                .whereType<Map>()
                .map(
                  (option) =>
                      ExamOption.fromJson(Map<String, dynamic>.from(option)),
                )
                .toList(growable: false)
          : const [],
      answer: rawAnswer is List
          ? rawAnswer.whereType<String>().toList(growable: false)
          : const [],
      summary: json['summary'] as String? ?? '',
      analysis: json['analysis'] as String? ?? '',
      kpIds: rawKpIds is List
          ? rawKpIds.whereType<String>().toList(growable: false)
          : const [],
      tags: rawTags is List
          ? rawTags.whereType<String>().toList(growable: false)
          : const [],
      source: json['source'] as String? ?? '',
    );
  }

  static ExamType? _typeByName(Object? name) {
    if (name is! String) return null;
    for (final type in ExamType.values) {
      if (type.name == name) return type;
    }
    return null;
  }

  static ExamSubject? _subjectByName(Object? name) {
    if (name is! String) return null;
    for (final subject in ExamSubject.values) {
      if (subject.name == name) return subject;
    }
    return null;
  }
}
