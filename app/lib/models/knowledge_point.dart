/// 知识点与现有条目并行的内容类型：ID 为原稿编号 `NNN`，不参与条目进度。
library;

/// 审阅稿覆盖的三个科目；“其他”是新标签，不复用 [Subject.xinsixiang]。
enum KnowledgeSubject { mayuan, shigang, qita }

extension KnowledgeSubjectX on KnowledgeSubject {
  String get label => switch (this) {
    KnowledgeSubject.mayuan => '马原',
    KnowledgeSubject.shigang => '史纲',
    KnowledgeSubject.qita => '其他',
  };
}

/// 原稿颜色标签只表示视觉强调，不代表考点语义。
enum KnowledgeColor { red, blue, amber, purple, green, teal }

KnowledgeSubject? knowledgeSubjectForLabel(String label) {
  for (final subject in KnowledgeSubject.values) {
    if (subject.label == label) return subject;
  }
  return null;
}

KnowledgeColor? knowledgeColorForName(Object? name) {
  if (name is! String) return null;
  for (final color in KnowledgeColor.values) {
    if (color.name == name) return color;
  }
  return null;
}

/// 段落内的一段文本；[color] 为空表示普通正文。
class KnowledgeSpan {
  const KnowledgeSpan({required this.text, this.color});

  final String text;
  final KnowledgeColor? color;

  Map<String, dynamic> toJson() => {
    'text': text,
    if (color != null) 'color': color!.name,
  };

  factory KnowledgeSpan.fromJson(Map<String, dynamic> json) {
    return KnowledgeSpan(
      text: json['text'] as String? ?? '',
      color: knowledgeColorForName(json['color']),
    );
  }
}

/// 正文块：空行分段；图片占位以 [isImage] 标记。
class KnowledgeParagraph {
  const KnowledgeParagraph({required this.spans, this.isImage = false});

  final List<KnowledgeSpan> spans;
  final bool isImage;

  String get plainText => spans.map((span) => span.text).join();

  Map<String, dynamic> toJson() => {
    'isImage': isImage,
    'spans': spans.map((span) => span.toJson()).toList(),
  };

  factory KnowledgeParagraph.fromJson(Map<String, dynamic> json) {
    final raw = json['spans'];
    return KnowledgeParagraph(
      isImage: json['isImage'] as bool? ?? false,
      spans: raw is List
          ? raw
                .whereType<Map>()
                .map(
                  (span) =>
                      KnowledgeSpan.fromJson(Map<String, dynamic>.from(span)),
                )
                .toList(growable: false)
          : const [],
    );
  }
}

/// 子知识点 `NNN.M`，不单独计进度。
class KnowledgeSubPoint {
  const KnowledgeSubPoint({
    required this.id,
    required this.title,
    this.body = const [],
  });

  final String id;
  final String title;
  final List<KnowledgeParagraph> body;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body.map((paragraph) => paragraph.toJson()).toList(),
  };

  factory KnowledgeSubPoint.fromJson(Map<String, dynamic> json) {
    final raw = json['body'];
    return KnowledgeSubPoint(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      body: raw is List
          ? raw
                .whereType<Map>()
                .map(
                  (paragraph) => KnowledgeParagraph.fromJson(
                    Map<String, dynamic>.from(paragraph),
                  ),
                )
                .toList(growable: false)
          : const [],
    );
  }
}

/// 一条知识点 `NNN`：原稿的编号块边界。
class KnowledgePoint {
  const KnowledgePoint({
    required this.id,
    required this.title,
    required this.subject,
    this.pageStart,
    this.pageEnd,
    this.titleNote = '',
    this.sourceNote = '',
    this.intro = const [],
    this.subPoints = const [],
  });

  final String id;
  final String title;
  final KnowledgeSubject subject;
  final int? pageStart;
  final int? pageEnd;
  final String titleNote;
  final String sourceNote;
  final List<KnowledgeParagraph> intro;
  final List<KnowledgeSubPoint> subPoints;

  String get displayTitle => '$id · $title';

  String get pageLabel {
    if (pageStart == null) return '页码未知';
    if (pageEnd == null || pageEnd == pageStart) return 'p.$pageStart';
    return 'p.$pageStart–$pageEnd';
  }

  /// 全库展示顺序：先按科目枚举顺序，再按三位编号字典序。
  static int compareBySubjectAndId(KnowledgePoint a, KnowledgePoint b) {
    final bySubject = a.subject.index.compareTo(b.subject.index);
    if (bySubject != 0) return bySubject;
    return a.id.compareTo(b.id);
  }

  static const Object _unset = Object();

  KnowledgePoint copyWith({
    String? id,
    String? title,
    KnowledgeSubject? subject,
    Object? pageStart = _unset,
    Object? pageEnd = _unset,
    String? titleNote,
    String? sourceNote,
    List<KnowledgeParagraph>? intro,
    List<KnowledgeSubPoint>? subPoints,
  }) {
    return KnowledgePoint(
      id: id ?? this.id,
      title: title ?? this.title,
      subject: subject ?? this.subject,
      pageStart: identical(pageStart, _unset)
          ? this.pageStart
          : pageStart as int?,
      pageEnd: identical(pageEnd, _unset) ? this.pageEnd : pageEnd as int?,
      titleNote: titleNote ?? this.titleNote,
      sourceNote: sourceNote ?? this.sourceNote,
      intro: intro ?? this.intro,
      subPoints: subPoints ?? this.subPoints,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'subject': subject.name,
    'pageStart': pageStart,
    'pageEnd': pageEnd,
    'titleNote': titleNote,
    'sourceNote': sourceNote,
    'intro': intro.map((paragraph) => paragraph.toJson()).toList(),
    'subPoints': subPoints.map((subPoint) => subPoint.toJson()).toList(),
  };

  factory KnowledgePoint.fromJson(Map<String, dynamic> json) {
    final rawIntro = json['intro'];
    final rawSubPoints = json['subPoints'];
    return KnowledgePoint(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      subject: _subjectByName(json['subject']) ?? KnowledgeSubject.mayuan,
      pageStart: json['pageStart'] as int?,
      pageEnd: json['pageEnd'] as int?,
      titleNote: json['titleNote'] as String? ?? '',
      sourceNote: json['sourceNote'] as String? ?? '',
      intro: rawIntro is List
          ? rawIntro
                .whereType<Map>()
                .map(
                  (paragraph) => KnowledgeParagraph.fromJson(
                    Map<String, dynamic>.from(paragraph),
                  ),
                )
                .toList(growable: false)
          : const [],
      subPoints: rawSubPoints is List
          ? rawSubPoints
                .whereType<Map>()
                .map(
                  (subPoint) => KnowledgeSubPoint.fromJson(
                    Map<String, dynamic>.from(subPoint),
                  ),
                )
                .toList(growable: false)
          : const [],
    );
  }

  static KnowledgeSubject? _subjectByName(Object? name) {
    if (name is! String) return null;
    for (final subject in KnowledgeSubject.values) {
      if (subject.name == name) return subject;
    }
    return null;
  }
}
