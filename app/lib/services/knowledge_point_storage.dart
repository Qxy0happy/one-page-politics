import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/knowledge_point.dart';
import 'json_file_store.dart';

class KnowledgeStorageException implements Exception {
  KnowledgeStorageException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 知识点独立 JSON；与条目 `knowledge_items.json` 完全分离。
class KnowledgePointStorage {
  KnowledgePointStorage({Future<Directory> Function()? directory})
    : _store = JsonFileStore<List<KnowledgePoint>>(
        fileName: KnowledgePointStorage.fileName,
        schemaVersion: KnowledgePointStorage.schemaVersion,
        directory: directory ?? getApplicationDocumentsDirectory,
        schemaMessage: '知识点数据版本不兼容，请先导出备份',
        schemaException: KnowledgeStorageException.new,
        encode: (points) => {
          'points': points.map((point) => point.toJson()).toList(),
        },
        decode: (json) {
          final raw = json['points'];
          if (raw is! List) throw const FormatException('points 不是列表');
          return raw
              .whereType<Map>()
              .map(
                (point) =>
                    KnowledgePoint.fromJson(Map<String, dynamic>.from(point)),
              )
              .toList(growable: false);
        },
      );

  static const fileName = 'knowledge_points.json';
  static const schemaVersion = 1;

  final JsonFileStore<List<KnowledgePoint>> _store;

  Future<List<KnowledgePoint>?> load() => _store.load();

  Future<void> save(List<KnowledgePoint> points) => _store.save(points);

  Future<void> clear() => _store.clear();
}
