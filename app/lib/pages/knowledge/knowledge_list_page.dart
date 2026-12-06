import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/knowledge_point.dart';
import '../../providers/knowledge_provider.dart';
import '../../theme/app_theme.dart';
import 'knowledge_detail_page.dart';

class KnowledgeImportFile {
  const KnowledgeImportFile({required this.name, required this.content});

  final String name;
  final String content;
}

typedef KnowledgeFilePicker = Future<KnowledgeImportFile?> Function();

class KnowledgeListPage extends StatelessWidget {
  const KnowledgeListPage({super.key, this.pickFile});

  final KnowledgeFilePicker? pickFile;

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
            return _EmptyState(onImport: () => _import(context));
          }
          final points = provider.filteredPoints;
          return Column(
            children: [
              _FilterBar(provider: provider),
              Expanded(
                child: points.isEmpty
                    ? const Center(child: Text('没有该科目的知识点'))
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 16),
                        itemCount: points.length,
                        itemBuilder: (context, index) =>
                            _PointTile(point: points[index]),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _import(BuildContext context) async {
    final provider = context.read<KnowledgeProvider>();
    try {
      final picked = await (pickFile ?? _pickMarkdownFile)();
      if (picked == null || !context.mounted) return;
      final result = await provider.importMarkdown(
        fileName: picked.name,
        text: picked.content,
      );
      if (!context.mounted) return;
      if (!result.isValid) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('导入失败'),
            content: SingleChildScrollView(
              child: Text(
                result.errors.map((error) => error.toString()).join('\n'),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('知道了'),
              ),
            ],
          ),
        );
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('导入完成：新增 ${result.added}，更新 ${result.updated}')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('导入失败：$error')));
    }
  }

  static Future<KnowledgeImportFile?> _pickMarkdownFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['md'],
      dialogTitle: '选择知识点 .md',
    );
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    return KnowledgeImportFile(
      name: file.name,
      content: utf8.decode(bytes, allowMalformed: true),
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
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          ChoiceChip(
            key: const Key('knowledgeSubject-all'),
            label: const Text('全部'),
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
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (context) => KnowledgeDetailPage(point: point),
          ),
        ),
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
              '从本机导入知识点审阅稿 .md，颜色按原稿显示。',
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
