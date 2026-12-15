import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../models/exam_question.dart';
import '../../models/knowledge_point.dart';
import '../../providers/exam_bank_provider.dart';
import '../../providers/knowledge_provider.dart';
import '../../services/knowledge_tts.dart';
import '../../theme/app_theme.dart';
import '../../widgets/knowledge_progress_banner.dart';
import '../../widgets/tts_sheet.dart';
import '../exam/exam_question_page.dart';

class KnowledgeDetailPage extends StatefulWidget {
  const KnowledgeDetailPage({
    super.key,
    required this.point,
    this.highlightSubPointId,
  });

  final KnowledgePoint point;
  final String? highlightSubPointId;

  @override
  State<KnowledgeDetailPage> createState() => _KnowledgeDetailPageState();
}

class _KnowledgeDetailPageState extends State<KnowledgeDetailPage> {
  final Map<String, GlobalKey> _highlightKeys = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<KnowledgeProvider>().markRead(widget.point.id));
    });
    final subPointId = widget.highlightSubPointId;
    if (subPointId == null) return;
    final key = GlobalKey();
    _highlightKeys[subPointId] = key;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = key.currentContext;
      if (context == null) return;
      Scrollable.ensureVisible(
        context,
        alignment: 0.08,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
      );
    });
  }

  void _openTts() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TtsSheet(items: [knowledgeTtsEntry(widget.point)]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final point = widget.point;
    final brightness = Theme.of(context).brightness;
    final theme = Theme.of(context);
    final muted = AppColors.muted(brightness);
    final provider = context.watch<KnowledgeProvider>();
    final progress = provider.progressFor(point.id);
    final starred = progress.isStarred;
    final examBank = context.watch<ExamBankProvider>();
    final related = examBank.questionsForPoint(point.id);

    return Scaffold(
      appBar: AppBar(
        title: Text('知识点 ${point.id}'),
        actions: [
          IconButton(
            key: const Key('knowledgeDetailTts'),
            tooltip: '朗读',
            onPressed: _openTts,
            icon: const Icon(Icons.headphones_outlined),
          ),
          IconButton(
            key: const Key('knowledgeDetailStar'),
            tooltip: starred ? '取消标星' : '标星',
            onPressed: () => unawaited(provider.toggleStar(point.id)),
            icon: Icon(
              starred ? Icons.star : Icons.star_border,
              color: starred ? AppColors.amber : null,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (provider.progressError != null)
              KnowledgeProgressErrorBanner(
                key: const Key('knowledgeDetailProgressError'),
                message: provider.progressError!,
              ),
            Text(
              point.displayTitle,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Tag(text: point.subject.label),
                _Tag(text: point.pageLabel),
                _Tag(text: progress.isRead ? '已读' : '未读'),
                _Tag(text: '复习 ${progress.reviewCount} 次'),
                if (point.subPoints.isNotEmpty)
                  _Tag(text: '子知识点 ${point.subPoints.length}'),
              ],
            ),
            if (point.titleNote.isNotEmpty) ...[
              const SizedBox(height: 16),
              _NoteCard(label: '标题说明', text: point.titleNote),
            ],
            if (point.sourceNote.isNotEmpty) ...[
              const SizedBox(height: 12),
              _NoteCard(label: '原稿说明', text: point.sourceNote),
            ],
            const SizedBox(height: 16),
            for (final paragraph in point.intro)
              _paragraph(paragraph, brightness),
            for (final subPoint in point.subPoints) ...[
              const SizedBox(height: 12),
              _subPoint(subPoint, brightness, theme),
            ],
            if (point.intro.isEmpty && point.subPoints.isEmpty)
              Text('（原稿此处无正文）', style: TextStyle(color: muted)),
            if (related.isNotEmpty) ...[
              const SizedBox(height: 24),
              Text(
                '相关真题',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              for (final (index, question) in related.indexed)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(
                      '${question.id} · ${question.subject.label} · '
                      '${question.type.label}',
                    ),
                    subtitle: Text(
                      question.stem,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ExamQuestionPage(
                          questions: related,
                          initialIndex: index,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _subPoint(
    KnowledgeSubPoint subPoint,
    Brightness brightness,
    ThemeData theme,
  ) {
    final highlighted = widget.highlightSubPointId == subPoint.id;
    return Container(
      key: ValueKey('knowledgeSubPoint-${subPoint.id}'),
      padding: highlighted ? const EdgeInsets.all(10) : EdgeInsets.zero,
      decoration: highlighted
          ? BoxDecoration(
              color: AppColors.amber.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            )
          : null,
      child: Column(
        key: highlighted ? _highlightKeys[subPoint.id] : null,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            subPoint.title.isEmpty
                ? subPoint.id
                : '${subPoint.id} · ${subPoint.title}',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final paragraph in subPoint.body)
            _paragraph(paragraph, brightness),
        ],
      ),
    );
  }

  Widget _paragraph(KnowledgeParagraph paragraph, Brightness brightness) {
    if (paragraph.isImage) {
      final muted = AppColors.muted(brightness);
      return Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.card(brightness),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: muted.withValues(alpha: 0.3)),
        ),
        child: Row(
          children: [
            Icon(Icons.image_outlined, size: 18, color: muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(paragraph.plainText, style: TextStyle(color: muted)),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text.rich(
        TextSpan(
          style: TextStyle(
            fontSize: 16,
            height: 1.6,
            color: AppColors.text(brightness),
          ),
          children: [
            for (final span in paragraph.spans)
              TextSpan(
                text: span.text,
                style: span.color == null
                    ? null
                    : TextStyle(color: _spanColor(span.color!, brightness)),
              ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.card(brightness),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          color: AppColors.muted(brightness),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.label, required this.text});

  final String label;
  final String text;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card(brightness),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.muted(brightness),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: TextStyle(color: AppColors.text(brightness), height: 1.5),
          ),
        ],
      ),
    );
  }
}

Color _spanColor(KnowledgeColor color, Brightness brightness) {
  final dark = brightness == Brightness.dark;
  return switch (color) {
    KnowledgeColor.red => dark ? const Color(0xFFF87171) : AppColors.red,
    KnowledgeColor.blue => dark ? const Color(0xFF60A5FA) : AppColors.blue,
    KnowledgeColor.amber => dark ? const Color(0xFFFBBF24) : AppColors.amber,
    KnowledgeColor.purple => dark ? const Color(0xFFC084FC) : AppColors.purple,
    KnowledgeColor.green => dark ? const Color(0xFF4ADE80) : AppColors.green,
    KnowledgeColor.teal => dark ? const Color(0xFF2DD4BF) : AppColors.teal,
  };
}
