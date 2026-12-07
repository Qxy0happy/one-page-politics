import 'package:flutter/foundation.dart';

import '../models/knowledge_point.dart';
import '../models/knowledge_progress.dart';
import '../services/knowledge_point_parser.dart';
import '../services/knowledge_point_storage.dart';
import '../services/knowledge_progress_storage.dart';
import '../services/knowledge_seed_service.dart';

/// 列表的阅读状态筛选；与科目筛选、搜索可叠加。
enum KnowledgeFilter { all, unread, starred }

extension KnowledgeFilterX on KnowledgeFilter {
  String get label => switch (this) {
    KnowledgeFilter.all => '全部',
    KnowledgeFilter.unread => '未读',
    KnowledgeFilter.starred => '标星',
  };
}

class KnowledgeImportResult {
  const KnowledgeImportResult({
    required this.added,
    required this.updated,
    this.missing = 0,
    required this.errors,
  });

  final int added;
  final int updated;
  final int missing;
  final List<KnowledgeParseError> errors;

  bool get isValid => errors.isEmpty;
}

/// 一次导入的预览结果；应用前不写库。
class KnowledgeImportPlan {
  const KnowledgeImportPlan({
    required this.points,
    required this.envelopes,
    required this.addedIds,
    required this.updatedIds,
    required this.missingIds,
    required this.errors,
  });

  final List<KnowledgePoint> points;
  final List<KnowledgeEnvelope> envelopes;
  final List<String> addedIds;
  final List<String> updatedIds;
  final List<String> missingIds;
  final List<KnowledgeParseError> errors;

  bool get isValid => errors.isEmpty;
  int get added => addedIds.length;
  int get updated => updatedIds.length;
  int get missing => missingIds.length;
  bool get isEmpty => points.isEmpty && missingIds.isEmpty;
}

class KnowledgeSearchHit {
  const KnowledgeSearchHit({
    required this.point,
    required this.snippet,
    this.subPointId,
  });

  final KnowledgePoint point;
  final String? subPointId;
  final String snippet;
}

/// 知识点只读库；与条目 Provider、进度和反射场完全分离。
class KnowledgeProvider extends ChangeNotifier {
  KnowledgeProvider({
    required this.storage,
    required this.parser,
    required this.progressStorage,
    required this.seedService,
  });

  final KnowledgePointStorage storage;
  final KnowledgePointParser parser;
  final KnowledgeProgressStorage progressStorage;
  final KnowledgeSeedService seedService;

  List<KnowledgePoint> _points = const [];
  Map<String, KnowledgeProgress> _progress = const {};
  KnowledgeSubject? _subjectFilter;
  KnowledgeFilter _filter = KnowledgeFilter.all;
  String _query = '';
  bool _loading = true;
  String? _error;
  String? _seedError;
  String? _progressError;
  Future<void>? _progressWrite;

  List<KnowledgePoint> get points => _points;
  KnowledgeSubject? get subjectFilter => _subjectFilter;
  KnowledgeFilter get filter => _filter;
  String get query => _query;
  bool get loading => _loading;
  String? get error => _error;

  /// 内置知识点读取或解析失败的信息；已存库不受影响。
  String? get seedError => _seedError;

  /// 最近一次进度写入失败的信息；下一次写入成功后清空。
  String? get progressError => _progressError;
  int get totalCount => _points.length;
  int get totalSubPointCount =>
      _points.fold(0, (sum, point) => sum + point.subPoints.length);
  int get unreadCount => _points.where((point) => !isRead(point.id)).length;
  int get starredCount => _points.where((point) => isStarred(point.id)).length;

  KnowledgeProgress progressFor(String id) =>
      _progress[id] ?? KnowledgeProgress(id: id);

  bool isRead(String id) => progressFor(id).isRead;

  bool isStarred(String id) => progressFor(id).isStarred;

  List<KnowledgePoint> get filteredPoints {
    final subject = _subjectFilter;
    if (subject == null && _filter == KnowledgeFilter.all) return _points;
    return _points
        .where((point) {
          if (subject != null && point.subject != subject) return false;
          return switch (_filter) {
            KnowledgeFilter.all => true,
            KnowledgeFilter.unread => !isRead(point.id),
            KnowledgeFilter.starred => isStarred(point.id),
          };
        })
        .toList(growable: false);
  }

  Map<KnowledgeSubject, int> get subjectCounts {
    final counts = <KnowledgeSubject, int>{};
    for (final point in _points) {
      counts.update(point.subject, (value) => value + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  KnowledgePoint? pointById(String id) {
    for (final point in _points) {
      if (point.id == id) return point;
    }
    return null;
  }

  /// 在标题、正文与子知识点可见文本中搜索；颜色标签已在模型中剥离。
  List<KnowledgeSearchHit> get searchHits {
    final needle = _query.trim().toLowerCase();
    if (needle.isEmpty) return const [];
    final hits = <KnowledgeSearchHit>[];
    for (final point in filteredPoints) {
      if (point.title.toLowerCase().contains(needle)) {
        hits.add(KnowledgeSearchHit(point: point, snippet: point.title));
        continue;
      }
      String? intro;
      for (final paragraph in point.intro) {
        final text = paragraph.plainText;
        if (text.toLowerCase().contains(needle)) {
          intro = text;
          break;
        }
      }
      if (intro != null) {
        hits.add(KnowledgeSearchHit(point: point, snippet: _snippet(intro)));
        continue;
      }
      String? subPointId;
      String? subSnippet;
      for (final subPoint in point.subPoints) {
        if (subPoint.title.toLowerCase().contains(needle)) {
          subPointId = subPoint.id;
          subSnippet = subPoint.title.isEmpty
              ? subPoint.id
              : '${subPoint.id} · ${subPoint.title}';
          break;
        }
        for (final paragraph in subPoint.body) {
          final text = paragraph.plainText;
          if (text.toLowerCase().contains(needle)) {
            subPointId = subPoint.id;
            subSnippet = text;
            break;
          }
        }
        if (subPointId != null) break;
      }
      if (subPointId != null) {
        hits.add(
          KnowledgeSearchHit(
            point: point,
            subPointId: subPointId,
            snippet: _snippet(subSnippet!),
          ),
        );
      }
    }
    return hits;
  }

  Future<void> load() async {
    _loading = true;
    _error = null;
    _seedError = null;
    _progressError = null;
    notifyListeners();
    var storageFailed = false;
    try {
      final saved = await storage.load();
      _points = _sorted(saved ?? const []);
    } catch (error) {
      _points = const [];
      _error = error.toString();
      storageFailed = true;
    }
    try {
      _progress = await progressStorage.load();
    } catch (_) {
      // 进度文件问题不应挡住只读知识点库；损坏文件已由存储层隔离。
      _progress = const {};
    }
    // 库损坏时不再写入，避免覆盖用户原文件。
    if (!storageFailed) await _seedIfNeeded();
    _loading = false;
    notifyListeners();
  }

  /// 空库或 seed 修订号变化时导入内置知识点；按 ID upsert，不删除用户导入条目。
  Future<void> _seedIfNeeded() async {
    if (_points.isNotEmpty && !seedService.needsSeed) return;
    try {
      final files = await seedService.loadFiles();
      if (files.isEmpty) return;
      final parsed = parser.parseAll(files);
      if (!parsed.isValid) {
        _seedError = '内置知识点解析失败：${parsed.errors.first}';
        return;
      }
      if (parsed.points.isEmpty) return;
      final byId = {for (final point in _points) point.id: point};
      for (final point in parsed.points) {
        byId[point.id] = point;
      }
      final next = _sorted(byId.values.toList());
      await storage.save(next);
      _points = next;
      _error = null;
      await seedService.markApplied();
    } catch (error) {
      _seedError = '内置知识点加载失败：$error';
    }
  }

  /// 打开一次知识点详情：标记已读并累加一次复习次数。
  Future<void> markRead(String id) {
    final current = progressFor(id);
    _progress = {
      ..._progress,
      id: current.copyWith(isRead: true, reviewCount: current.reviewCount + 1),
    };
    notifyListeners();
    return _persistProgress();
  }

  Future<void> toggleStar(String id) {
    final current = progressFor(id);
    _progress = {
      ..._progress,
      id: current.copyWith(isStarred: !current.isStarred),
    };
    notifyListeners();
    return _persistProgress();
  }

  /// 清空已读、标星与复习次数；只删进度文件，保留内置及已导入的知识点。
  Future<void> clearProgress() {
    _progress = const {};
    notifyListeners();
    final previous = _progressWrite;
    final write =
        (previous == null
                ? Future<void>.value()
                : previous.catchError((Object _) {}))
            .then((_) => progressStorage.clear())
            .then<void>(
              (_) {
                if (_progressError == null) return;
                _progressError = null;
                notifyListeners();
              },
              onError: (Object error) {
                _progressError = '进度清空失败：$error';
                notifyListeners();
              },
            );
    _progressWrite = write;
    return write;
  }

  /// 串行写入完整进度快照，避免快速连续操作互相覆盖；失败只暴露错误，不抛出。
  Future<void> _persistProgress() {
    final snapshot = Map<String, KnowledgeProgress>.unmodifiable(_progress);
    final previous = _progressWrite;
    final write =
        (previous == null
                ? Future<void>.value()
                : previous.catchError((Object _) {}))
            .then((_) => progressStorage.save(snapshot))
            .then<void>(
              (_) {
                if (_progressError == null) return;
                _progressError = null;
                notifyListeners();
              },
              onError: (Object error) {
                _progressError = '进度保存失败：$error';
                notifyListeners();
              },
            );
    _progressWrite = write;
    return write;
  }

  void setFilter(KnowledgeFilter filter) {
    if (_filter == filter) return;
    _filter = filter;
    notifyListeners();
  }

  void setSubjectFilter(KnowledgeSubject? subject) {
    if (_subjectFilter == subject) return;
    _subjectFilter = subject;
    notifyListeners();
  }

  void setQuery(String value) {
    if (_query == value) return;
    _query = value;
    notifyListeners();
  }

  /// 解析并计算差异，不写库；缺失只统计导入文件声明范围内的编号。
  KnowledgeImportPlan previewImport(List<KnowledgeSourceFile> files) {
    if (files.isEmpty) {
      return const KnowledgeImportPlan(
        points: [],
        envelopes: [],
        addedIds: [],
        updatedIds: [],
        missingIds: [],
        errors: [],
      );
    }
    final parsed = parser.parseAll(files);
    if (!parsed.isValid) {
      return KnowledgeImportPlan(
        points: const [],
        envelopes: const [],
        addedIds: const [],
        updatedIds: const [],
        missingIds: const [],
        errors: parsed.errors,
      );
    }

    // 空库的首次导入必须是完整知识点库；非空库仍允许按科目增量重导入。
    if (_points.isEmpty) {
      final present = {for (final point in parsed.points) point.subject};
      final missing = [
        for (final subject in KnowledgeSubject.values)
          if (!present.contains(subject)) subject,
      ];
      if (missing.isNotEmpty) {
        final origin = parsed.pointOrigins[parsed.points.first.id];
        return KnowledgeImportPlan(
          points: const [],
          envelopes: parsed.envelopes,
          addedIds: const [],
          updatedIds: const [],
          missingIds: const [],
          errors: [
            KnowledgeParseError(
              fileName: origin?.fileName ?? files.first.fileName,
              line: origin?.line ?? 1,
              message:
                  '首次导入必须覆盖全部科目：缺少 '
                  '${missing.map((subject) => subject.label).join('、')}',
            ),
          ],
        );
      }
    }

    final existingById = {for (final point in _points) point.id: point};
    final errors = <KnowledgeParseError>[];
    for (final point in parsed.points) {
      final existing = existingById[point.id];
      if (existing != null && existing.subject != point.subject) {
        final origin = parsed.pointOrigins[point.id];
        errors.add(
          KnowledgeParseError(
            fileName: origin?.fileName ?? '导入',
            line: origin?.line ?? 1,
            message:
                '知识点编号冲突：${point.id} 已属于 ${existing.subject.label}，'
                '不能导入为 ${point.subject.label}',
          ),
        );
      }
    }
    if (errors.isNotEmpty) {
      return KnowledgeImportPlan(
        points: const [],
        envelopes: parsed.envelopes,
        addedIds: const [],
        updatedIds: const [],
        missingIds: const [],
        errors: errors,
      );
    }

    final parsedIds = {for (final point in parsed.points) point.id};
    final numbersBySubject = <KnowledgeSubject, List<int>>{};
    for (final existing in _points) {
      final number = int.tryParse(existing.id);
      if (number == null) continue;
      numbersBySubject.putIfAbsent(existing.subject, () => []).add(number);
    }
    final minNumberBySubject = <KnowledgeSubject, int>{
      for (final entry in numbersBySubject.entries)
        entry.key: entry.value.reduce((a, b) => a < b ? a : b),
    };
    final addedIds = <String>[];
    final updatedIds = <String>[];
    for (final point in parsed.points) {
      if (existingById.containsKey(point.id)) {
        updatedIds.add(point.id);
      } else {
        addedIds.add(point.id);
      }
    }
    final missingIds = <String>[];
    for (final existing in _points) {
      if (parsedIds.contains(existing.id)) continue;
      final number = int.tryParse(existing.id);
      if (number == null) continue;
      final envelopes = parsed.envelopes.where(
        (envelope) => envelope.subject == existing.subject,
      );
      if (envelopes.isEmpty) continue;
      final numbers = numbersBySubject[existing.subject] ?? const [];
      final minNumber = minNumberBySubject[existing.subject] ?? number;
      final inDeclaredRange = envelopes.any(
        (envelope) => number >= envelope.start && number <= envelope.end,
      );
      // 重导入同一科目的首段时，声明范围收缩会留下范围外的尾部条目；
      // 仅当导入范围与现有条目重叠且从该科目最小号开始，才把这些尾部算作缺失。
      final tailOfLeadingBlock = envelopes.any(
        (envelope) =>
            number >= envelope.start &&
            envelope.start <= minNumber &&
            numbers.any(
              (value) => value >= envelope.start && value <= envelope.end,
            ),
      );
      if (inDeclaredRange || tailOfLeadingBlock) missingIds.add(existing.id);
    }
    missingIds.sort();

    return KnowledgeImportPlan(
      points: parsed.points,
      envelopes: parsed.envelopes,
      addedIds: addedIds,
      updatedIds: updatedIds,
      missingIds: missingIds,
      errors: const [],
    );
  }

  /// 应用预览：先算好完整快照再一次性写入；失败时库保持原样。
  Future<KnowledgeImportResult> applyImport(KnowledgeImportPlan plan) async {
    if (!plan.isValid) {
      return KnowledgeImportResult(added: 0, updated: 0, errors: plan.errors);
    }
    if (plan.isEmpty) {
      return const KnowledgeImportResult(added: 0, updated: 0, errors: []);
    }

    final byId = {for (final point in _points) point.id: point};
    for (final point in plan.points) {
      byId[point.id] = point;
    }
    for (final id in plan.missingIds) {
      byId.remove(id);
    }

    final next = _sorted(byId.values.toList());
    await storage.save(next);
    _points = next;
    _error = null;
    notifyListeners();
    return KnowledgeImportResult(
      added: plan.added,
      updated: plan.updated,
      missing: plan.missing,
      errors: const [],
    );
  }

  Future<KnowledgeImportResult> importMarkdown({
    required String fileName,
    required String text,
  }) {
    return importFiles([KnowledgeSourceFile(fileName: fileName, text: text)]);
  }

  /// 先完整解析全部文件，全部通过后一次性写入；失败时库保持不变。
  Future<KnowledgeImportResult> importFiles(
    List<KnowledgeSourceFile> files,
  ) async {
    final plan = previewImport(files);
    if (!plan.isValid) {
      return KnowledgeImportResult(added: 0, updated: 0, errors: plan.errors);
    }
    return applyImport(plan);
  }

  static String _snippet(String text) {
    final compact = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.length <= 80) return compact;
    return '${compact.substring(0, 80)}…';
  }

  static List<KnowledgePoint> _sorted(Iterable<KnowledgePoint> points) {
    final sorted = points.toList()..sort(KnowledgePoint.compareBySubjectAndId);
    return List.unmodifiable(sorted);
  }
}
