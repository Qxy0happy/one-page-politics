import '../models/knowledge_point.dart';

/// 把整个知识点库序列化为一个可重新导入的 Markdown 文件。
///
/// 只写正文、编号、颜色与结构；进度保存在独立的进度文件，绝不写入导出结果。
class KnowledgePointExporter {
  String export(List<KnowledgePoint> points) {
    if (points.isEmpty) return '';
    final sorted = [...points]
      ..sort((a, b) {
        final bySubject = a.subject.index.compareTo(b.subject.index);
        if (bySubject != 0) return bySubject;
        return a.id.compareTo(b.id);
      });

    final buffer = StringBuffer();
    var index = 0;
    while (index < sorted.length) {
      final first = sorted[index];
      final runEnd = _runEnd(sorted, index);
      buffer
        ..writeln(
          '# ${first.subject.label} · 知识点 ${first.id}–${sorted[runEnd].id}',
        )
        ..writeln('---');
      for (var position = index; position <= runEnd; position++) {
        _writePoint(buffer, sorted[position]);
      }
      index = runEnd + 1;
    }
    return buffer.toString();
  }

  /// 同科目、编号连续的一段才能放进同一个 `# 科目 · 知识点 start–end` 信封。
  int _runEnd(List<KnowledgePoint> points, int start) {
    var end = start;
    while (end + 1 < points.length) {
      final current = points[end];
      final next = points[end + 1];
      final currentNumber = int.tryParse(current.id);
      final nextNumber = int.tryParse(next.id);
      if (next.subject != current.subject ||
          currentNumber == null ||
          nextNumber == null ||
          nextNumber != currentNumber + 1) {
        break;
      }
      end++;
    }
    return end;
  }

  void _writePoint(StringBuffer buffer, KnowledgePoint point) {
    buffer
      ..writeln('<a id="kp-${point.id}"></a>')
      ..writeln('## ${point.id} · ${point.title}')
      ..writeln()
      ..writeln(
        '`${point.subject.label}` · 原稿 ${_page(point)} · '
        '子知识点 ${point.subPoints.length}',
      )
      ..writeln();

    _writeNote(buffer, '标题说明', point.titleNote);
    _writeNote(buffer, '原稿说明', point.sourceNote);
    if (point.titleNote.isNotEmpty || point.sourceNote.isNotEmpty) {
      buffer.writeln();
    }

    _writeParagraphs(buffer, point.intro);
    for (final subPoint in point.subPoints) {
      buffer.writeln(
        subPoint.title.isEmpty
            ? '### ${subPoint.id}'
            : '### ${subPoint.id} · ${subPoint.title}',
      );
      buffer.writeln();
      _writeParagraphs(buffer, subPoint.body);
    }
    buffer.writeln('---');
  }

  void _writeNote(StringBuffer buffer, String label, String note) {
    if (note.isEmpty) return;
    for (final line in note.split('\n')) {
      buffer.writeln('> $label：$line');
    }
  }

  void _writeParagraphs(
    StringBuffer buffer,
    List<KnowledgeParagraph> paragraphs,
  ) {
    for (final paragraph in paragraphs) {
      if (paragraph.isImage) {
        const marker = '[图]';
        final text = paragraph.plainText;
        final label = text.startsWith(marker)
            ? text.substring(marker.length).trim()
            : text.trim();
        buffer.writeln(label.isEmpty ? '> [图]' : '> [图] $label');
      } else {
        final text = paragraph.spans.map(_spanText).join();
        if (text.isEmpty) continue;
        buffer.writeln(text);
      }
      buffer.writeln();
    }
  }

  String _spanText(KnowledgeSpan span) {
    final color = span.color;
    if (color == null) return span.text;
    return '<${color.name}>${span.text}</${color.name}>';
  }

  String _page(KnowledgePoint point) {
    final start = point.pageStart;
    if (start == null) return '页码未知';
    final end = point.pageEnd;
    if (end == null || end == start) return 'p.$start';
    return 'p.$start–$end';
  }
}
