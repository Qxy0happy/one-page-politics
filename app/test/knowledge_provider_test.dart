import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/knowledge_point.dart';
import 'package:one_page_politics/models/knowledge_progress.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_point_storage.dart';
import 'package:one_page_politics/services/knowledge_progress_storage.dart';
import 'package:one_page_politics/services/knowledge_seed_service.dart';

import 'support/knowledge_fixtures.dart';

void main() {
  late Directory directory;
  late KnowledgePointStorage storage;
  late KnowledgeProgressStorage progressStorage;
  late KnowledgeProvider provider;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('knowledge_provider_');
    storage = KnowledgePointStorage(directory: () async => directory);
    progressStorage = KnowledgeProgressStorage(
      directory: () async => directory,
    );
    provider = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: progressStorage,
      seedService: KnowledgeSeedService.none(),
    );
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test('load 按科目与编号排序', () async {
    await storage.save(sampleKnowledgePoints().reversed.toList());

    await provider.load();

    expect(provider.loading, isFalse);
    expect(provider.error, isNull);
    expect(provider.points.map((point) => point.id), ['001', '037']);
    expect(provider.totalCount, 2);
  });

  test('导入后持久化，重复导入按 ID 合并而不重复', () async {
    await provider.load();

    final first = await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    expect(first.errors, isEmpty);
    expect(first.added, 3);
    expect(first.updated, 0);
    expect(provider.points.map((point) => point.id), ['001', '037', '095']);
    final saved = await storage.load();
    expect(saved!.map((point) => point.id), ['001', '037', '095']);

    final again = await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    expect(again.added, 0);
    expect(again.updated, 3);
    expect(provider.points, hasLength(3));
  });

  test('解析失败时不写入任何知识点，错误带文件与行号', () async {
    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    final before = provider.points.map((point) => point.id).toList();

    final result = await provider.importMarkdown(
      fileName: 'broken.md',
      text: brokenReviewMarkdown,
    );

    expect(result.added, 0);
    expect(result.updated, 0);
    final error = result.errors.single;
    expect(error.fileName, 'broken.md');
    expect(error.line, 8);
    expect(error.message, contains('颜色标签未闭合'));
    expect(provider.points.map((point) => point.id), before);
    expect((await storage.load())!.map((point) => point.id), before);
  });

  test('科目筛选与计数', () async {
    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    expect(provider.subjectCounts[KnowledgeSubject.mayuan], 1);
    expect(provider.subjectCounts[KnowledgeSubject.shigang], 1);
    expect(provider.subjectCounts[KnowledgeSubject.qita], 1);

    provider.setSubjectFilter(KnowledgeSubject.shigang);
    expect(provider.filteredPoints.single.id, '037');

    provider.setSubjectFilter(null);
    expect(provider.filteredPoints, hasLength(3));
  });

  test('一次导入多份文件按科目合并，计数由数据计算', () async {
    await provider.load();

    final result = await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);

    expect(result.isValid, isTrue);
    expect(result.added, 4);
    expect(result.updated, 0);
    expect(provider.points.map((point) => point.id), [
      '001',
      '002',
      '037',
      '095',
    ]);
    expect(provider.totalCount, 4);
    expect(provider.totalSubPointCount, 3);
    expect(provider.subjectCounts, {
      KnowledgeSubject.mayuan: 2,
      KnowledgeSubject.shigang: 1,
      KnowledgeSubject.qita: 1,
    });
  });

  test('空库首次导入必须覆盖全部科目，缺少时不写入', () async {
    await provider.load();

    final result = await provider.importMarkdown(
      fileName: '马原.md',
      text: multiMayuanMarkdown,
    );

    expect(result.isValid, isFalse);
    expect(result.added, 0);
    final message = result.errors.single.message;
    expect(message, contains('首次导入'));
    expect(message, contains('史纲'));
    expect(message, contains('其他'));
    expect(provider.points, isEmpty);
    expect(await storage.load(), isNull);
  });

  test('空库首次导入覆盖三个科目成功，非空库允许单科目重导入', () async {
    await provider.load();
    final first = await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);
    expect(first.isValid, isTrue);
    expect(first.added, 4);

    final again = await provider.importMarkdown(
      fileName: '马原.md',
      text: updatedMayuanOneMarkdown,
    );
    expect(again.isValid, isTrue);
    expect(again.updated, 1);
    expect(again.missing, 1);
  });

  test('多文件库重启后恢复，同 ID 再导入更新而不重复', () async {
    await provider.load();
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);

    final reloaded = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: progressStorage,
      seedService: KnowledgeSeedService.none(),
    );
    await reloaded.load();
    expect(reloaded.points.map((point) => point.id), [
      '001',
      '002',
      '037',
      '095',
    ]);
    expect(reloaded.totalSubPointCount, 3);

    final again = await reloaded.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
    ]);
    expect(again.added, 0);
    expect(again.updated, 2);
    expect(reloaded.points, hasLength(4));
    expect((await storage.load())!, hasLength(4));
  });

  test('多文件整批校验：任一坏文件都不写入', () async {
    await provider.load();
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);
    final before = provider.points.map((point) => point.id).toList();

    final result = await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
      KnowledgeSourceFile(fileName: 'bad.md', text: brokenReviewMarkdown),
    ]);

    expect(result.isValid, isFalse);
    expect(result.errors.single.fileName, 'bad.md');
    expect(result.errors.single.line, 8);
    expect(result.errors.single.message, contains('颜色标签未闭合'));
    expect(provider.points.map((point) => point.id), before);
    expect((await storage.load())!.map((point) => point.id), before);
  });

  test('跨文件重复 ID 明确失败且不写入半套数据', () async {
    await provider.load();
    const duplicate = '''# 史纲 · 知识点 001–001
---
<a id="kp-001"></a>
## 001 · 重复条目
`史纲` · 原稿 p.1 · 子知识点 0
重复正文
---
''';

    final result = await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: duplicate),
    ]);

    expect(result.isValid, isFalse);
    final error = result.errors.single;
    expect(error.fileName, '史纲.md');
    expect(error.line, 4);
    expect(error.message, contains('重复知识点 ID'));
    expect(error.message, contains('马原.md:4'));
    expect(provider.points, isEmpty);
    expect(await storage.load(), isNull);
  });

  test('全文搜索覆盖标题、正文与子知识点，且忽略颜色标签', () async {
    await provider.load();
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);

    provider.setQuery('高质量发展');
    final bodyHit = provider.searchHits.single;
    expect(bodyHit.point.id, '001');
    expect(bodyHit.subPointId, '001.1');
    expect(bodyHit.snippet, contains('高质量发展'));

    provider.setQuery('本质');
    final introHit = provider.searchHits.single;
    expect(introHit.point.id, '002');
    expect(introHit.subPointId, isNull);

    provider.setQuery('史纲整体脉络');
    expect(provider.searchHits.single.point.id, '037');

    provider.setQuery('<blue>');
    expect(provider.searchHits, isEmpty);

    provider.setQuery('');
    expect(provider.searchHits, isEmpty);
  });

  test('编号查找命中完整 ID，筛选不影响查找', () async {
    await provider.load();
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);

    provider.setSubjectFilter(KnowledgeSubject.shigang);
    expect(provider.pointById('001')?.title, '马恩第一个无产阶级政党');
    expect(provider.pointById('999'), isNull);
  });

  test('加载版本不兼容的文件时暴露错误而不崩溃', () async {
    File('${directory.path}/knowledge_points.json')
        .writeAsStringSync(jsonEncode({'schemaVersion': 99, 'points': []}));

    await provider.load();

    expect(provider.points, isEmpty);
    expect(provider.error, contains('版本不兼容'));
  });

  test('标记已读累加复习次数并立即持久化', () async {
    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    expect(provider.isRead('001'), isFalse);
    expect(provider.progressFor('001').reviewCount, 0);

    await provider.markRead('001');

    expect(provider.isRead('001'), isTrue);
    expect(provider.progressFor('001').reviewCount, 1);

    await provider.markRead('001');

    expect(provider.progressFor('001').reviewCount, 2);
    expect((await progressStorage.load())['001']!.reviewCount, 2);
  });

  test('标星切换立即持久化，重启后已读与标星恢复', () async {
    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    await provider.markRead('001');

    await provider.toggleStar('001');

    expect(provider.isStarred('001'), isTrue);
    expect((await progressStorage.load())['001']!.isStarred, isTrue);

    final reloaded = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: progressStorage,
      seedService: KnowledgeSeedService.none(),
    );
    await reloaded.load();
    expect(reloaded.isRead('001'), isTrue);
    expect(reloaded.isStarred('001'), isTrue);
    expect(reloaded.progressFor('001').reviewCount, 1);

    await reloaded.toggleStar('001');

    expect(reloaded.isStarred('001'), isFalse);
    final again = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: progressStorage,
      seedService: KnowledgeSeedService.none(),
    );
    await again.load();
    expect(again.isStarred('001'), isFalse);
  });

  test('进度保存失败被捕获并暴露错误，不产生未处理异常', () async {
    final failing = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: FailingKnowledgeProgressStorage(),
      seedService: KnowledgeSeedService.none(),
    );
    await failing.load();
    await failing.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    await failing.markRead('001');

    expect(failing.progressError, contains('进度保存失败'));
    expect(failing.progressError, contains('磁盘已满'));

    await failing.toggleStar('001');

    expect(failing.progressError, contains('进度保存失败'));
    expect(failing.isStarred('001'), isTrue);
  });

  test('全部/未读/标星筛选与计数，可组合科目和搜索', () async {
    await provider.load();
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);
    await provider.markRead('001');
    await provider.toggleStar('037');

    expect(provider.unreadCount, 3);
    expect(provider.starredCount, 1);

    provider.setFilter(KnowledgeFilter.unread);
    expect(provider.filteredPoints.map((point) => point.id), [
      '002',
      '037',
      '095',
    ]);

    provider.setFilter(KnowledgeFilter.starred);
    expect(provider.filteredPoints.single.id, '037');

    provider.setFilter(KnowledgeFilter.all);
    expect(provider.filteredPoints, hasLength(4));

    provider.setQuery('高质量发展');
    expect(provider.searchHits.single.point.id, '001');

    provider.setFilter(KnowledgeFilter.unread);
    expect(provider.searchHits, isEmpty);

    provider.setFilter(KnowledgeFilter.all);
    provider.setSubjectFilter(KnowledgeSubject.shigang);
    expect(provider.searchHits, isEmpty);

    provider.setSubjectFilter(KnowledgeSubject.mayuan);
    expect(provider.searchHits.single.point.id, '001');

    provider.setFilter(KnowledgeFilter.starred);
    expect(provider.searchHits, isEmpty);
  });

  test('筛选不影响编号查找', () async {
    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    await provider.markRead('001');
    provider.setFilter(KnowledgeFilter.unread);
    provider.setQuery('不存在的文本');

    expect(provider.pointById('001')?.title, '马恩第一个无产阶级政党');
  });

  test('库中不存在的孤儿进度在导入与重启后保留且不计入计数', () async {
    await progressStorage.save({
      '999': const KnowledgeProgress(
        id: '999',
        isRead: true,
        isStarred: true,
        reviewCount: 4,
      ),
    });

    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    expect(provider.progressFor('999').isStarred, isTrue);
    expect(provider.progressFor('999').reviewCount, 4);
    expect(provider.starredCount, 0);

    final reloaded = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: progressStorage,
      seedService: KnowledgeSeedService.none(),
    );
    await reloaded.load();
    expect(reloaded.progressFor('999').reviewCount, 4);
  });

  test('知识点进度不读写 549 条目文件', () async {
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

    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    await provider.markRead('001');
    await provider.toggleStar('001');

    expect(items.readAsStringSync(), before);
    final progressFile = File(
      '${directory.path}/knowledge_point_progress.json',
    );
    final raw = jsonDecode(progressFile.readAsStringSync());
    final ids = (raw['progress'] as List)
        .map((entry) => (entry as Map)['id'])
        .toSet();
    expect(ids, {'001'});
  });

  test('clearProgress 清空已读与标星但保留知识点内容', () async {
    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    await provider.markRead('001');
    await provider.toggleStar('037');
    final pointCount = provider.totalCount;

    await provider.clearProgress();

    expect(pointCount, greaterThan(0));
    expect(provider.totalCount, pointCount);
    expect(provider.starredCount, 0);
    expect(provider.unreadCount, pointCount);
    expect(await progressStorage.load(), isEmpty);

    final reloaded = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: progressStorage,
      seedService: KnowledgeSeedService.none(),
    );
    await reloaded.load();

    expect(reloaded.totalCount, pointCount);
    expect(reloaded.starredCount, 0);
    expect(reloaded.unreadCount, pointCount);
  });
}
