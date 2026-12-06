import 'dart:io';

import 'package:one_page_politics/models/knowledge_point.dart';
import 'package:one_page_politics/services/knowledge_point_storage.dart';

KnowledgePoint knowledgePoint({
  required String id,
  required String title,
  KnowledgeSubject subject = KnowledgeSubject.mayuan,
  int? pageStart = 11,
  int? pageEnd,
  String titleNote = '',
  String sourceNote = '',
  List<KnowledgeParagraph> intro = const [],
  List<KnowledgeSubPoint> subPoints = const [],
}) {
  return KnowledgePoint(
    id: id,
    title: title,
    subject: subject,
    pageStart: pageStart,
    pageEnd: pageEnd,
    titleNote: titleNote,
    sourceNote: sourceNote,
    intro: intro,
    subPoints: subPoints,
  );
}

List<KnowledgePoint> sampleKnowledgePoints() => [
  knowledgePoint(
    id: '001',
    title: '马恩第一个无产阶级政党',
    titleNote: '原稿无 ### 标题。',
    intro: const [
      KnowledgeParagraph(
        spans: [
          KnowledgeSpan(text: '马克思和恩格斯建立的'),
          KnowledgeSpan(text: '第一个无产阶级政党', color: KnowledgeColor.red),
        ],
      ),
    ],
    subPoints: const [
      KnowledgeSubPoint(
        id: '001.1',
        title: '共产主义者同盟',
        body: [
          KnowledgeParagraph(
            spans: [KnowledgeSpan(text: '建立', color: KnowledgeColor.blue)],
          ),
        ],
      ),
    ],
  ),
  knowledgePoint(
    id: '037',
    title: '史纲整体脉络',
    subject: KnowledgeSubject.shigang,
    pageStart: 18,
    intro: const [
      KnowledgeParagraph(
        isImage: true,
        spans: [KnowledgeSpan(text: '[图] 史纲整体脉络')],
      ),
    ],
  ),
];

/// 与真实审阅稿同构的小型合成稿；不含课程内容。
const sampleReviewMarkdown = '''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 马恩第一个无产阶级政党

`马原` · 原稿 p.11 · 子知识点 1

> 标题说明：原稿无 ### 标题。

<blue>马克思和恩格斯建立的</blue><red>第一个无产阶级政党</red>

### 001.1 · 共产主义者同盟

马克思和恩格斯建立的<amber>第一个无产阶级政党</amber>

> 原稿说明：「彳亍」保留原文。

---
# 史纲 · 知识点 037–037
---
<a id="kp-037"></a>
## 037 · 史纲整体脉络

`史纲` · 原稿 p.18 · 子知识点 0

> [图] 史纲整体脉络

---
''';

const brokenReviewMarkdown = '''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题

`马原` · 原稿 p.1 · 子知识点 0

正文<red>未闭合
---
''';

/// 组件测试用的内存存储，避免在 fake async 下做真实文件 I/O。
class MemoryKnowledgeStorage extends KnowledgePointStorage {
  MemoryKnowledgeStorage() : super(directory: () async => Directory.systemTemp);

  List<KnowledgePoint>? saved;

  @override
  Future<List<KnowledgePoint>?> load() async => saved;

  @override
  Future<void> save(List<KnowledgePoint> points) async {
    saved = List.unmodifiable(points);
  }

  @override
  Future<void> clear() async {
    saved = null;
  }
}
