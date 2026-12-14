import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/services/progress_persistence.dart';

class _GatedStorage implements ProgressStorage<int> {
  final gate = Completer<void>();
  final snapshots = <Map<String, int>>[];
  final calls = <String>[];
  Map<String, int>? saved;
  int saveCalls = 0;
  int clearCalls = 0;

  @override
  Future<Map<String, int>> load() async => saved ?? const {};

  @override
  Future<void> save(Map<String, int> progress) async {
    saveCalls++;
    snapshots.add(Map.of(progress));
    calls.add('save');
    if (saveCalls == 1) await gate.future;
    saved = Map.of(progress);
  }

  @override
  Future<void> clear() async {
    clearCalls++;
    calls.add('clear');
    saved = null;
  }
}

class _FailingStorage implements ProgressStorage<int> {
  Object? loadError;
  var failNextSave = false;
  var failNextClear = false;
  Map<String, int> saved = {};

  @override
  Future<Map<String, int>> load() async {
    final error = loadError;
    if (error != null) throw error;
    return Map.of(saved);
  }

  @override
  Future<void> save(Map<String, int> progress) async {
    if (failNextSave) {
      failNextSave = false;
      throw StateError('磁盘已满');
    }
    saved = Map.of(progress);
  }

  @override
  Future<void> clear() async {
    if (failNextClear) {
      failNextClear = false;
      throw StateError('无法删除');
    }
    saved = {};
  }
}

void main() {
  test('load 读取快照，缺省值由 empty 提供', () async {
    final storage = _GatedStorage()..saved = {'a': 4};
    final persistence = ProgressPersistence<int>(
      storage: storage,
      empty: (id) => 0,
      label: '进度',
    );

    await persistence.load();

    expect(persistence.valueFor('a'), 4);
    expect(persistence.valueFor('missing'), 0);
    expect(persistence.error, isNull);
  });

  test('连续写入串行落盘，且每次保存使用独立快照', () async {
    final storage = _GatedStorage();
    final persistence = ProgressPersistence<int>(
      storage: storage,
      empty: (id) => 0,
      label: '进度',
    );
    await persistence.load();

    final first = persistence.put('a', 1);
    final second = persistence.put('b', 2);
    storage.gate.complete();
    await Future.wait([first, second]);

    expect(storage.saveCalls, 2);
    expect(storage.snapshots, [
      {'a': 1},
      {'a': 1, 'b': 2},
    ]);
    expect(storage.saved, {'a': 1, 'b': 2});
    expect(persistence.valueFor('a'), 1);
    expect(persistence.valueFor('b'), 2);
  });

  test('清空排在前一次写入之后，不回写旧快照', () async {
    final storage = _GatedStorage();
    final persistence = ProgressPersistence<int>(
      storage: storage,
      empty: (id) => 0,
      label: '进度',
    );
    await persistence.load();

    final write = persistence.put('a', 1);
    final clear = persistence.clear();
    storage.gate.complete();
    await Future.wait([write, clear]);

    expect(storage.calls, ['save', 'clear']);
    expect(storage.saved, isNull);
    expect(persistence.valueFor('a'), 0);
  });

  test('写入与清空失败被捕获，下一次成功后清空错误', () async {
    final storage = _FailingStorage()..failNextSave = true;
    final persistence = ProgressPersistence<int>(
      storage: storage,
      empty: (id) => 0,
      label: '进度',
    );
    await persistence.load();

    await persistence.put('a', 1);

    expect(persistence.error, contains('进度保存失败'));
    expect(persistence.error, contains('磁盘已满'));
    expect(persistence.valueFor('a'), 1);

    await persistence.put('b', 2);

    expect(persistence.error, isNull);
    expect(storage.saved, {'a': 1, 'b': 2});

    storage.failNextClear = true;
    await persistence.clear();

    expect(persistence.error, contains('进度清空失败'));
    expect(persistence.valueFor('a'), 0);
  });

  test('读取失败可上报或按领域选择忽略', () async {
    final storage = _FailingStorage()..loadError = StateError('文件损坏');
    final reported = ProgressPersistence<int>(
      storage: storage,
      empty: (id) => 0,
      label: '题目进度',
    );
    final ignored = ProgressPersistence<int>(
      storage: storage,
      empty: (id) => 0,
      label: '进度',
      reportLoadError: false,
    );

    await reported.load();
    await ignored.load();

    expect(reported.error, '题目进度读取失败：Bad state: 文件损坏');
    expect(reported.valueFor('a'), 0);
    expect(ignored.error, isNull);
    expect(ignored.valueFor('a'), 0);
  });
}
