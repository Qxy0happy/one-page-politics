import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/knowledge_point.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';

import 'support/knowledge_fixtures.dart';

const _review = '''# 马原 · 知识点 001–002

> 来源：合成测试
## 颜色图例

| 标签 | 颜色 |
|---|---|
| &lt;red&gt; | red |

---

<a id="kp-001"></a>
## 001 · 马恩第一个无产阶级政党

`马原` · 原稿 p.11 · 子知识点 2

> 标题说明：原稿无 ### 标题。

<blue>马克思和恩格斯建立的</blue><amber>第一个无产阶级政党</amber>

> [图] 史纲整体脉络

### 001.1 · 必由之路

推动<red>高</red>质量发展

第一行
第二行

> 原稿说明：「彳亍」保留原文。

### 001.2 · 第二个

第二子知识点正文

---

<a id="kp-002"></a>
## 002 · 马克思主义

`马原` · 原稿 p.11–12 · 子知识点 0

马克思主义的<blue>本质</blue>属性

---
''';

void main() {
  final parser = KnowledgePointParser();

  test('跳过前言与图例，解析用户知识点、子知识点与颜色', () {
    final result = parser.parse(_review, fileName: '马原.md');

    expect(result.errors, isEmpty);
    expect(result.points, hasLength(2));

    final first = result.points.first;
    expect(first.id, '001');
    expect(first.title, '马恩第一个无产阶级政党');
    expect(first.subject, KnowledgeSubject.mayuan);
    expect(first.pageStart, 11);
    expect(first.pageEnd, 11);
    expect(first.pageLabel, 'p.11');
    expect(first.titleNote, '原稿无 ### 标题。');
    expect(first.sourceNote, '「彳亍」保留原文。');
    expect(first.intro, hasLength(2));

    final colored = first.intro.first;
    expect(colored.spans.map((span) => span.text), ['马克思和恩格斯建立的', '第一个无产阶级政党']);
    expect(colored.spans.map((span) => span.color), [
      KnowledgeColor.blue,
      KnowledgeColor.amber,
    ]);
    expect(first.intro.last.isImage, isTrue);
    expect(first.intro.last.plainText, '[图] 史纲整体脉络');

    expect(first.subPoints, hasLength(2));
    expect(first.subPoints.first.id, '001.1');
    expect(first.subPoints.first.title, '必由之路');
    expect(first.subPoints.first.body, hasLength(2));
    expect(first.subPoints.first.body.first.plainText, '推动高质量发展');
    expect(first.subPoints.first.body.first.spans[1].color, KnowledgeColor.red);
    expect(first.subPoints.first.body.last.plainText, '第一行\n第二行');
    expect(first.subPoints.last.body.single.plainText, '第二子知识点正文');

    final second = result.points.last;
    expect(second.id, '002');
    expect(second.pageLabel, 'p.11–12');
    expect(second.subPoints, isEmpty);
  });

  test('未闭合颜色标签按文件与行号拒绝整份文件', () {
    final result = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题
`马原` · 原稿 p.1 · 子知识点 0
正文<red>未闭合
---
''', fileName: 'broken.md');

    expect(result.points, isEmpty);
    final error = result.errors.single;
    expect(error.fileName, 'broken.md');
    expect(error.line, 6);
    expect(error.message, contains('颜色标签未闭合'));
    expect(error.toString(), 'broken.md:6: 颜色标签未闭合：<red>');
  });

  test('不支持的标签、悬空锚点、标题为空都带行号', () {
    final unsupported = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题
`马原` · 原稿 p.1 · 子知识点 0
正文<yellow>黄色</yellow>
---
''', fileName: 'yellow.md');
    expect(unsupported.errors.single.line, 6);
    expect(unsupported.errors.single.message, contains('<yellow>'));

    final dangling = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
''', fileName: 'dangling.md');
    expect(dangling.errors.single.line, 3);
    expect(dangling.errors.single.message, contains('悬空锚点'));

    final empty = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 
`马原` · 原稿 p.1 · 子知识点 0
---
''', fileName: 'empty.md');
    expect(empty.errors.single.line, 4);
    expect(empty.errors.single.message, contains('标题为空'));
  });

  test('子知识点编号跳号、归属错误与数量不符被拒绝', () {
    final jump = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题
`马原` · 原稿 p.1 · 子知识点 1
### 001.2 · 跳号
正文
---
''', fileName: 'jump.md');
    expect(jump.errors.single.line, 6);
    expect(jump.errors.single.message, contains('子知识点编号'));

    final owner = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题
`马原` · 原稿 p.1 · 子知识点 1
### 002.1 · 挂错
正文
---
''', fileName: 'owner.md');
    expect(owner.errors.single.line, 6);
    expect(owner.errors.single.message, contains('不属于词条 001'));

    final count = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题
`马原` · 原稿 p.1 · 子知识点 1
### 001.1 · 第一个
正文
### 001.2 · 第二个
正文
---
''', fileName: 'count.md');
    expect(count.errors.single.line, 5);
    expect(count.errors.single.message, contains('子知识点数量'));
  });

  test('子知识点跨页重复同一标题视为续页，不新增子条目', () {
    final result = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题

`马原` · 原稿 p.1–2 · 子知识点 1

引言

### 001.1 · 跨页小节

第一页正文

### 001.1 · 跨页小节

第二页正文

---
''', fileName: 'page-break.md');

    expect(result.errors, isEmpty);
    final subPoints = result.points.single.subPoints;
    expect(subPoints, hasLength(1));
    expect(subPoints.single.id, '001.1');
    expect(subPoints.single.title, '跨页小节');
    expect(subPoints.single.body.map((paragraph) => paragraph.plainText), [
      '第一页正文',
      '第二页正文',
    ]);
  });

  test('子知识点标题为空时按文件与行号拒绝，不自动补全', () {
    final result = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题
`马原` · 原稿 p.1 · 子知识点 1
### 001.1
正文
---
''', fileName: 'empty-sub.md');

    expect(result.points, isEmpty);
    final error = result.errors.firstWhere(
      (error) => error.message.contains('标题为空'),
    );
    expect(error.line, 6);
    expect(error.message, contains('001.1'));
  });

  test('重复 ID、重复锚点与未知标题被拒绝', () {
    final duplicate = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题
`马原` · 原稿 p.1 · 子知识点 0
正文
---
<a id="kp-001"></a>
## 001 · 重复
`马原` · 原稿 p.1 · 子知识点 0
正文
---
''', fileName: 'duplicate.md');
    expect(duplicate.errors.single.line, 9);
    expect(duplicate.errors.single.message, contains('重复'));

    final unknown = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题
`马原` · 原稿 p.1 · 子知识点 0
正文
## 颜色图例
''', fileName: 'unknown.md');
    expect(unknown.errors.single.line, 7);
    expect(unknown.errors.single.message, contains('无法识别的标题'));
  });

  test('没有知识点锚点时给出明确错误', () {
    final result = parser.parse('# 马原 · 知识点 001–001\n\n> 空稿\n');

    expect(result.points, isEmpty);
    expect(result.errors.single.message, contains('未找到知识点锚点'));
  });

  test('同一文件可包含多个一级标题，科目以元数据为准', () {
    final result = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 马原条目
`马原` · 原稿 p.1 · 子知识点 0
正文
---
# 其他 · 知识点 095–095
---
<a id="kp-095"></a>
## 095 · 其他条目
`其他` · 原稿 页码未知 · 子知识点 0
正文
---
''', fileName: 'mixed.md');

    expect(result.errors, isEmpty);
    expect(result.points.map((point) => point.subject), [
      KnowledgeSubject.mayuan,
      KnowledgeSubject.qita,
    ]);
    expect(result.points.last.pageStart, isNull);
    expect(result.points.last.pageLabel, '页码未知');
  });

  test('parseAll 按文件顺序合并多份知识点稿', () {
    final result = parser.parseAll(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);

    expect(result.errors, isEmpty);
    expect(result.points.map((point) => point.id), [
      '001',
      '002',
      '037',
      '095',
    ]);
    expect(result.points.map((point) => point.subject), [
      KnowledgeSubject.mayuan,
      KnowledgeSubject.mayuan,
      KnowledgeSubject.shigang,
      KnowledgeSubject.qita,
    ]);
    expect(result.points.last.pageStart, isNull);
  });

  test('parseAll 拒绝跨文件重复 ID 并指出第二个文件与行号', () {
    const duplicate = '''# 史纲 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 重复条目
`史纲` · 原稿 p.1 · 子知识点 0
重复正文
---
''';
    final result = parser.parseAll(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: duplicate),
    ]);

    expect(result.points, isEmpty);
    final error = result.errors.single;
    expect(error.fileName, '史纲.md');
    expect(error.line, 4);
    expect(error.message, contains('重复知识点 ID：001'));
    expect(error.message, contains('马原.md:4'));
  });

  test('一级标题科目与元数据不一致被拒绝', () {
    final result = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题
`史纲` · 原稿 p.1 · 子知识点 0
正文
---
''', fileName: 'mismatch.md');

    expect(result.points, isEmpty);
    final error = result.errors.single;
    expect(error.line, 5);
    expect(error.message, contains('元数据科目与一级标题不一致'));
    expect(error.message, contains('史纲'));
  });

  test('知识点编号跳号或超出本段范围被拒绝', () {
    final gap = parser.parse('''# 马原 · 知识点 001–003
---
<a id="kp-001"></a>
## 001 · 一
`马原` · 原稿 p.1 · 子知识点 0
正文
---
<a id="kp-003"></a>
## 003 · 三
`马原` · 原稿 p.3 · 子知识点 0
正文
---
''', fileName: 'gap.md');
    expect(gap.points, isEmpty);
    expect(gap.errors.single.line, 9);
    expect(gap.errors.single.message, contains('知识点编号不连续'));

    final outside = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-002"></a>
## 002 · 二
`马原` · 原稿 p.2 · 子知识点 0
正文
---
''', fileName: 'outside.md');
    expect(outside.points, isEmpty);
    expect(outside.errors.single.line, 4);
    expect(outside.errors.single.message, contains('超出本段范围'));
  });

  test('一级标题范围缺少尾部编号时被拒绝', () {
    final result = parser.parse('''# 马原 · 知识点 001–002
---
<a id="kp-001"></a>
## 001 · 一
`马原` · 原稿 p.1 · 子知识点 0
正文
---
''', fileName: 'short.md');

    expect(result.points, isEmpty);
    expect(result.errors.single.line, 1);
    expect(result.errors.single.message, contains('知识点编号不连续'));
    expect(result.errors.single.message, contains('缺失'));
  });

  test('元数据行缺失时拒绝该条目', () {
    final result = parser.parse('''# 马原 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 标题
直接正文
---
''', fileName: 'metadata.md');

    expect(result.errors.single.line, 5);
    expect(result.errors.single.message, contains('元数据'));
  });
}
