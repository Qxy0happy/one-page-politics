import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/exam_record.dart';
import '../providers/knowledge_provider.dart';
import '../providers/update_provider.dart';
import '../providers/war_room_provider.dart';
import '../services/study_timer.dart';
import '../theme/app_theme.dart';
import '../widgets/exam_record_dialog.dart';
import '../widgets/score_line_chart.dart';
import '../widgets/update_dialog.dart';

class Tab4WarRoomPage extends StatefulWidget {
  const Tab4WarRoomPage({super.key});

  @override
  State<Tab4WarRoomPage> createState() => _Tab4WarRoomPageState();
}

class _Tab4WarRoomPageState extends State<Tab4WarRoomPage> {
  @override
  Widget build(BuildContext context) {
    final war = context.watch<WarRoomProvider>();
    final knowledge = context.watch<KnowledgeProvider>();
    final update = context.watch<UpdateProvider>();
    final theme = Theme.of(context);

    if (war.loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          children: [
            Text('作战室', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 4),
            Text(
              '节奏、真题与数据管理。计时按墙钟走，切到后台也会继续。',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _timerCard(theme, war, war.methodTimer)),
                const SizedBox(width: 10),
                Expanded(child: _timerCard(theme, war, war.sheetTimer)),
              ],
            ),
            const SizedBox(height: 10),
            _passCard(theme, war),
            const SizedBox(height: 18),
            _examHeader(theme, war),
            const SizedBox(height: 8),
            if (war.records.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    '还没有真题记录。先记一套卷，折线图会按日期画出 35/40 参考线。',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              )
            else ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
                  child: ScoreLineChart(records: war.chartRecords),
                ),
              ),
              const SizedBox(height: 8),
              for (final record in war.records) _recordCard(theme, war, record),
            ],
            const SizedBox(height: 18),
            _dataSection(theme, knowledge, war),
            const SizedBox(height: 12),
            _updateSection(theme, update),
          ],
        ),
      ),
    );
  }

  Widget _timerCard(ThemeData theme, WarRoomProvider war, StudyTimer timer) {
    final progress = timer.duration.inMilliseconds == 0
        ? 0.0
        : (1 - timer.remaining.inMilliseconds / timer.duration.inMilliseconds)
              .clamp(0.0, 1.0);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              timer.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            FittedBox(
              child: Text(
                timer.formatted,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 6),
            LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              borderRadius: BorderRadius.circular(99),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filledTonal(
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    if (timer.isRunning) {
                      war.pauseTimer(timer);
                    } else {
                      war.startTimer(timer);
                    }
                  },
                  icon: Icon(
                    timer.isRunning ? Icons.pause : Icons.play_arrow,
                    size: 20,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => war.resetTimer(timer),
                  icon: const Icon(Icons.refresh, size: 20),
                ),
              ],
            ),
            if (timer.isCompleted)
              Text(
                '今日政治时间已够，请把精力留给数学/英语/专业课。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.red,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _passCard(ThemeData theme, WarRoomProvider war) {
    final last = war.lastPass;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('学习遍数', style: theme.textTheme.bodySmall),
                Text(
                  '${war.passCount}',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: AppColors.amber,
                  ),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                last == null ? '还没有打卡记录' : '上次：${_date(last)}',
                style: theme.textTheme.bodySmall,
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: war.addPass,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('+1 记一遍'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _examHeader(ThemeData theme, WarRoomProvider war) {
    return Row(
      children: [
        Expanded(child: Text('真题 / 模拟卷', style: theme.textTheme.titleLarge)),
        FilledButton.tonalIcon(
          onPressed: () => _addRecord(war),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('记一套卷'),
        ),
      ],
    );
  }

  Widget _recordCard(ThemeData theme, WarRoomProvider war, ExamRecord record) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(record.title),
        subtitle: Text(
          '${_date(record.date)} · 单选 ${record.singleCorrect}/16 · '
          '多选 ${record.multiCorrect}/17',
        ),
        leading: CircleAvatar(
          backgroundColor: record.totalScore >= 40
              ? AppColors.greenSoft
              : record.totalScore >= 35
              ? AppColors.amberSoft
              : AppColors.redSoft,
          child: Text(
            '${record.totalScore}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: record.totalScore >= 40
                  ? AppColors.green
                  : record.totalScore >= 35
                  ? AppColors.amber
                  : AppColors.red,
            ),
          ),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') {
              _editRecord(war, record);
            } else if (value == 'delete') {
              _deleteRecord(war, record);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('编辑')),
            PopupMenuItem(value: 'delete', child: Text('删除')),
          ],
        ),
      ),
    );
  }

  Widget _dataSection(
    ThemeData theme,
    KnowledgeProvider knowledge,
    WarRoomProvider war,
  ) {
    final readCount = knowledge.totalCount - knowledge.unreadCount;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.school_outlined),
            title: const Text('知识点统计'),
            subtitle: Text(
              '共 ${knowledge.totalCount} 个 · 已读 $readCount · '
              '标星 ${knowledge.starredCount} · 真题 ${war.records.length} 套',
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.delete_forever_outlined),
            title: const Text('清空全部数据'),
            subtitle: const Text('知识点进度、真题记录、计时器与学习遍数归零；知识库保留'),
            onTap: () => _clearAll(knowledge, war),
          ),
        ],
      ),
    );
  }

  Widget _updateSection(ThemeData theme, UpdateProvider update) {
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
                    onPressed: () => _checkUpdate(update),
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

  String _updateDate(DateTime value) {
    final local = value.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '${local.year}-$month-$day';
  }

  Future<void> _checkUpdate(UpdateProvider update) async {
    await update.check();
    if (!mounted) return;
    if (update.available != null) {
      await showUpdateDialog(context);
      return;
    }
    if (update.phase == UpdatePhase.error) {
      _snack(update.message ?? '检查更新失败');
    } else {
      _snack('已是最新版本');
    }
  }

  Future<void> _addRecord(WarRoomProvider war) async {
    final record = await showExamRecordDialog(context);
    if (record == null) return;
    await war.addRecord(record);
    if (mounted) _snack('已保存');
  }

  Future<void> _editRecord(WarRoomProvider war, ExamRecord record) async {
    final updated = await showExamRecordDialog(context, existing: record);
    if (updated == null) return;
    await war.addRecord(updated);
    if (mounted) _snack('已更新');
  }

  Future<void> _deleteRecord(WarRoomProvider war, ExamRecord record) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('删除这条记录？'),
        content: Text('${record.title} · ${record.totalScore} 分'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await war.deleteRecord(record.id);
    if (mounted) _snack('已删除');
  }

  Future<void> _clearAll(
    KnowledgeProvider knowledge,
    WarRoomProvider war,
  ) async {
    final first = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('清空全部数据？'),
        content: const Text('知识点进度、标星、复习次数、真题记录、计时器与学习遍数都会归零。'),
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
    if (first != true || !mounted) return;
    final second = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('再次确认'),
        content: const Text('此操作不可撤销；内置知识库会保留。'),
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
      await war.clearAll();
      if (!mounted) return;
      _snack(knowledge.progressError ?? '已清空；知识库保留，进度归零');
    } catch (error) {
      if (mounted) _snack('清空失败：$error');
    }
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _date(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
