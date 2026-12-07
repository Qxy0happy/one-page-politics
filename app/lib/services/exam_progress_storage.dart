import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/exam_progress.dart';
import 'json_file_store.dart';

class ExamProgressStorageException implements Exception {
  ExamProgressStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 单题进度独立 JSON；不读写知识点进度或题库资产。
class ExamProgressStorage {
  ExamProgressStorage({Future<Directory> Function()? directory})
    : _store = JsonFileStore<Map<String, ExamProgress>>(
        fileName: ExamProgressStorage.fileName,
        schemaVersion: ExamProgressStorage.schemaVersion,
        directory: directory ?? getApplicationDocumentsDirectory,
        schemaMessage: '题目进度版本不兼容，请先导出备份',
        schemaException: ExamProgressStorageException.new,
        encode: (progress) => {
          'progress': progress.values
              .map((item) => item.toJson())
              .toList(growable: false),
        },
        decode: (json) {
          final raw = json['progress'];
          if (raw is! List) throw const FormatException('progress 不是列表');
          final progress = <String, ExamProgress>{};
          for (final entry in raw.whereType<Map>()) {
            final item = ExamProgress.fromJson(
              Map<String, dynamic>.from(entry),
            );
            if (item.id.isEmpty) continue;
            progress[item.id] = item;
          }
          return progress;
        },
      );

  static const fileName = 'exam_progress.json';
  static const schemaVersion = 1;

  final JsonFileStore<Map<String, ExamProgress>> _store;

  /// 返回 ID → 进度；文件不存在时为空。孤儿进度（题库中没有的 ID）原样保留。
  Future<Map<String, ExamProgress>> load() async =>
      await _store.load() ?? const {};

  Future<void> save(Map<String, ExamProgress> progress) =>
      _store.save(progress);

  Future<void> clear() => _store.clear();
}
