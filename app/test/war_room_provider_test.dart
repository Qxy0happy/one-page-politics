import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/exam_record.dart';
import 'package:one_page_politics/providers/war_room_provider.dart';
import 'package:one_page_politics/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

ExamRecord _record(
  String id, {
  String title = '2026 真题',
  DateTime? date,
  DateTime? createdAt,
  int singleCorrect = 14,
  int multiCorrect = 12,
  List<String> linkedWrongItemIds = const [],
}) {
  final day = date ?? DateTime(2026, 12, 1);
  return ExamRecord(
    id: id,
    title: title,
    date: day,
    createdAt: createdAt ?? DateTime(2026, 12, 1, 10),
    singleCorrect: singleCorrect,
    multiCorrect: multiCorrect,
    linkedWrongItemIds: linkedWrongItemIds,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late SharedPreferences prefs;
  late StorageService storage;
  late WarRoomProvider war;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('war_room_');
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    storage = StorageService(prefs, directory: () async => directory);
    war = WarRoomProvider(storage: storage, prefs: prefs);
  });

  tearDown(() async {
    war.dispose();
    if (await directory.exists()) await directory.delete(recursive: true);
  });

  test('添加、覆盖与删除真题记录都会落盘', () async {
    await war.load();
    await war.addRecord(
      _record('r1', title: '旧标题', date: DateTime(2026, 12, 1)),
    );
    await war.addRecord(
      _record(
        'r2',
        date: DateTime(2026, 12, 2),
        createdAt: DateTime(2026, 12, 2, 9),
      ),
    );
    await war.addRecord(
      _record('r1', title: '新标题', date: DateTime(2026, 12, 1)),
    );

    expect(war.records.map((record) => record.id), ['r2', 'r1']);
    final saved = await storage.loadRecords();
    expect(saved.map((record) => record.id), ['r2', 'r1']);
    expect(saved.firstWhere((record) => record.id == 'r1').title, '新标题');

    await war.deleteRecord('r2');

    expect(war.records.single.id, 'r1');
    expect((await storage.loadRecords()).single.id, 'r1');
  });

  test('清空全部数据归零真题、遍数与计时器', () async {
    await war.load();
    await war.addPass();
    war.startTimer(war.methodTimer);
    await war.addRecord(_record('r1'));

    await war.clearAll();

    expect(war.passCount, 0);
    expect(war.lastPass, isNull);
    expect(war.records, isEmpty);
    expect(war.methodTimer.isRunning, isFalse);
    expect(war.methodTimer.remaining, war.methodTimer.duration);
    expect(prefs.getInt('passCount'), isNull);
    expect(prefs.getString('passLastDate'), isNull);
    expect(await storage.loadRecords(), isEmpty);
  });

  test('知识点计时器沿用 sheet 键并显示新文案', () {
    expect(war.sheetTimer.key, 'sheet');
    expect(war.sheetTimer.label, '知识点 30min');
  });

  test('损坏的真题文件被隔离并按空记录读取', () async {
    final file = File('${directory.path}/exam_records.json')
      ..writeAsStringSync('{not json');

    expect(await storage.loadRecords(), isEmpty);
    expect(file.existsSync(), isFalse);
    final quarantined = directory
        .listSync()
        .where((entry) => entry.path.contains('.corrupt-'))
        .length;
    expect(quarantined, 1);
  });

  test('真题 JSON 往返保留旧关联字段与总分', () {
    final restored = ExamRecord.fromJson(
      _record('r1', linkedWrongItemIds: const ['a', 'b']).toJson(),
    );

    expect(restored.totalScore, 38);
    expect(restored.linkedWrongItemIds, ['a', 'b']);
    expect(restored.title, '2026 真题');
  });
}
