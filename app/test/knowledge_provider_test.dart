import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/knowledge_point.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_point_storage.dart';

import 'support/knowledge_fixtures.dart';

void main() {
  late Directory directory;
  late KnowledgePointStorage storage;
  late KnowledgeProvider provider;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('knowledge_provider_');
    storage = KnowledgePointStorage(directory: () async => directory);
    provider = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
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
    expect(first.added, 2);
    expect(first.updated, 0);
    expect(provider.points.map((point) => point.id), ['001', '037']);
    final saved = await storage.load();
    expect(saved!.map((point) => point.id), ['001', '037']);

    final again = await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    expect(again.added, 0);
    expect(again.updated, 2);
    expect(provider.points, hasLength(2));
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
    expect(provider.subjectCounts[KnowledgeSubject.qita], isNull);

    provider.setSubjectFilter(KnowledgeSubject.shigang);
    expect(provider.filteredPoints.single.id, '037');

    provider.setSubjectFilter(null);
    expect(provider.filteredPoints, hasLength(2));
  });

  test('加载版本不兼容的文件时暴露错误而不崩溃', () async {
    File('${directory.path}/knowledge_points.json')
        .writeAsStringSync(jsonEncode({'schemaVersion': 99, 'points': []}));

    await provider.load();

    expect(provider.points, isEmpty);
    expect(provider.error, contains('版本不兼容'));
  });
}
