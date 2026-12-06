import 'package:flutter/foundation.dart';

import '../models/knowledge_point.dart';
import '../services/knowledge_point_parser.dart';
import '../services/knowledge_point_storage.dart';

class KnowledgeImportResult {
  const KnowledgeImportResult({
    required this.added,
    required this.updated,
    required this.errors,
  });

  final int added;
  final int updated;
  final List<KnowledgeParseError> errors;

  bool get isValid => errors.isEmpty;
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
  KnowledgeProvider({required this.storage, required this.parser});

  final KnowledgePointStorage storage;
  final KnowledgePointParser parser;

  List<KnowledgePoint> _points = const [];
  KnowledgeSubject? _subjectFilter;
  String _query = '';
  bool _loading = true;
  String? _error;

  List<KnowledgePoint> get points => _points;
  KnowledgeSubject? get subjectFilter => _subjectFilter;
  String get query => _query;
  bool get loading => _loading;
  String? get error => _error;
  int get totalCount => _points.length;
  int get totalSubPointCount =>
      _points.fold(0, (sum, point) => sum + point.subPoints.length);

  List<KnowledgePoint> get filteredPoints {
    final subject = _subjectFilter;
    if (subject == null) return _points;
    return _points
        .where((point) => point.subject == subject)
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
    notifyListeners();
    try {
      final saved = await storage.load();
      _points = _sorted(saved ?? const []);
    } catch (error) {
      _points = const [];
      _error = error.toString();
    }
    _loading = false;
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
    if (files.isEmpty) {
      return const KnowledgeImportResult(added: 0, updated: 0, errors: []);
    }
    final parsed = parser.parseAll(files);
    if (!parsed.isValid) {
      return KnowledgeImportResult(added: 0, updated: 0, errors: parsed.errors);
    }

    final byId = {for (final point in _points) point.id: point};
    var added = 0;
    var updated = 0;
    for (final point in parsed.points) {
      if (byId.containsKey(point.id)) {
        updated++;
      } else {
        added++;
      }
      byId[point.id] = point;
    }

    final next = _sorted(byId.values.toList());
    await storage.save(next);
    _points = next;
    _error = null;
    notifyListeners();
    return KnowledgeImportResult(
      added: added,
      updated: updated,
      errors: const [],
    );
  }

  static String _snippet(String text) {
    final compact = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (compact.length <= 80) return compact;
    return '${compact.substring(0, 80)}…';
  }

  static List<KnowledgePoint> _sorted(Iterable<KnowledgePoint> points) {
    final sorted = points.toList()
      ..sort((a, b) {
        final bySubject = a.subject.index.compareTo(b.subject.index);
        if (bySubject != 0) return bySubject;
        return a.id.compareTo(b.id);
      });
    return List.unmodifiable(sorted);
  }
}
