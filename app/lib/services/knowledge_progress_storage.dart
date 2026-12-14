import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/knowledge_progress.dart';
import 'json_file_store.dart';
import 'progress_persistence.dart';

class KnowledgeProgressStorageException implements Exception {
  KnowledgeProgressStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 知识点进度独立 JSON；不读写条目进度或 `knowledge_items.json`。
class KnowledgeProgressStorage implements ProgressStorage<KnowledgeProgress> {
  KnowledgeProgressStorage({Future<Directory> Function()? directory})
    : _store = JsonFileStore<Map<String, KnowledgeProgress>>(
        fileName: KnowledgeProgressStorage.fileName,
        schemaVersion: KnowledgeProgressStorage.schemaVersion,
        directory: directory ?? getApplicationDocumentsDirectory,
        schemaMessage: '知识点进度版本不兼容，请先导出备份',
        schemaException: KnowledgeProgressStorageException.new,
        encode: (progress) => {
          'progress': progress.values
              .map((item) => item.toJson())
              .toList(growable: false),
        },
        decode: (json) {
          final raw = json['progress'];
          if (raw is! List) throw const FormatException('progress 不是列表');
          final progress = <String, KnowledgeProgress>{};
          for (final entry in raw.whereType<Map>()) {
            final item = KnowledgeProgress.fromJson(
              Map<String, dynamic>.from(entry),
            );
            if (item.id.isEmpty) continue;
            progress[item.id] = item;
          }
          return progress;
        },
      );

  static const fileName = 'knowledge_point_progress.json';
  static const schemaVersion = 1;

  final JsonFileStore<Map<String, KnowledgeProgress>> _store;

  /// 返回 ID → 进度；文件不存在时为空。孤儿进度（库中没有的 ID）原样保留。
  @override
  Future<Map<String, KnowledgeProgress>> load() async =>
      await _store.load() ?? const {};

  @override
  Future<void> save(Map<String, KnowledgeProgress> progress) =>
      _store.save(progress);

  @override
  Future<void> clear() => _store.clear();
}
