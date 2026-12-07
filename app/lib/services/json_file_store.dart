import 'dart:convert';
import 'dart:io';

/// 原子写入 JSON 的通用存储：`.tmp` → 旧文件改 `.bak` → 重命名。
///
/// 主文件缺失或损坏时尝试 `.bak`；无法解析的文件隔离为
/// `.corrupt-<epochMs>`，不覆盖原数据。版本号不兼容时抛出调用方指定的异常。
class JsonFileStore<T> {
  JsonFileStore({
    required this.fileName,
    required this.schemaVersion,
    required this.directory,
    required this.encode,
    required this.decode,
    required this.schemaMessage,
    required this.schemaException,
  });

  static const _encoder = JsonEncoder.withIndent('  ');

  final String fileName;
  final int schemaVersion;
  final Future<Directory> Function() directory;
  final Map<String, dynamic> Function(T value) encode;
  final T Function(Map<String, dynamic> json) decode;
  final String schemaMessage;
  final Exception Function(String message) schemaException;

  /// 返回主文件或备份中的内容；都不存在或都损坏时返回 null。
  Future<T?> load() async {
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

  Future<void> save(T value) async {
    final file = await _file();
    final temp = File('${file.path}.tmp');
    final backup = File('${file.path}.bak');
    await temp.writeAsString(
      _encoder.convert({'schemaVersion': schemaVersion, ...encode(value)}),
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

  Future<T?> _read(File file) async {
    if (!await file.exists()) return null;
    Object? decoded;
    try {
      decoded = jsonDecode(await file.readAsString());
    } catch (_) {
      await _quarantine(file);
      return null;
    }
    if (decoded is! Map<String, dynamic>) {
      await _quarantine(file);
      return null;
    }
    if (decoded['schemaVersion'] != schemaVersion) {
      throw schemaException(schemaMessage);
    }
    try {
      return decode(decoded);
    } catch (_) {
      await _quarantine(file);
      return null;
    }
  }

  Future<File> _file({String? name}) async {
    final dir = await directory();
    await dir.create(recursive: true);
    return File('${dir.path}/${name ?? fileName}');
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
