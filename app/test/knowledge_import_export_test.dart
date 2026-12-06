import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/knowledge_point.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/services/knowledge_point_exporter.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_point_storage.dart';
import 'package:one_page_politics/services/knowledge_progress_storage.dart';

import 'support/knowledge_fixtures.dart';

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

/// 与库中 001（马原）发生科目冲突。
const conflictingShigangMarkdown = '''# 史纲 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 冲突条目

`史纲` · 原稿 p.1 · 子知识点 0

冲突正文

---
''';

void main() {
  late Directory directory;
  late KnowledgePointStorage storage;
  late KnowledgeProgressStorage progressStorage;
  late KnowledgeProvider provider;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('knowledge_import_');
    storage = KnowledgePointStorage(directory: () async => directory);
    progressStorage = KnowledgeProgressStorage(
      directory: () async => directory,
    );
    provider = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: progressStorage,
    );
    await provider.load();
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  Future<void> seedLibrary() async {
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);
  }

  List<Map<String, dynamic>> contentOf(List<KnowledgePoint> points) =>
      points.map((point) => point.toJson()).toList();

  test('预览给出新增/更新/缺失计数，应用前不写入', () async {
    await provider.importMarkdown(fileName: '马原.md', text: multiMayuanMarkdown);
    final savedBefore = contentOf((await storage.load())!);

    final plan = provider.previewImport(const [
      KnowledgeSourceFile(fileName: '马原.md', text: updatedMayuanOneMarkdown),
    ]);

    expect(plan.isValid, isTrue);
    expect(plan.added, 0);
    expect(plan.updated, 1);
    expect(plan.missing, 1);
    expect(plan.addedIds, isEmpty);
    expect(plan.updatedIds, ['001']);
    expect(plan.missingIds, ['002']);
    expect(provider.pointById('001')!.title, '马恩第一个无产阶级政党');
    expect(contentOf((await storage.load())!), savedBefore);
  });

  test('缺失只作用于导入文件声明的范围内，其他科目不受影响', () async {
    await seedLibrary();
    await provider.markRead('037');
    await provider.toggleStar('095');

    final plan = provider.previewImport(const [
      KnowledgeSourceFile(fileName: '马原.md', text: updatedMayuanOneMarkdown),
    ]);

    expect(plan.missingIds, ['002']);

    final result = await provider.applyImport(plan);

    expect(result.added, 0);
    expect(result.updated, 1);
    expect(result.missing, 1);
    expect(provider.points.map((point) => point.id), ['001', '037', '095']);
    expect(provider.pointById('002'), isNull);
    expect(provider.isRead('037'), isTrue);
    expect(provider.isStarred('095'), isTrue);
    expect((await progressStorage.load()).keys, containsAll(['037', '095']));
  });

  test('新增条目按声明范围计算 added', () async {
    await provider.importMarkdown(fileName: '马原.md', text: multiMayuanMarkdown);

    final plan = provider.previewImport(const [
      KnowledgeSourceFile(fileName: '马原.md', text: mayuanThreeMarkdown),
    ]);

    expect(plan.addedIds, ['003']);
    expect(plan.updated, 0);
    expect(plan.missing, 0);

    final result = await provider.applyImport(plan);

    expect(result.added, 1);
    expect(provider.points.map((point) => point.id), ['001', '002', '003']);
  });

  test('内容更新保留已读、标星与复习次数', () async {
    await provider.importMarkdown(fileName: '马原.md', text: multiMayuanMarkdown);
    await provider.markRead('001');
    await provider.markRead('001');
    await provider.toggleStar('001');

    final plan = provider.previewImport(const [
      KnowledgeSourceFile(fileName: '马原.md', text: updatedMayuanOneMarkdown),
    ]);
    await provider.applyImport(plan);

    final updated = provider.pointById('001')!;
    expect(updated.title, '马恩第一个无产阶级政党（修订）');
    expect(updated.subPoints.single.title, '共产主义者同盟（修订）');
    expect(provider.isRead('001'), isTrue);
    expect(provider.isStarred('001'), isTrue);
    expect(provider.progressFor('001').reviewCount, 2);
    expect((await progressStorage.load())['001']!.reviewCount, 2);
  });

  test('缺失条目隐藏但进度保留，同 ID 重新出现时恢复', () async {
    await provider.importMarkdown(fileName: '马原.md', text: multiMayuanMarkdown);
    await provider.markRead('002');
    await provider.toggleStar('002');

    await provider.importMarkdown(
      fileName: '马原.md',
      text: updatedMayuanOneMarkdown,
    );

    expect(provider.pointById('002'), isNull);
    expect(provider.points.map((point) => point.id), ['001']);
    expect(provider.isRead('002'), isTrue);
    expect(provider.isStarred('002'), isTrue);
    expect(provider.progressFor('002').reviewCount, 1);
    expect((await progressStorage.load()).containsKey('002'), isTrue);

    final result = await provider.importMarkdown(
      fileName: '马原.md',
      text: multiMayuanMarkdown,
    );

    expect(result.added, 1);
    expect(result.updated, 1);
    expect(result.missing, 0);
    expect(provider.pointById('002')!.title, '马克思主义');
    expect(provider.isRead('002'), isTrue);
    expect(provider.isStarred('002'), isTrue);
    expect(provider.progressFor('002').reviewCount, 1);
  });

  test('坏文件不写入，库与进度保持不变', () async {
    await seedLibrary();
    await provider.markRead('001');
    final pointsBefore = contentOf(provider.points);
    final savedBefore = contentOf((await storage.load())!);
    final progressBefore = await progressStorage.load();

    final plan = provider.previewImport(const [
      KnowledgeSourceFile(fileName: 'bad.md', text: brokenReviewMarkdown),
    ]);

    expect(plan.isValid, isFalse);
    expect(plan.errors.single.fileName, 'bad.md');

    final result = await provider.applyImport(plan);

    expect(result.isValid, isFalse);
    expect(result.errors.single.message, contains('颜色标签未闭合'));
    expect(contentOf(provider.points), pointsBefore);
    expect(contentOf((await storage.load())!), savedBefore);
    expect(
      (await progressStorage.load()).map(
        (id, progress) => MapEntry(id, progress.toJson()),
      ),
      progressBefore.map((id, progress) => MapEntry(id, progress.toJson())),
    );
  });

  test('科目编号冲突使整批导入失败且不写入', () async {
    await provider.importMarkdown(fileName: '马原.md', text: multiMayuanMarkdown);
    final savedBefore = contentOf((await storage.load())!);

    final plan = provider.previewImport(const [
      KnowledgeSourceFile(fileName: '史纲.md', text: conflictingShigangMarkdown),
    ]);

    expect(plan.isValid, isFalse);
    final error = plan.errors.single;
    expect(error.fileName, '史纲.md');
    expect(error.message, contains('编号冲突'));
    expect(error.message, contains('001'));

    final result = await provider.applyImport(plan);

    expect(result.isValid, isFalse);
    expect(contentOf(provider.points), savedBefore);
    expect(contentOf((await storage.load())!), savedBefore);
    expect(provider.pointById('001')!.subject, KnowledgeSubject.mayuan);
  });

  test('导出包含多科目信封与结构，且不写进度', () async {
    await seedLibrary();
    await provider.markRead('001');
    await provider.toggleStar('037');

    final markdown = KnowledgePointExporter().export(provider.points);

    expect(markdown, contains('# 马原 · 知识点 001–002'));
    expect(markdown, contains('# 史纲 · 知识点 037–037'));
    expect(markdown, contains('# 其他 · 知识点 095–095'));
    expect(markdown, contains('<a id="kp-001"></a>'));
    expect(markdown, contains('## 001 · 马恩第一个无产阶级政党'));
    expect(markdown, contains('`马原` · 原稿 p.11 · 子知识点 2'));
    expect(markdown, contains('### 001.1 · 共产主义者同盟'));
    expect(markdown, contains('<amber>高质量发展</amber>'));
    expect(markdown, isNot(contains('isRead')));
    expect(markdown, isNot(contains('isStarred')));
    expect(markdown, isNot(contains('reviewCount')));
  });

  test('导出可往返：重新解析得到相同规范化内容与稳定 ID', () async {
    await seedLibrary();
    await provider.markRead('001');
    await provider.toggleStar('037');

    final markdown = KnowledgePointExporter().export(provider.points);
    final parsed = KnowledgePointParser().parse(
      markdown,
      fileName: 'knowledge_points_export.md',
    );

    expect(parsed.errors, isEmpty);
    expect(parsed.points.map((point) => point.id), [
      '001',
      '002',
      '037',
      '095',
    ]);
    expect(contentOf(parsed.points), contentOf(provider.points));

    final result = await provider.importMarkdown(
      fileName: 'knowledge_points_export.md',
      text: markdown,
    );

    expect(result.added, 0);
    expect(result.updated, 4);
    expect(result.missing, 0);
    expect(contentOf(provider.points), contentOf(parsed.points));
    expect(provider.isRead('001'), isTrue);
    expect(provider.isStarred('037'), isTrue);
  });

  test('导出保留备注、图片与颜色，往返内容一致', () async {
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    final markdown = KnowledgePointExporter().export(provider.points);

    expect(markdown, contains('> 标题说明：原稿无 ### 标题。'));
    expect(markdown, contains('> 原稿说明：「彳亍」保留原文。'));
    expect(markdown, contains('> [图] 史纲整体脉络'));

    final parsed = KnowledgePointParser().parse(markdown);
    expect(parsed.errors, isEmpty);
    expect(contentOf(parsed.points), contentOf(provider.points));
  });

  test('同科目不连续编号导出为多个信封仍可往返', () async {
    await provider.importFiles(const [
      KnowledgeSourceFile(
        fileName: '马原.md',
        text:
            '# 马原 · 知识点 001–001\n---\n<a id="kp-001"></a>\n'
            '## 001 · 一\n\n`马原` · 原稿 p.1 · 子知识点 0\n\n正文一\n---\n',
      ),
      KnowledgeSourceFile(
        fileName: '马原2.md',
        text:
            '# 马原 · 知识点 003–003\n---\n<a id="kp-003"></a>\n'
            '## 003 · 三\n\n`马原` · 原稿 p.3 · 子知识点 0\n\n正文三\n---\n',
      ),
    ]);

    final markdown = KnowledgePointExporter().export(provider.points);

    expect(markdown, contains('# 马原 · 知识点 001–001'));
    expect(markdown, contains('# 马原 · 知识点 003–003'));

    final parsed = KnowledgePointParser().parse(markdown);
    expect(parsed.errors, isEmpty);
    expect(contentOf(parsed.points), contentOf(provider.points));
  });

  test('导入与导出不读写 549 条目文件', () async {
    final items = File('${directory.path}/knowledge_items.json')
      ..writeAsStringSync(
        jsonEncode({
          'schemaVersion': 1,
          'items': [
            {'id': 'sentinel', 'isStarred': true, 'reviewCount': 7},
          ],
        }),
      );
    final before = items.readAsStringSync();

    await seedLibrary();
    await provider.markRead('001');
    KnowledgePointExporter().export(provider.points);
    await provider.importMarkdown(
      fileName: '马原.md',
      text: updatedMayuanOneMarkdown,
    );

    expect(items.readAsStringSync(), before);
  });
}
