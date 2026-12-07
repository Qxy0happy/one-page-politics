import 'dart:io';

import 'package:one_page_politics/models/knowledge_point.dart';
import 'package:one_page_politics/models/knowledge_progress.dart';
import 'package:one_page_politics/services/knowledge_point_storage.dart';
import 'package:one_page_politics/services/knowledge_progress_storage.dart';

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
# 其他 · 知识点 095–095
---
<a id="kp-095"></a>
## 095 · 其他条目

`其他` · 原稿 页码未知 · 子知识点 0

其他条目正文

---
''';

/// 001 内容更新但范围缩为 001–001，002 因此缺失。
const updatedMayuanOneMarkdown = '''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 马恩第一个无产阶级政党（修订）

`马原` · 原稿 p.11 · 子知识点 1

<blue>马克思和恩格斯建立的</blue><red>第一个无产阶级政党</red>

### 001.1 · 共产主义者同盟（修订）

修订后的子知识点正文

---
''';

const mayuanThreeMarkdown = '''# 马原 · 知识点 003–003
---
<a id="kp-003"></a>
## 003 · 新增知识点

`马原` · 原稿 p.13 · 子知识点 0

新增知识点正文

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

const multiMayuanMarkdown = '''# 马原 · 知识点 001–002
---
<a id="kp-001"></a>
## 001 · 马恩第一个无产阶级政党

`马原` · 原稿 p.11 · 子知识点 2

<blue>马克思和恩格斯建立的</blue><red>第一个无产阶级政党</red>

### 001.1 · 共产主义者同盟

推动<amber>高质量发展</amber>

### 001.2 · 第二个子知识点

第二个子知识点正文

---
<a id="kp-002"></a>
## 002 · 马克思主义

`马原` · 原稿 p.12 · 子知识点 0

马克思主义的<blue>本质</blue>属性

---
''';

const multiShigangMarkdown = '''# 史纲 · 知识点 037–037
---
<a id="kp-037"></a>
## 037 · 史纲整体脉络

`史纲` · 原稿 p.18 · 子知识点 1

### 037.1 · 时间线索

时间线索正文

---
''';

const multiQitaMarkdown = '''# 其他 · 知识点 095–095
---
<a id="kp-095"></a>
## 095 · 其他条目

`其他` · 原稿 页码未知 · 子知识点 0

其他条目正文

---
''';

/// 用于验证搜索命中后滚动定位：正文足够长，末尾子知识点默认在视口外。
const longReviewMarkdown = '''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 长条目

`马原` · 原稿 p.1 · 子知识点 1

段落 01
段落 02
段落 03
段落 04
段落 05
段落 06
段落 07
段落 08
段落 09
段落 10
段落 11
段落 12
段落 13
段落 14
段落 15
段落 16
段落 17
段落 18
段落 19
段落 20
段落 21
段落 22
段落 23
段落 24
段落 25
段落 26
段落 27
段落 28
段落 29
段落 30

### 001.1 · 末尾子知识点

命中文本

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

/// 组件测试用的内存进度存储，行为与真实文件一致但不落盘。
class MemoryKnowledgeProgressStorage extends KnowledgeProgressStorage {
  MemoryKnowledgeProgressStorage()
    : super(directory: () async => Directory.systemTemp);

  Map<String, KnowledgeProgress>? saved;

  @override
  Future<Map<String, KnowledgeProgress>> load() async => saved ?? const {};

  @override
  Future<void> save(Map<String, KnowledgeProgress> progress) async {
    saved = Map.unmodifiable(progress);
  }

  @override
  Future<void> clear() async {
    saved = null;
  }
}

/// 进度写入必定失败，用于验证保存错误被 Provider 捕获并暴露。
class FailingKnowledgeProgressStorage extends KnowledgeProgressStorage {
  FailingKnowledgeProgressStorage()
    : super(directory: () async => Directory.systemTemp);

  @override
  Future<Map<String, KnowledgeProgress>> load() async => const {};

  @override
  Future<void> save(Map<String, KnowledgeProgress> progress) async {
    throw StateError('磁盘已满');
  }

  @override
  Future<void> clear() async {}
}
