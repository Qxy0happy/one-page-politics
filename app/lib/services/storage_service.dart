import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/exam_record.dart';

class StorageException implements Exception {
  StorageException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 真题记录的文件存储；偏好设置由调用方直接使用 [SharedPreferences]。
///
/// 写入沿用临时文件 → 备份 → 重命名的原子流程，损坏文件会被隔离而不覆盖。
class StorageService {
  StorageService(this.prefs, {Future<Directory> Function()? directory})
    : _directory = directory ?? getApplicationDocumentsDirectory;

  final SharedPreferences prefs;
  final Future<Directory> Function() _directory;

  static const _recordsFile = 'exam_records.json';
  static const _schemaVersion = 1;

  Future<File> _file(String name) async {
    final dir = await _directory();
    await dir.create(recursive: true);
    return File('${dir.path}/$name');
  }

  Future<List<ExamRecord>> loadRecords() async {
    final file = await _file(_recordsFile);
    if (!await file.exists()) return const [];
    try {
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is! Map<String, dynamic>) return const [];
      if (decoded['schemaVersion'] != _schemaVersion) {
        throw StorageException('数据版本不兼容，请先导出备份');
      }
      final raw = decoded['records'];
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map((e) => ExamRecord.fromJson(Map<String, dynamic>.from(e)))
          .toList(growable: false);
    } catch (error) {
      if (error is StorageException) rethrow;
      await _quarantine(file);
      return const [];
    }
  }

  Future<void> saveRecords(List<ExamRecord> records) async {
    final file = await _file(_recordsFile);
    await _writeJson(file, {
      'schemaVersion': _schemaVersion,
      'records': records.map((e) => e.toJson()).toList(),
    });
  }

  Future<void> _writeJson(File target, Map<String, dynamic> payload) async {
    final temp = File('${target.path}.tmp');
    final backup = File('${target.path}.bak');
    await temp.writeAsString(
      const JsonEncoder.withIndent('  ').convert(payload),
      flush: true,
    );
    if (await target.exists()) {
      if (await backup.exists()) await backup.delete();
      await target.rename(backup.path);
    }
    await temp.rename(target.path);
  }

  Future<void> _quarantine(File file) async {
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await file.rename('${file.path}.corrupt-$stamp');
    } catch (_) {
      // 保留原文件；不因清理失败覆盖数据。
    }
  }
}
