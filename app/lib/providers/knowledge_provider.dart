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

/// 知识点只读库；与条目 Provider、进度和反射场完全分离。
class KnowledgeProvider extends ChangeNotifier {
  KnowledgeProvider({required this.storage, required this.parser});

  final KnowledgePointStorage storage;
  final KnowledgePointParser parser;

  List<KnowledgePoint> _points = const [];
  KnowledgeSubject? _subjectFilter;
  bool _loading = true;
  String? _error;

  List<KnowledgePoint> get points => _points;
  KnowledgeSubject? get subjectFilter => _subjectFilter;
  bool get loading => _loading;
  String? get error => _error;
  int get totalCount => _points.length;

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

  Future<KnowledgeImportResult> importMarkdown({
    required String fileName,
    required String text,
  }) async {
    final parsed = parser.parse(text, fileName: fileName);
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
