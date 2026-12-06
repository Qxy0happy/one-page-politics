import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/knowledge_point.dart';

class KnowledgeStorageException implements Exception {
  KnowledgeStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 知识点独立 JSON；与条目 `knowledge_items.json` 完全分离。
class KnowledgePointStorage {
  KnowledgePointStorage({Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationDocumentsDirectory;

  static const fileName = 'knowledge_points.json';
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

  Future<List<KnowledgePoint>?> load() async {
    final file = await _file();
    final loaded = await _read(file);
    if (loaded != null) return loaded;

    final fromBackup = await _read(await _file(name: '$fileName.bak'));
    if (fromBackup != null) {
      await save(fromBackup);
      return fromBackup;
    }
    return null;
  }

  Future<List<KnowledgePoint>?> _read(File file) async {
    if (!await file.exists()) return null;
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) {
        await _quarantine(file);
        return null;
      }
      if (decoded['schemaVersion'] != schemaVersion) {
        throw KnowledgeStorageException('知识点数据版本不兼容，请先导出备份');
      }
      final raw = decoded['points'];
      if (raw is! List) {
        await _quarantine(file);
        return null;
      }
      return raw
          .whereType<Map>()
          .map(
            (point) =>
                KnowledgePoint.fromJson(Map<String, dynamic>.from(point)),
          )
          .toList(growable: false);
    } catch (error) {
      if (error is KnowledgeStorageException) rethrow;
      await _quarantine(file);
      return null;
    }
  }

  Future<void> save(List<KnowledgePoint> points) async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    final backup = File('${file.path}.bak');
    await temp.writeAsString(
      const JsonEncoder.withIndent('  ').convert({
        'schemaVersion': schemaVersion,
        'points': points.map((point) => point.toJson()).toList(),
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
