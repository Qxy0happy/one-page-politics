import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/knowledge_point.dart';
import '../../providers/knowledge_provider.dart';
import '../../services/knowledge_point_exporter.dart';
import '../../services/knowledge_point_parser.dart';
import '../../theme/app_theme.dart';
import '../../widgets/knowledge_progress_banner.dart';
import '../copy_material_page.dart';
import '../settings_page.dart';
import 'knowledge_detail_page.dart';

typedef KnowledgeFilesPicker = Future<List<KnowledgeSourceFile>?> Function();
typedef KnowledgeExportSaver = Future<String?> Function(
  String fileName,
  String text,
);

class KnowledgeListPage extends StatelessWidget {
  const KnowledgeListPage({super.key, this.pickFiles, this.saveExport});

  final KnowledgeFilesPicker? pickFiles;
  final KnowledgeExportSaver? saveExport;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('知识点'),
        actions: [
          IconButton(
            key: const Key('knowledgeImportButton'),
            tooltip: '导入知识点',
            onPressed: () => _import(context),
            icon: const Icon(Icons.file_upload_outlined),
          ),
          IconButton(
            key: const Key('knowledgeExportButton'),
            tooltip: '导出知识点',
            onPressed: () => _export(context),
            icon: const Icon(Icons.file_download_outlined),
          ),
          IconButton(
            key: const Key('knowledgeSettingsButton'),
            tooltip: '设置',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const SettingsPage()),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: Consumer<KnowledgeProvider>(
        builder: (context, provider, _) {
          if (provider.loading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (provider.error != null) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(provider.error!, textAlign: TextAlign.center),
              ),
            );
          }
          if (provider.points.isEmpty) {
            return Column(
              children: [
                if (provider.seedError != null)
                  KnowledgeProgressErrorBanner(
                    key: const Key('knowledgeSeedError'),
                    message: provider.seedError!,
                  ),
                const _CopyMaterialEntryCard(),
                Expanded(child: _EmptyState(onImport: () => _import(context))),
              ],
            );
          }
          return Column(
            children: [
              if (provider.seedError != null)
                KnowledgeProgressErrorBanner(
                  key: const Key('knowledgeSeedError'),
                  message: provider.seedError!,
                ),
              const _CopyMaterialEntryCard(),
              _IndexPanel(provider: provider),
              _SearchPanel(provider: provider),
              _StatusFilterBar(provider: provider),
              _FilterBar(provider: provider),
              if (provider.progressError != null)
                KnowledgeProgressErrorBanner(
                  key: const Key('knowledgeProgressError'),
                  message: provider.progressError!,
                ),
              Expanded(child: _ResultList(provider: provider)),
            ],
          );
        },
      ),
    );
  }

  Future<void> _import(BuildContext context) async {
    final provider = context.read<KnowledgeProvider>();
    try {
      final picked = await (pickFiles ?? _pickMarkdownFiles)();
      if (picked == null || picked.isEmpty || !context.mounted) return;

      final plan = provider.previewImport(picked);
      if (!plan.isValid) {
        await _showImportErrors(context, plan);
        return;
      }

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('导入预览'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('新增 ${plan.added} 条'),
              Text('更新 ${plan.updated} 条'),
              Text('缺失 ${plan.missing} 条'),
              if (plan.missing > 0) ...[
                const SizedBox(height: 8),
                const Text('缺失条目不再显示，已读、标星与复习次数保留。'),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('开始导入'),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;

      final result = await provider.applyImport(plan);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '导入完成：新增 ${result.added}，更新 ${result.updated}，'
            '缺失 ${result.missing}',
          ),
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('导入失败：$error')));
    }
  }

  Future<void> _showImportErrors(
    BuildContext context,
    KnowledgeImportPlan plan,
  ) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('导入失败'),
        content: SingleChildScrollView(
          child: Text(plan.errors.map((error) => error.toString()).join('\n')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('知道了'),
          ),
        ],
      ),
    );
  }

  Future<void> _export(BuildContext context) async {
    final provider = context.read<KnowledgeProvider>();
    if (provider.points.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('没有可导出的知识点')));
      return;
    }
    try {
      final markdown = KnowledgePointExporter().export(provider.points);
      final date = DateTime.now().toIso8601String().substring(0, 10);
      final uri = await (saveExport ?? _saveMarkdown)(
        'knowledge_points_$date.md',
        markdown,
      );
      if (uri != null && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('已导出：$uri')));
      }
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('导出失败：$error')));
    }
  }

  static Future<String?> _saveMarkdown(String fileName, String text) async {
    final uri = await FilePicker.saveFile(
      dialogTitle: '导出知识点库',
      fileName: fileName,
      mimeType: 'text/markdown',
      bytes: Uint8List.fromList(utf8.encode(text)),
    );
    return uri?.toString();
  }

  static Future<List<KnowledgeSourceFile>?> _pickMarkdownFiles() async {
    // file_picker 13 的 pickFiles 本身就是多选；单选一个文件同样返回单元素列表。
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['md'],
      dialogTitle: '选择知识点 .md（可多选）',
    );
    if (files.isEmpty) return null;
    final sources = <KnowledgeSourceFile>[];
    for (final file in files) {
      try {
        final bytes = await file.readAsBytes();
        sources.add(
          KnowledgeSourceFile(
            fileName: file.name,
            text: utf8.decode(bytes, allowMalformed: true),
          ),
        );
      } catch (error) {
        throw StateError('无法读取 ${file.name}：$error');
      }
    }
    return sources;
  }
}

class _CopyMaterialEntryCard extends StatelessWidget {
  const _CopyMaterialEntryCard();

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.muted(Theme.of(context).brightness);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        child: ListTile(
          key: const Key('copyMaterialEntry'),
          leading: const Icon(Icons.edit_note, color: AppColors.amber),
          title: const Text('抄材料技巧'),
          subtitle: Text(
            '2026 真题样例 · 粘贴材料 · 四不抄与降重',
            style: TextStyle(color: muted),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const CopyMaterialPage()),
          ),
        ),
      ),
    );
  }
}

class _IndexPanel extends StatelessWidget {
  const _IndexPanel({required this.provider});

  final KnowledgeProvider provider;

  @override
  Widget build(BuildContext context) {
    final counts = provider.subjectCounts;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Card(
        key: const Key('knowledgeIndex'),
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _IndexStat(
                      label: '知识点',
                      value: provider.totalCount,
                      valueKey: const Key('knowledgeIndexPointsValue'),
                    ),
                  ),
                  Expanded(
                    child: _IndexStat(
                      label: '子知识点',
                      value: provider.totalSubPointCount,
                      valueKey: const Key('knowledgeIndexSubPointsValue'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final subject in KnowledgeSubject.values)
                    Expanded(
                      child: _IndexStat(
                        label: subject.label,
                        value: counts[subject] ?? 0,
                        valueKey: Key('knowledgeSubjectCount-${subject.name}'),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IndexStat extends StatelessWidget {
  const _IndexStat({
    required this.label,
    required this.value,
    required this.valueKey,
  });

  final String label;
  final int value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = AppColors.muted(Theme.of(context).brightness);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '$value',
          key: valueKey,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(label, style: TextStyle(fontSize: 12, color: muted)),
      ],
    );
  }
}

class _SearchPanel extends StatefulWidget {
  const _SearchPanel({required this.provider});

  final KnowledgeProvider provider;

  @override
  State<_SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<_SearchPanel> {
  final _jump = TextEditingController();

  @override
  void dispose() {
    _jump.dispose();
    super.dispose();
  }

  void _jumpTo(BuildContext context) {
    final raw = _jump.text.trim();
    if (!RegExp(r'^\d{3}$').hasMatch(raw)) {
      _feedback(context, '请输入 3 位知识点编号，如 001');
      return;
    }
    final point = widget.provider.pointById(raw);
    if (point == null) {
      _feedback(context, '没有编号为 $raw 的知识点');
      return;
    }
    _jump.clear();
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => KnowledgeDetailPage(point: point),
      ),
    );
  }

  void _feedback(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Column(
        children: [
          TextField(
            key: const Key('knowledgeSearchField'),
            decoration: InputDecoration(
              isDense: true,
              prefixIcon: const Icon(Icons.search),
              hintText: '搜索标题、正文或子知识点',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: widget.provider.setQuery,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  key: const Key('knowledgeJumpField'),
                  controller: _jump,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    isDense: true,
                    hintText: '输入编号跳转，如 001',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onSubmitted: (_) => _jumpTo(context),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                key: const Key('knowledgeJumpButton'),
                tooltip: '跳转到知识点',
                onPressed: () => _jumpTo(context),
                icon: const Icon(Icons.arrow_forward),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ResultList extends StatelessWidget {
  const _ResultList({required this.provider});

  final KnowledgeProvider provider;

  @override
  Widget build(BuildContext context) {
    if (provider.query.trim().isNotEmpty) {
      final hits = provider.searchHits;
      if (hits.isEmpty) {
        return const Center(child: Text('没有匹配的知识点'));
      }
      return ListView.builder(
        padding: const EdgeInsets.only(bottom: 16),
        itemCount: hits.length,
        itemBuilder: (context, index) {
          final hit = hits[index];
          return _SearchHitTile(
            hit: hit,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (context) => KnowledgeDetailPage(
                  point: hit.point,
                  highlightSubPointId: hit.subPointId,
                ),
              ),
            ),
          );
        },
      );
    }

    final points = provider.filteredPoints;
    if (points.isEmpty) {
      return const Center(child: Text('没有符合筛选的知识点'));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 16),
      itemCount: points.length,
      itemBuilder: (context, index) => _PointTile(point: points[index]),
    );
  }
}

class _StatusFilterBar extends StatelessWidget {
  const _StatusFilterBar({required this.provider});

  final KnowledgeProvider provider;

  @override
  Widget build(BuildContext context) {
    final counts = {
      KnowledgeFilter.all: provider.totalCount,
      KnowledgeFilter.unread: provider.unreadCount,
      KnowledgeFilter.starred: provider.starredCount,
    };
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        children: [
          for (final filter in KnowledgeFilter.values) ...[
            if (filter.index > 0) const SizedBox(width: 8),
            ChoiceChip(
              key: Key('knowledgeFilter-${filter.name}'),
              label: Text('${filter.label} ${counts[filter]}'),
              selected: provider.filter == filter,
              onSelected: (_) => provider.setFilter(filter),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({required this.provider});

  final KnowledgeProvider provider;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('knowledgeSubject-all'),
            label: const Text('全部科目'),
            selected: provider.subjectFilter == null,
            onSelected: (_) => provider.setSubjectFilter(null),
          ),
          for (final subject in KnowledgeSubject.values) ...[
            const SizedBox(width: 8),
            ChoiceChip(
              key: Key('knowledgeSubject-${subject.name}'),
              label: Text(subject.label),
              selected: provider.subjectFilter == subject,
              onSelected: (_) => provider.setSubjectFilter(subject),
            ),
          ],
        ],
      ),
    );
  }
}

class _PointTile extends StatelessWidget {
  const _PointTile({required this.point});

  final KnowledgePoint point;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final provider = context.watch<KnowledgeProvider>();
    final starred = provider.isStarred(point.id);
    final parts = [point.subject.label, point.pageLabel];
    if (point.subPoints.isNotEmpty) {
      parts.add('子知识点 ${point.subPoints.length}');
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        key: Key('knowledgePoint-${point.id}'),
        title: Text(point.displayTitle),
        subtitle: Text(
          parts.join(' · '),
          style: TextStyle(color: AppColors.muted(brightness)),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              key: Key('knowledgeStar-${point.id}'),
              tooltip: starred ? '取消标星' : '标星',
              onPressed: () => unawaited(provider.toggleStar(point.id)),
              icon: Icon(
                starred ? Icons.star : Icons.star_border,
                color: starred ? AppColors.amber : null,
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => KnowledgeDetailPage(point: point),
          ),
        ),
      ),
    );
  }
}

class _SearchHitTile extends StatelessWidget {
  const _SearchHitTile({required this.hit, required this.onTap});

  final KnowledgeSearchHit hit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.muted(brightness);
    final subPointId = hit.subPointId;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: ListTile(
        key: Key('knowledgeHit-${hit.point.id}'),
        title: Text(hit.point.displayTitle),
        subtitle: Text(
          subPointId == null ? hit.snippet : '$subPointId · ${hit.snippet}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: muted),
        ),
        trailing: subPointId == null
            ? const Icon(Icons.chevron_right)
            : const Icon(Icons.subdirectory_arrow_right),
        onTap: onTap,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onImport});

  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final muted = AppColors.muted(brightness);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.library_books_outlined, size: 56, color: muted),
            const SizedBox(height: 12),
            Text(
              '还没有知识点',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              '从本机导入知识点审阅稿 .md，可一次选择多份，颜色按原稿显示。',
              textAlign: TextAlign.center,
              style: TextStyle(color: muted),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              key: const Key('knowledgeImportEmpty'),
              onPressed: onImport,
              icon: const Icon(Icons.file_upload_outlined),
              label: const Text('导入知识点'),
            ),
          ],
        ),
      ),
    );
  }
}
