import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/exam_progress.dart';
import 'package:one_page_politics/services/exam_progress_storage.dart';

void main() {
  late Directory directory;
  late ExamProgressStorage storage;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('exam_progress_');
    storage = ExamProgressStorage(directory: () async => directory);
  });

  tearDown(() async {
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test('保存后可完整读回，清空后为空', () async {
    final progress = {
      '2025-07': ExamProgress(
        id: '2025-07',
        selected: const ['C'],
        correct: true,
        wrongCount: 0,
        starred: true,
        answeredAt: DateTime.utc(2026, 12, 7),
      ),
      '2025-17': ExamProgress(
        id: '2025-17',
        selected: const ['A'],
        correct: false,
        wrongCount: 2,
        answeredAt: DateTime.utc(2026, 12, 7),
      ),
    };

    await storage.save(progress);
    final loaded = await storage.load();

    expect(loaded['2025-07']!.selected, ['C']);
    expect(loaded['2025-07']!.correct, isTrue);
    expect(loaded['2025-07']!.starred, isTrue);
    expect(loaded['2025-07']!.answeredAt, DateTime.utc(2026, 12, 7));
    expect(loaded['2025-17']!.wrongCount, 2);
    expect(loaded['2025-17']!.status, ExamAnswerStatus.wrong);

    await storage.clear();
    expect(await storage.load(), isEmpty);
  });

  test('写入 schemaVersion 1 的 items 对象', () async {
    await storage.save({
      '2025-07': ExamProgress(
        id: '2025-07',
        selected: const ['C'],
        correct: true,
        answeredAt: DateTime.utc(2026, 12, 7),
      ),
    });
    final raw = jsonDecode(
      await File('${directory.path}/${ExamProgressStorage.fileName}')
          .readAsString(),
    ) as Map<String, dynamic>;

    expect(raw['schemaVersion'], 1);
    expect(raw['items'], isA<Map<String, dynamic>>());
    expect(raw.containsKey('progress'), isFalse);
    final item = (raw['items'] as Map)['2025-07'] as Map;
    expect(item['selected'], ['C']);
    expect(item['correct'], isTrue);
    expect(item.containsKey('id'), isFalse);
  });

  test('损坏文件隔离后返回空进度', () async {
    final file = File('${directory.path}/${ExamProgressStorage.fileName}');
    await file.writeAsString('{not json');

    expect(await storage.load(), isEmpty);

    final quarantined = await directory
        .list()
        .where((entity) => entity.path.contains('.corrupt-'))
        .toList();
    expect(quarantined, isNotEmpty);
  });
}
