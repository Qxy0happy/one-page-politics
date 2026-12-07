import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import 'knowledge_point_parser.dart';

/// 内置知识点随 APK 发布；服务只负责读取三份 asset 与记录 seed 修订号。
///
/// 测试通过 [loadAsset] 注入内存文本，不读真实 assets，也不触达插件。
class KnowledgeSeedService {
  KnowledgeSeedService({
    Future<String> Function(String assetKey)? loadAsset,
    SharedPreferences? preferences,
  }) : _loadAsset = loadAsset ?? rootBundle.loadString,
       _prefs = preferences;

  /// 不读内置资源；用于已有测试或关闭 seed 的场景。
  KnowledgeSeedService.none() : _loadAsset = null, _prefs = null;

  /// 本次发布的内容修订号；内置正文变化时递增。
  static const revision = 1;
  static const revisionKey = 'knowledgeSeedRevision';
  static const assetKeys = [
    'assets/knowledge_points/马原.md',
    'assets/knowledge_points/史纲.md',
    'assets/knowledge_points/其他.md',
  ];

  final Future<String> Function(String assetKey)? _loadAsset;
  final SharedPreferences? _prefs;

  int get appliedRevision => _prefs?.getInt(revisionKey) ?? 0;

  /// 仅当内置内容修订号高于已应用版本时才需要重导；降级不回写旧内容。
  bool get needsSeed => _loadAsset != null && appliedRevision < revision;

  Future<List<KnowledgeSourceFile>> loadFiles() async {
    final loadAsset = _loadAsset;
    if (loadAsset == null) return const [];
    final files = <KnowledgeSourceFile>[];
    for (final key in assetKeys) {
      final text = await loadAsset(key);
      files.add(KnowledgeSourceFile(fileName: key.split('/').last, text: text));
    }
    return files;
  }

  Future<void> markApplied() async {
    await _prefs?.setInt(revisionKey, revision);
  }
}
