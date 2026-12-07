import '../models/knowledge_point.dart';
import '../models/tts_entry.dart';

/// 把一个知识点转换成朗读条目。
///
/// 标题固定为「知识点 NNN · 标题」；正文按阅读顺序拼接导语段落与各子
/// 知识点的标题、正文，只保留纯文本（不含颜色标签）。图片占位没有可朗读
/// 的文字，直接跳过。
TtsEntry knowledgeTtsEntry(KnowledgePoint point) {
  final parts = <String>[
    for (final paragraph in point.intro)
      if (!paragraph.isImage) paragraph.plainText.trim(),
    for (final subPoint in point.subPoints) ...[
      subPoint.title.trim().isEmpty ? subPoint.id : subPoint.title.trim(),
      for (final paragraph in subPoint.body)
        if (!paragraph.isImage) paragraph.plainText.trim(),
    ],
  ]..removeWhere((part) => part.isEmpty);

  return TtsEntry(title: '知识点 ${point.displayTitle}', body: parts.join('\n'));
}
