import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/knowledge_progress.dart';
import 'package:one_page_politics/services/knowledge_point_storage.dart';
import 'package:one_page_politics/services/knowledge_progress_storage.dart';

import 'support/knowledge_fixtures.dart';

void main() {
  group('KnowledgeProgress', () {
    test('默认未读未标星，JSON 往返保持字段', () {
      const progress = KnowledgeProgress(id: '001');

      expect(progress.isRead, isFalse);
      expect(progress.isStarred, isFalse);
      expect(progress.reviewCount, 0);

      final restored = KnowledgeProgress.fromJson(progress.toJson());
      expect(restored.id, '001');
      expect(restored.isRead, isFalse);
      expect(restored.isStarred, isFalse);
      expect(restored.reviewCount, 0);

      final read = progress.copyWith(isRead: true, reviewCount: 3);
      expect(read.isRead, isTrue);
      expect(read.reviewCount, 3);
      expect(read.isStarred, isFalse);
    });
  });

  group('KnowledgeProgressStorage', () {
    late Directory directory;
    late KnowledgeProgressStorage storage;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('knowledge_progress_');
      storage = KnowledgeProgressStorage(directory: () async => directory);
    });

    tearDown(() async {
      if (await directory.exists()) await directory.delete(recursive: true);
    });

    File primary() => File('${directory.path}/knowledge_point_progress.json');

    test('保存后重新加载保持已读、标星与复习次数', () async {
      await storage.save({
        '001': const KnowledgeProgress(
          id: '001',
          isRead: true,
          isStarred: true,
          reviewCount: 2,
        ),
        '037': const KnowledgeProgress(id: '037'),
      });

      final loaded = await storage.load();

      expect(loaded['001']!.isRead, isTrue);
      expect(loaded['001']!.isStarred, isTrue);
      expect(loaded['001']!.reviewCount, 2);
      expect(loaded['037']!.isRead, isFalse);
      expect(jsonDecode(primary().readAsStringSync())['schemaVersion'], 1);
    });

    test('没有文件时返回空进度', () async {
      expect(await storage.load(), isEmpty);
    });

    test('主文件损坏时隔离并恢复备份', () async {
      await storage.save({
        '001': const KnowledgeProgress(id: '001', isRead: true),
      });
      await primary().copy('${primary().path}.bak');
      await primary().writeAsString('{ 不是 JSON');

      final loaded = await storage.load();

      expect(loaded['001']!.isRead, isTrue);
      final corrupt = directory.listSync().whereType<File>().where(
        (file) => file.path.contains('.corrupt-'),
      );
      expect(corrupt, hasLength(1));
      expect(jsonDecode(primary().readAsStringSync()), isA<Map>());
    });

    test('版本不兼容时抛出异常且不覆盖文件', () async {
      await primary().writeAsString(
        jsonEncode({'schemaVersion': 99, 'progress': []}),
      );

      await expectLater(
        storage.load(),
        throwsA(isA<KnowledgeProgressStorageException>()),
      );
      expect(jsonDecode(primary().readAsStringSync())['schemaVersion'], 99);
    });

    test('保留不在库中的孤儿进度', () async {
      await storage.save({
        '001': const KnowledgeProgress(id: '001', isRead: true),
        '999': const KnowledgeProgress(id: '999', isStarred: true),
      });

      final loaded = await storage.load();

      expect(loaded.keys, containsAll(['001', '999']));
      expect(loaded['999']!.isStarred, isTrue);
    });

    test('进度文件与 549 条目文件互不读写', () async {
      final items = File('${directory.path}/knowledge_items.json')
        ..writeAsStringSync('{"schemaVersion":1,"items":["sentinel"]}');
      final itemsBefore = items.readAsStringSync();

      await storage.save({
        '001': const KnowledgeProgress(id: '001', isRead: true),
      });
      await storage.load();
      await storage.clear();

      expect(items.readAsStringSync(), itemsBefore);
    });

    test('知识点内容库保存与清理不触碰进度文件', () async {
      await storage.save({
        '001': const KnowledgeProgress(id: '001', isStarred: true),
      });
      final progressBefore = primary().readAsStringSync();

      final points = KnowledgePointStorage(directory: () async => directory);
      await points.save(sampleKnowledgePoints());
      await points.clear();

      expect(primary().readAsStringSync(), progressBefore);
    });
  });
}
