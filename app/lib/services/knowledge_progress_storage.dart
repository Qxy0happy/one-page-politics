import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/knowledge_progress.dart';

class KnowledgeProgressStorageException implements Exception {
  KnowledgeProgressStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 知识点进度独立 JSON；不读写条目进度或 `knowledge_items.json`。
class KnowledgeProgressStorage {
  KnowledgeProgressStorage({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationDocumentsDirectory;

  static const fileName = 'knowledge_point_progress.json';
  static const schemaVersion = 1;

  final Future<Directory> Function() _directory;

  Future<Directory> _ensureDirectory() async {
    final dir = await _directory();
    await dir.create(recursive: true);
    return dir;
  }

  Future<File> _file({String name = fileName}) async {
    final dir = await _ensureDirectory();
    return File('${dir.path}/$name');
  }

  /// 返回 ID → 进度；文件不存在时为空。孤儿进度（库中没有的 ID）原样保留。
  Future<Map<String, KnowledgeProgress>> load() async {
    final file = await _file();
    final loaded = await _read(file);
    if (loaded != null) return loaded;

    final fromBackup = await _read(await _file(name: '$fileName.bak'));
    if (fromBackup != null) {
      await save(fromBackup);
      return fromBackup;
    }
    return const {};
  }

  Future<Map<String, KnowledgeProgress>?> _read(File file) async {
    if (!await file.exists()) return null;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) {
        await _quarantine(file);
        return null;
      }
      if (decoded['schemaVersion'] != schemaVersion) {
        throw KnowledgeProgressStorageException('知识点进度版本不兼容，请先导出备份');
      }
      final raw = decoded['progress'];
      if (raw is! List) {
        await _quarantine(file);
        return null;
      }
      final progress = <String, KnowledgeProgress>{};
      for (final entry in raw.whereType<Map>()) {
        final item = KnowledgeProgress.fromJson(
          Map<String, dynamic>.from(entry),
        );
        if (item.id.isEmpty) continue;
        progress[item.id] = item;
      }
      return progress;
    } catch (error) {
      if (error is KnowledgeProgressStorageException) rethrow;
      await _quarantine(file);
      return null;
    }
  }

  Future<void> save(Map<String, KnowledgeProgress> progress) async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    final backup = File('${file.path}.bak');
    await temp.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'schemaVersion': schemaVersion,
        'progress': progress.values
            .map((item) => item.toJson())
            .toList(growable: false),
      }),
      flush: true,
    );
    if (await file.exists()) {
      if (await backup.exists()) await backup.delete();
      await file.rename(backup.path);
    }
    await temp.rename(file.path);
  }

  Future<void> clear() async {
    for (final name in [fileName, '$fileName.bak', '$fileName.tmp']) {
      final file = await _file(name: name);
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> _quarantine(File file) async {
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await file.rename('${file.path}.corrupt-$stamp');
    } catch (_) {
      // 保留原文件；隔离失败不覆盖数据。
    }
  }
}
