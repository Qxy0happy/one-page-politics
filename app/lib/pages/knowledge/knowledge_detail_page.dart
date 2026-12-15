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
    required this.points,
    this.initialIndex = 0,
    this.highlightSubPointId,
  }) : assert(points.length > 0),
       assert(initialIndex >= 0 && initialIndex < points.length);

  final List<KnowledgePoint> points;
  final int initialIndex;
  final String? highlightSubPointId;

  @override
  State<KnowledgeDetailPage> createState() => _KnowledgeDetailPageState();
}

class _KnowledgeDetailPageState extends State<KnowledgeDetailPage> {
  late final PageController _pageController;
  late int _currentIndex;
  final Set<String> _markedRead = {};
  final Map<String, GlobalKey> _highlightKeys = {};

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _markReadOnce(widget.points[widget.initialIndex].id);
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

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _markReadOnce(String id) {
    if (!_markedRead.add(id)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<KnowledgeProvider>().markRead(id));
    });
  }

  void _handlePageChanged(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
    _markReadOnce(widget.points[index].id);
  }

  void _openTts(KnowledgePoint point) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => TtsSheet(items: [knowledgeTtsEntry(point)]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final point = widget.points[_currentIndex];
    final provider = context.watch<KnowledgeProvider>();
    final progress = provider.progressFor(point.id);
    final starred = progress.isStarred;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '知识点 ${point.id} · ${_currentIndex + 1}/${widget.points.length}',
        ),
        actions: [
          IconButton(
            key: const Key('knowledgeDetailTts'),
            tooltip: '朗读',
            onPressed: () => _openTts(point),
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
      body: PageView.builder(
        key: const Key('knowledgeDetailPager'),
        controller: _pageController,
        onPageChanged: _handlePageChanged,
        itemCount: widget.points.length,
        itemBuilder: (context, index) {
          final pagePoint = widget.points[index];
          return _buildPointBody(
            context,
            point: pagePoint,
            highlightSubPointId: index == widget.initialIndex
                ? widget.highlightSubPointId
                : null,
          );
        },
      ),
    );
  }

  Widget _buildPointBody(
    BuildContext context, {
    required KnowledgePoint point,
    required String? highlightSubPointId,
  }) {
    final brightness = Theme.of(context).brightness;
    final theme = Theme.of(context);
    final muted = AppColors.muted(brightness);
    final provider = context.watch<KnowledgeProvider>();
    final progress = provider.progressFor(point.id);
    final examBank = context.watch<ExamBankProvider>();
    final related = examBank.questionsForPoint(point.id);

    return SingleChildScrollView(
      key: PageStorageKey<String>('knowledgeDetailScroll-${point.id}'),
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
            _subPoint(
              subPoint,
              brightness,
              theme,
              highlightSubPointId: highlightSubPointId,
            ),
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
    );
  }

  Widget _subPoint(
    KnowledgeSubPoint subPoint,
    Brightness brightness,
    ThemeData theme, {
    required String? highlightSubPointId,
  }) {
    final highlighted = highlightSubPointId == subPoint.id;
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
