import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/services/knowledge_point_storage.dart';

import 'support/knowledge_fixtures.dart';

void main() {
  late Directory directory;
  late KnowledgePointStorage storage;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('knowledge_storage_');
    storage = KnowledgePointStorage(directory: () async => directory);
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  File primary() => File('${directory.path}/knowledge_points.json');

  test('保存后重新加载保持模型与颜色', () async {
    await storage.save(sampleKnowledgePoints());

    final loaded = await storage.load();

    expect(loaded, isNotNull);
    expect(loaded!.map((point) => point.id), ['001', '037']);
    expect(
      loaded.first.intro.single.spans.last.color,
      sampleKnowledgePoints().first.intro.single.spans.last.color,
    );
    expect(loaded.first.subPoints.single.id, '001.1');
    expect(loaded.last.intro.single.isImage, isTrue);
    expect(primary().existsSync(), isTrue);
  });

  test('主文件损坏时隔离并恢复备份', () async {
    await storage.save(sampleKnowledgePoints());
    await primary().copy('${primary().path}.bak');
    await primary().writeAsString('{ 不是 JSON');

    final loaded = await storage.load();

    expect(loaded!.map((point) => point.id), ['001', '037']);
    final corrupt = directory.listSync().whereType<File>().where(
      (file) => file.path.contains('.corrupt-'),
    );
    expect(corrupt, hasLength(1));
    expect(jsonDecode(primary().readAsStringSync()), isA<Map>());
  });

  test('版本不兼容时抛出异常且不覆盖文件', () async {
    await primary().writeAsString(
      jsonEncode({'schemaVersion': 99, 'points': []}),
    );

    await expectLater(
      storage.load(),
      throwsA(isA<KnowledgeStorageException>()),
    );
    expect(jsonDecode(primary().readAsStringSync())['schemaVersion'], 99);
  });

  test('没有文件时返回 null', () async {
    expect(await storage.load(), isNull);
  });

  test('clear 只清理知识点文件', () async {
    final items = File('${directory.path}/knowledge_items.json')
      ..writeAsStringSync('{"schemaVersion":1,"items":[]}');
    await storage.save(sampleKnowledgePoints());
    await primary().copy('${primary().path}.bak');

    await storage.clear();

    expect(primary().existsSync(), isFalse);
    expect(File('${primary().path}.bak').existsSync(), isFalse);
    expect(items.existsSync(), isTrue);
    expect(items.readAsStringSync(), contains('items'));
  });
}
