import 'package:flutter/foundation.dart';

/// 进度文件的窄 interface；知识点进度与题目进度各自实现自己的 JSON 与 schema。
abstract interface class ProgressStorage<T> {
  Future<Map<String, T>> load();

  Future<void> save(Map<String, T> progress);

  Future<void> clear();
}

/// 把 `ID → 进度` 快照串行落盘的 module。
///
/// 拥有当前快照、串行写入队列、清空排队、错误状态与快照隔离；不关心领域字段，
/// 只把完整快照交给 [ProgressStorage] adapter。
class ProgressPersistence<T> extends ChangeNotifier {
  ProgressPersistence({
    required ProgressStorage<T> storage,
    required T Function(String id) empty,
    required String label,
    bool reportLoadError = true,
  }) : _storage = storage, // ignore: prefer_initializing_formals
       _empty = empty, // ignore: prefer_initializing_formals
       _label = label, // ignore: prefer_initializing_formals
       // ignore: prefer_initializing_formals
       _reportLoadError = reportLoadError;

  final ProgressStorage<T> _storage;
  final T Function(String id) _empty;
  final String _label;
  final bool _reportLoadError;

  Map<String, T> _values = <String, T>{};
  String? _error;
  Future<void>? _write;
  var _disposed = false;

  T valueFor(String id) => _values[id] ?? _empty(id);

  String? get error => _error;

  Future<void> load() async {
    if (_disposed) return;
    try {
      final loaded = await _storage.load();
      if (_disposed) return;
      _values = Map<String, T>.unmodifiable(loaded);
      _error = null;
    } catch (error) {
      if (_disposed) return;
      _values = <String, T>{};
      _error = _reportLoadError ? '$_label读取失败：$error' : null;
    }
    _notify();
  }

  Future<void> put(String id, T value) {
    if (_disposed) return Future<void>.value();
    final next = Map<String, T>.unmodifiable({..._values, id: value});
    _values = next;
    _notify();
    return _enqueue(() => _storage.save(next), '$_label保存失败');
  }

  Future<void> clear() {
    if (_disposed) return Future<void>.value();
    _values = <String, T>{};
    _notify();
    return _enqueue(_storage.clear, '$_label清空失败');
  }

  Future<void> _enqueue(Future<void> Function() action, String failure) {
    final previous = _write;
    final next = _runQueued(previous, action, failure);
    _write = next;
    return next;
  }

  Future<void> _runQueued(
    Future<void>? previous,
    Future<void> Function() action,
    String failure,
  ) async {
    if (previous != null) {
      try {
        await previous;
      } catch (_) {
        // 上一项失败已记录；当前项仍按调用顺序执行。
      }
    }
    try {
      await action();
      if (_disposed || _error == null) return;
      _error = null;
      _notify();
    } catch (error) {
      if (_disposed) return;
      _error = '$failure：$error';
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    super.dispose();
  }
}
