import '../models/knowledge_point.dart';

class KnowledgeParseError {
  const KnowledgeParseError({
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

class KnowledgeParseResult {
  const KnowledgeParseResult({required this.points, required this.errors});

  final List<KnowledgePoint> points;
  final List<KnowledgeParseError> errors;

  bool get isValid => errors.isEmpty;
}

/// 独立解析知识点审阅稿；不复用条目解析器，也不接受半套结果。
class KnowledgePointParser {
  static final _anchor = RegExp(r'^<a id="kp-(\d{3})"></a>$');
  static final _entryHeading = RegExp(r'^## (\d{3}) · (.+)$');
  static final _emptyEntryHeading = RegExp(r'^## (\d{3}) ·\s*$');
  static final _subHeading = RegExp(r'^### (\d{3})\.(\d+)(?: · (.*))?$');
  static final _fileHeading = RegExp(r'^# (\S+) · 知识点 (\d{3})–(\d{3})$');
  static final _metadata = RegExp(
    r'^`([^`]+)` · 原稿 (?:p\.(\d+)(?:–(\d+))?|(页码未知)) · 子知识点 (\d+)$',
  );
  static final _titleNote = RegExp(r'^> 标题说明[：:]\s*(.*)$');
  static final _sourceNote = RegExp(r'^> 原稿说明[：:]\s*(.*)$');
  static final _image = RegExp(r'^> \[图\]\s*(.*)$');

  KnowledgeParseResult parse(String text, {String fileName = '知识点.md'}) {
    final errors = <KnowledgeParseError>[];
    final points = <KnowledgePoint>[];
    final seenIds = <String>{};
    final lines = text.split('\n');

    void fail(int line, String message) {
      errors.add(
        KnowledgeParseError(fileName: fileName, line: line, message: message),
      );
    }

    var started = false;
    String? pendingAnchor;
    var pendingAnchorLine = 0;
    _EntryBuilder? current;

    var paragraph = <String>[];
    var paragraphLine = 0;

    List<KnowledgeSpan>? parseSpans(String value, int line) {
      final spans = <KnowledgeSpan>[];
      final buffer = StringBuffer();
      KnowledgeColor? open;
      var index = 0;

      void flushPlain() {
        if (buffer.isEmpty) return;
        spans.add(KnowledgeSpan(text: buffer.toString()));
        buffer.clear();
      }

      while (index < value.length) {
        final openAt = value.indexOf('<', index);
        if (openAt < 0) {
          buffer.write(value.substring(index));
          break;
        }
        buffer.write(value.substring(index, openAt));
        final closeAt = value.indexOf('>', openAt);
        if (closeAt < 0) {
          fail(line, '颜色标签未闭合：<');
          return null;
        }
        final tag = value.substring(openAt + 1, closeAt);
        final isClosing = tag.startsWith('/');
        final name = isClosing ? tag.substring(1) : tag;
        final color = knowledgeColorForName(name);
        if (color == null) {
          fail(line, '不支持的标签 <$tag>');
          return null;
        }
        if (!isClosing) {
          if (open != null) {
            fail(line, '颜色标签不能嵌套：<${open.name}> 内的 <${color.name}>');
            return null;
          }
          flushPlain();
          open = color;
        } else {
          if (open != color) {
            fail(line, '颜色标签不匹配：</${color.name}>');
            return null;
          }
          final colored = buffer.toString();
          buffer.clear();
          if (colored.isNotEmpty) {
            spans.add(KnowledgeSpan(text: colored, color: color));
          }
          open = null;
        }
        index = closeAt + 1;
      }
      if (open != null) {
        fail(line, '颜色标签未闭合：<${open.name}>');
        return null;
      }
      flushPlain();
      return spans;
    }

    void flushParagraph() {
      if (paragraph.isEmpty || current == null) {
        paragraph = <String>[];
        return;
      }
      final spans = parseSpans(paragraph.join('\n'), paragraphLine);
      if (spans != null && spans.isNotEmpty) {
        current!.addParagraph(KnowledgeParagraph(spans: spans));
      }
      paragraph = <String>[];
    }

    void addImage(String content, int line) {
      flushParagraph();
      if (current == null) {
        fail(line, '图片占位出现在词条之外');
        return;
      }
      final label = content.trim().isEmpty ? '[图]' : '[图] ${content.trim()}';
      current!.addParagraph(
        KnowledgeParagraph(isImage: true, spans: [KnowledgeSpan(text: label)]),
      );
    }

    void finalize({required int line}) {
      flushParagraph();
      final entry = current;
      if (entry == null) return;
      if (!entry.metadataSeen && !entry.metadataErrorReported) {
        fail(entry.headingLine, '条目 ${entry.id} 缺少元数据行');
      } else if (entry.declaredSubPoints != null &&
          entry.declaredSubPoints != entry.subBuilders.length) {
        fail(
          entry.metadataLine,
          '子知识点数量不符：${entry.id} 声明 ${entry.declaredSubPoints}，'
          '实际 ${entry.subBuilders.length}',
        );
      }
      points.add(entry.build());
      current = null;
    }

    void beginEntry(String id, String title, int lineNumber) {
      flushParagraph();
      if (current != null) finalize(line: lineNumber);
      if (pendingAnchor == null) {
        fail(lineNumber, '缺少锚点：## $id · $title');
      } else if (pendingAnchor != id) {
        fail(lineNumber, '锚点编号与标题不一致：kp-$pendingAnchor 对应 $id');
      }
      if (!seenIds.add(id)) {
        fail(lineNumber, '重复知识点 ID：$id');
      }
      pendingAnchor = null;
      current = _EntryBuilder(id: id, title: title, headingLine: lineNumber);
    }

    for (var index = 0; index < lines.length; index++) {
      final lineNumber = index + 1;
      final line = lines[index].trim();

      if (line.isEmpty) {
        flushParagraph();
        continue;
      }

      if (!started) {
        final anchor = _anchor.firstMatch(line);
        if (anchor != null) {
          started = true;
          pendingAnchor = anchor.group(1);
          pendingAnchorLine = lineNumber;
        }
        continue;
      }

      final anchor = _anchor.firstMatch(line);
      if (anchor != null) {
        flushParagraph();
        final id = anchor.group(1)!;
        if (pendingAnchor != null) {
          fail(lineNumber, '连续锚点：<a id="kp-$pendingAnchor">');
        }
        if (current != null) finalize(line: lineNumber);
        pendingAnchor = id;
        pendingAnchorLine = lineNumber;
        continue;
      }

      if (line == '---') {
        flushParagraph();
        if (current != null) finalize(line: lineNumber);
        continue;
      }

      if (line.startsWith('# ') && !line.startsWith('## ')) {
        flushParagraph();
        if (pendingAnchor != null) {
          fail(pendingAnchorLine, '悬空锚点：<a id="kp-$pendingAnchor">');
          pendingAnchor = null;
        }
        if (current != null) finalize(line: lineNumber);
        if (_fileHeading.firstMatch(line) == null) {
          fail(lineNumber, '无法识别的一级标题：$line');
        }
        continue;
      }

      final emptyHeading = _emptyEntryHeading.firstMatch(line);
      if (emptyHeading != null) {
        fail(lineNumber, '标题为空：## ${emptyHeading.group(1)} ·');
        beginEntry(emptyHeading.group(1)!, '', lineNumber);
        continue;
      }

      final heading = _entryHeading.firstMatch(line);
      if (heading != null) {
        beginEntry(heading.group(1)!, heading.group(2)!, lineNumber);
        continue;
      }

      final sub = _subHeading.firstMatch(line);
      if (sub != null) {
        flushParagraph();
        final entry = current;
        if (entry == null) {
          fail(lineNumber, '子知识点出现在词条之外：$line');
          continue;
        }
        if (!entry.metadataSeen) {
          entry.metadataErrorReported = true;
          fail(lineNumber, '子知识点出现在元数据行之前：$line');
        }
        final owner = sub.group(1)!;
        final number = int.parse(sub.group(2)!);
        final expected = entry.subBuilders.length + 1;
        if (owner != entry.id) {
          fail(lineNumber, '子知识点 $owner.$number 不属于词条 ${entry.id}');
        }
        if (number != expected) {
          fail(
            lineNumber,
            '子知识点编号不连续：期望 ${entry.id}.$expected，'
            '实际 $owner.$number',
          );
        }
        final builder = _SubBuilder(
          id: '$owner.$number',
          title: sub.group(3) ?? '',
        );
        entry.subBuilders.add(builder);
        entry.currentSub = builder;
        continue;
      }

      if (line.startsWith('### ')) {
        fail(lineNumber, '无法识别的标题：$line');
        continue;
      }

      final metadata = _metadata.firstMatch(line);
      if (metadata != null) {
        flushParagraph();
        final entry = current;
        if (entry == null) {
          fail(lineNumber, '元数据行出现在词条之外：$line');
          continue;
        }
        if (entry.metadataSeen) {
          fail(lineNumber, '元数据行重复：${entry.id}');
          continue;
        }
        entry.metadataSeen = true;
        entry.metadataLine = lineNumber;
        final label = metadata.group(1)!;
        final subject = knowledgeSubjectForLabel(label);
        if (subject == null) {
          fail(lineNumber, '未知科目标签：$label');
        }
        entry.subject = subject;
        if (metadata.group(4) != null) {
          entry.pageStart = null;
          entry.pageEnd = null;
        } else {
          final start = int.parse(metadata.group(2)!);
          entry.pageStart = start;
          entry.pageEnd = metadata.group(3) == null
              ? start
              : int.parse(metadata.group(3)!);
        }
        entry.declaredSubPoints = int.parse(metadata.group(5)!);
        continue;
      }

      if (line.startsWith('`')) {
        fail(lineNumber, '元数据行格式错误：$line');
        continue;
      }

      final titleNote = _titleNote.firstMatch(line);
      if (titleNote != null) {
        flushParagraph();
        final entry = current;
        if (entry == null) {
          fail(lineNumber, '标题说明出现在词条之外');
          continue;
        }
        entry.titleNote = _appendNote(entry.titleNote, titleNote.group(1)!);
        continue;
      }

      final sourceNote = _sourceNote.firstMatch(line);
      if (sourceNote != null) {
        flushParagraph();
        final entry = current;
        if (entry == null) {
          fail(lineNumber, '原稿说明出现在词条之外');
          continue;
        }
        entry.sourceNote = _appendNote(entry.sourceNote, sourceNote.group(1)!);
        continue;
      }

      final image = _image.firstMatch(line);
      if (image != null) {
        addImage(image.group(1)!, lineNumber);
        continue;
      }

      if (line == '（原稿此处无正文）') {
        flushParagraph();
        continue;
      }

      if (line.startsWith('#')) {
        fail(lineNumber, '无法识别的标题：$line');
        continue;
      }

      final entry = current;
      if (entry == null) {
        fail(lineNumber, '正文出现在词条之外：$line');
        continue;
      }
      if (!entry.metadataSeen) {
        entry.metadataErrorReported = true;
        fail(lineNumber, '元数据行缺失：${entry.id}');
        continue;
      }
      if (paragraph.isEmpty) paragraphLine = lineNumber;
      paragraph.add(line);
    }

    flushParagraph();
    if (current != null) finalize(line: lines.length);
    if (pendingAnchor != null) {
      fail(pendingAnchorLine, '悬空锚点：<a id="kp-$pendingAnchor">');
    }
    if (!started) {
      fail(1, '未找到知识点锚点：<a id="kp-NNN"></a>');
    }

    if (errors.isNotEmpty) {
      return KnowledgeParseResult(points: const [], errors: errors);
    }
    return KnowledgeParseResult(points: points, errors: const []);
  }

  static String _appendNote(String existing, String value) =>
      existing.isEmpty ? value : '$existing\n$value';
}

class _EntryBuilder {
  _EntryBuilder({
    required this.id,
    required this.title,
    required this.headingLine,
  });

  final String id;
  final String title;
  final int headingLine;

  KnowledgeSubject? subject;
  int? pageStart;
  int? pageEnd;
  bool metadataSeen = false;
  bool metadataErrorReported = false;
  int metadataLine = 0;
  int? declaredSubPoints;
  String titleNote = '';
  String sourceNote = '';
  final List<KnowledgeParagraph> intro = [];
  final List<_SubBuilder> subBuilders = [];
  _SubBuilder? currentSub;

  void addParagraph(KnowledgeParagraph paragraph) {
    final sub = currentSub;
    if (sub == null) {
      intro.add(paragraph);
    } else {
      sub.body.add(paragraph);
    }
  }

  KnowledgePoint build() {
    return KnowledgePoint(
      id: id,
      title: title,
      subject: subject ?? KnowledgeSubject.mayuan,
      pageStart: pageStart,
      pageEnd: pageEnd,
      titleNote: titleNote,
      sourceNote: sourceNote,
      intro: List.unmodifiable(intro),
      subPoints: List.unmodifiable(
        subBuilders.map(
          (sub) => KnowledgeSubPoint(
            id: sub.id,
            title: sub.title,
            body: List.unmodifiable(sub.body),
          ),
        ),
      ),
    );
  }
}

class _SubBuilder {
  _SubBuilder({required this.id, required this.title});

  final String id;
  final String title;
  final List<KnowledgeParagraph> body = [];
}
