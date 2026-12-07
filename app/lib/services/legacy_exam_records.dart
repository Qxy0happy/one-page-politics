import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// 删除 v1.3.0 之前遗留的套卷记录文件；不存在的文件静默跳过。
Future<void> deleteLegacyExamRecords({
  Future<Directory> Function()? directory,
}) async {
  final docs = await (directory ?? getApplicationDocumentsDirectory)();
  for (final name in const [
    'exam_records.json',
    'exam_records.json.bak',
    'exam_records.json.tmp',
  ]) {
    final file = File('${docs.path}/$name');
    if (await file.exists()) await file.delete();
  }
}
