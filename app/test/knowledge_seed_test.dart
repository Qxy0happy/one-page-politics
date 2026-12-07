import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/knowledge_point.dart';
import 'package:one_page_politics/models/knowledge_progress.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_point_storage.dart';
import 'package:one_page_politics/services/knowledge_progress_storage.dart';
import 'package:one_page_politics/services/knowledge_seed_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/knowledge_fixtures.dart';

const _validAssets = {
  '马原.md': multiMayuanMarkdown,
  '史纲.md': multiShigangMarkdown,
  '其他.md': multiQitaMarkdown,
};

KnowledgeSeedService _seedService(
  Map<String, String> assets,
  SharedPreferences prefs,
) {
  return KnowledgeSeedService(
    preferences: prefs,
    loadAsset: (key) async {
      final text = assets[key.split('/').last];
      if (text == null) throw StateError('缺少 asset：$key');
      return text;
    },
  );
}

void main() {
  late Directory directory;
  late KnowledgePointStorage storage;
  late KnowledgeProgressStorage progressStorage;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('knowledge_seed_');
    storage = KnowledgePointStorage(directory: () async => directory);
    progressStorage = KnowledgeProgressStorage(
      directory: () async => directory,
    );
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  KnowledgeProvider providerWith(KnowledgeSeedService seedService) {
    return KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: progressStorage,
      seedService: seedService,
    );
  }

  test('空库首次启动导入内置知识点并记录修订号', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final provider = providerWith(_seedService(_validAssets, prefs));

    await provider.load();

    expect(provider.error, isNull);
    expect(provider.seedError, isNull);
    expect(provider.points.map((point) => point.id), [
      '001',
      '002',
      '037',
      '095',
    ]);
    expect((await storage.load())!.map((point) => point.id), [
      '001',
      '002',
      '037',
      '095',
    ]);
    expect(
      prefs.getInt(KnowledgeSeedService.revisionKey),
      KnowledgeSeedService.revision,
    );
  });

  test('修订号未变时不读取也不重导内置资源', () async {
    SharedPreferences.setMockInitialValues({
      KnowledgeSeedService.revisionKey: KnowledgeSeedService.revision,
    });
    final prefs = await SharedPreferences.getInstance();
    await storage.save([knowledgePoint(id: '001', title: '用户已有内容')]);
    var assetReads = 0;
    final provider = providerWith(
      KnowledgeSeedService(
        preferences: prefs,
        loadAsset: (key) async {
          assetReads++;
          return _validAssets[key.split('/').last]!;
        },
      ),
    );

    await provider.load();

    expect(assetReads, 0);
    expect(provider.points.single.title, '用户已有内容');
    expect(provider.seedError, isNull);
  });

  test('修订号提升时按 ID 更新正文，保留进度与用户补充条目', () async {
    SharedPreferences.setMockInitialValues({
      KnowledgeSeedService.revisionKey: KnowledgeSeedService.revision - 1,
    });
    final prefs = await SharedPreferences.getInstance();
    await storage.save([
      knowledgePoint(id: '001', title: '上一版标题'),
      knowledgePoint(
        id: '900',
        title: '用户补充',
        subject: KnowledgeSubject.qita,
        pageStart: null,
      ),
    ]);
    await progressStorage.save({
      '001': const KnowledgeProgress(
        id: '001',
        isRead: true,
        isStarred: true,
        reviewCount: 3,
      ),
    });
    final provider = providerWith(_seedService(_validAssets, prefs));

    await provider.load();

    expect(provider.pointById('001')!.title, '马恩第一个无产阶级政党');
    expect(provider.pointById('900')!.title, '用户补充');
    expect(provider.points.map((point) => point.id), [
      '001',
      '002',
      '037',
      '095',
      '900',
    ]);
    expect(provider.isRead('001'), isTrue);
    expect(provider.isStarred('001'), isTrue);
    expect(provider.progressFor('001').reviewCount, 3);
    expect(
      prefs.getInt(KnowledgeSeedService.revisionKey),
      KnowledgeSeedService.revision,
    );
    expect((await storage.load())!, hasLength(5));
  });

  test('内置资源解析失败时保留已存库、不写库也不记录修订号', () async {
    SharedPreferences.setMockInitialValues({
      KnowledgeSeedService.revisionKey: KnowledgeSeedService.revision - 1,
    });
    final prefs = await SharedPreferences.getInstance();
    await storage.save(sampleKnowledgePoints());
    final provider = providerWith(
      _seedService({..._validAssets, '马原.md': brokenReviewMarkdown}, prefs),
    );

    await provider.load();

    expect(provider.seedError, contains('颜色标签未闭合'));
    expect(provider.points.map((point) => point.id), ['001', '037']);
    expect(provider.pointById('001')!.title, '马恩第一个无产阶级政党');
    expect((await storage.load())!.map((point) => point.id), ['001', '037']);
    expect(
      prefs.getInt(KnowledgeSeedService.revisionKey),
      KnowledgeSeedService.revision - 1,
    );
  });
}
