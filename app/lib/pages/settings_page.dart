import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../providers/exam_bank_provider.dart';
import '../providers/knowledge_provider.dart';
import '../providers/update_provider.dart';
import '../widgets/update_dialog.dart';

/// 设置页：统计、清空数据、版本与更新。
class SettingsPage extends StatelessWidget {
  const SettingsPage({
    super.key,
    this.documentsDirectory,
    this.deleteLegacyRecords,
  });

  /// 测试注入；默认真实应用文档目录。
  final Future<Directory> Function()? documentsDirectory;

  /// 测试注入；默认删除遗留的套卷记录文件。
  final Future<void> Function()? deleteLegacyRecords;

  @override
  Widget build(BuildContext context) {
    final knowledge = context.watch<KnowledgeProvider>();
    final examBank = context.watch<ExamBankProvider>();
    final update = context.watch<UpdateProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        children: [
          _statsCard(context, knowledge, examBank),
          const SizedBox(height: 12),
          _dataCard(context, knowledge, examBank),
          const SizedBox(height: 12),
          _updateCard(context, update),
        ],
      ),
    );
  }

  Widget _statsCard(
    BuildContext context,
    KnowledgeProvider knowledge,
    ExamBankProvider examBank,
  ) {
    final theme = Theme.of(context);
    final title = theme.textTheme.titleSmall?.copyWith(
      fontWeight: FontWeight.w700,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('知识点', style: title),
            const SizedBox(height: 4),
            Text(
              '共 ${knowledge.totalCount} · '
              '已读 ${knowledge.totalCount - knowledge.unreadCount} · '
              '标星 ${knowledge.starredCount}',
            ),
            const Divider(height: 24),
            Text('题库', style: title),
            const SizedBox(height: 4),
            Text(
              '共 ${examBank.questions.length} 道 · 已做 ${examBank.doneCount} · '
              '正确率 ${(examBank.accuracy * 100).round()}% · '
              '错题 ${examBank.wrongCount} · 标星 ${examBank.starredCount}',
            ),
            const SizedBox(height: 4),
            Text(
              '覆盖 ${knowledge.points.where((point) => examBank.mappedKpIds.contains(point.id)).length}'
              ' / ${knowledge.totalCount} 个知识点',
            ),
          ],
        ),
      ),
    );
  }

  Widget _dataCard(
    BuildContext context,
    KnowledgeProvider knowledge,
    ExamBankProvider examBank,
  ) {
    return Card(
      child: ListTile(
        leading: const Icon(Icons.delete_forever_outlined),
        title: const Text('清空全部数据'),
        subtitle: const Text('知识点进度与题目进度归零；知识库与题库保留'),
        onTap: () => _clearAll(context, knowledge, examBank),
      ),
    );
  }

  Widget _updateCard(BuildContext context, UpdateProvider update) {
    final available = update.available;
    final checking = update.phase == UpdatePhase.checking;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.system_update_alt),
            title: const Text('版本与更新'),
            subtitle: Text('当前 ${update.currentVersionLabel}'),
            trailing: checking
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : TextButton(
                    onPressed: () => _checkUpdate(context, update),
                    child: const Text('检查更新'),
                  ),
          ),
          if (available != null) ...[
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.new_releases_outlined),
              title: Text('新版本 v${available.versionName}'),
              subtitle: Text(
                '${available.sizeLabel} · ${_updateDate(available.publishedAt)}',
              ),
              trailing: FilledButton(
                onPressed: () => showUpdateDialog(context),
                child: const Text('查看'),
              ),
            ),
          ],
          const Divider(height: 1),
          SwitchListTile(
            value: update.checkOnLaunch,
            onChanged: update.setCheckOnLaunch,
            title: const Text('启动时检查更新'),
            subtitle: const Text('最多每 24 小时请求一次清单；失败不影响使用'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.open_in_new),
            title: const Text('在浏览器中打开 Releases'),
            onTap: update.openReleasesPage,
          ),
        ],
      ),
    );
  }

  Future<void> _checkUpdate(BuildContext context, UpdateProvider update) async {
    await update.check();
    if (!context.mounted) return;
    if (update.available != null) {
      await showUpdateDialog(context);
      return;
    }
    if (update.phase == UpdatePhase.error) {
      _snack(context, update.message ?? '检查更新失败');
    } else {
      _snack(context, '已是最新版本');
    }
  }

  Future<void> _clearAll(
    BuildContext context,
    KnowledgeProvider knowledge,
    ExamBankProvider examBank,
  ) async {
    final first = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空全部数据？'),
        content: const Text('知识点进度、标星、阅读次数与题目进度都会归零；知识库与题库保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('继续'),
          ),
        ],
      ),
    );
    if (first != true || !context.mounted) return;

    final second = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('再次确认'),
        content: const Text('此操作不可撤销；内置知识库与题库会保留。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (second != true) return;

    try {
      await knowledge.clearProgress();
      await examBank.clearProgress();
      await _deleteLegacyRecords();
    } catch (error) {
      if (context.mounted) _snack(context, '清空失败：$error');
      return;
    }
    if (!context.mounted) return;
    final error = knowledge.progressError ?? examBank.progressError;
    _snack(context, error ?? '已清空；知识库与题库保留');
  }

  Future<void> _deleteLegacyRecords() async {
    final injected = deleteLegacyRecords;
    if (injected != null) {
      await injected();
      return;
    }
    final directory =
        await (documentsDirectory ?? getApplicationDocumentsDirectory)();
    for (final name in const [
      'exam_records.json',
      'exam_records.json.bak',
      'exam_records.json.tmp',
    ]) {
      final file = File('${directory.path}/$name');
      if (await file.exists()) await file.delete();
    }
  }

  void _snack(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _updateDate(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }
}
