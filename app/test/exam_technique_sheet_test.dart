import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/models/exam_question.dart';
import 'package:one_page_politics/pages/exam/exam_question_page.dart';
import 'package:one_page_politics/providers/exam_bank_provider.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/services/exam_bank_seed_service.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_seed_service.dart';
import 'package:one_page_politics/theme/app_theme.dart';
import 'package:one_page_politics/widgets/exam_technique_sheet.dart';
import 'package:provider/provider.dart';

import 'support/exam_fixtures.dart';
import 'support/knowledge_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ExamBankProvider examBank;
  late KnowledgeProvider knowledge;

  setUp(() async {
    examBank = ExamBankProvider(
      seedService: ExamBankSeedService(
        loadAsset: (key) async {
          if (key == ExamBankSeedService.indexKey) {
            return '# 题库索引\n\n- 2025.md\n';
          }
          if (key == '${ExamBankSeedService.assetDirectory}2025.md') {
            return examFile(blocks: [examBlock()]);
          }
          throw StateError('缺少 asset：$key');
        },
      ),
      progressStorage: MemoryExamProgressStorage(),
    );
    await examBank.load();
    knowledge = KnowledgeProvider(
      storage: MemoryKnowledgeStorage(),
      parser: KnowledgePointParser(),
      progressStorage: MemoryKnowledgeProgressStorage(),
      seedService: KnowledgeSeedService.none(),
    );
    await knowledge.load();
  });

  Widget app(ExamQuestion question) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ExamBankProvider>.value(value: examBank),
        ChangeNotifierProvider<KnowledgeProvider>.value(value: knowledge),
      ],
      child: MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: ExamQuestionPage(questions: [question]),
      ),
    );
  }

  ExamQuestion question({
    ExamType type = ExamType.single,
    String stem = '这是一段很长的材料。请判断生产力决定生产关系这一观点。',
    List<ExamOption> options = const [
      ExamOption(label: 'A', text: '一切社会关系都由生产力决定'),
      ExamOption(label: 'B', text: '生产关系始终完全适应生产力'),
      ExamOption(label: 'C', text: '生产关系与生产力互不相干'),
      ExamOption(label: 'D', text: '生产力是唯一动力'),
    ],
  }) {
    return ExamQuestion(
      id: '2099-01',
      year: 2099,
      number: 1,
      type: type,
      subject: ExamSubject.mayuan,
      stem: stem,
      options: options,
      answer: const ['A'],
      summary: '摘要',
      source: '合成测试',
    );
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('examTechniqueButton')));
    await tester.pumpAndSettle();
    expect(find.byType(ExamTechniqueSheet), findsOneWidget);
  }

  Future<void> closeSheet(WidgetTester tester) async {
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(ExamTechniqueSheet), findsNothing);
  }

  testWidgets('面板显示最后一句设问、单选四步与墓碑词分组', (tester) async {
    await tester.pumpWidget(app(question()));
    await tester.pumpAndSettle();

    await openSheet(tester);

    expect(find.text('选择题技巧'), findsOneWidget);
    expect(find.text('先看最后一句设问'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const Key('examTechniqueLastQuestion')))
          .data,
      '请判断生产力决定生产关系这一观点。',
    );
    expect(find.text('单选四步'), findsOneWidget);
    expect(find.textContaining('先错后对、夹逼'), findsOneWidget);
    expect(find.text('本题墓碑词'), findsOneWidget);
    expect(find.text('绝对化'), findsOneWidget);
    expect(find.text('决定 ×2'), findsOneWidget);
    expect(find.text('一切 ×1'), findsOneWidget);
    expect(find.text('唯一 ×1'), findsNWidgets(2));

    final sheetScrollable = find
        .descendant(
          of: find.byKey(const Key('examTechniqueSheet')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('阿榜补充'),
      300,
      scrollable: sheetScrollable,
    );
    expect(find.text('主体匹配'), findsNothing);
    await tester.tap(find.text('阿榜补充'));
    await tester.pumpAndSettle();
    expect(find.text('主体匹配'), findsOneWidget);
    expect(find.text('感情色彩'), findsOneWidget);
    expect(find.text('选项间逻辑'), findsOneWidget);
    expect(find.text('判断顺序'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('墓碑词是信号，不是自动死刑；最终以设问、主体与材料为准。'),
      300,
      scrollable: sheetScrollable,
    );
    expect(find.text('墓碑词是信号，不是自动死刑；最终以设问、主体与材料为准。'), findsOneWidget);
  });

  testWidgets('多选显示疑罪从无步骤', (tester) async {
    await tester.pumpWidget(app(question(type: ExamType.multiple)));
    await tester.pumpAndSettle();

    await openSheet(tester);

    expect(find.text('多选疑罪从无'), findsOneWidget);
    expect(find.textContaining('至少选两个'), findsOneWidget);
    expect(find.textContaining('找错不找对'), findsOneWidget);
    expect(find.text('单选四步'), findsNothing);
  });

  testWidgets('无墓碑词时显示空状态', (tester) async {
    await tester.pumpWidget(
      app(
        question(
          stem: '马克思主义基本原理。',
          options: const [
            ExamOption(label: 'A', text: '世界是物质的'),
            ExamOption(label: 'B', text: '意识具有能动作用'),
            ExamOption(label: 'C', text: '实践是认识的基础'),
            ExamOption(label: 'D', text: '矛盾具有普遍性'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await openSheet(tester);

    expect(find.text('本题没有命中墓碑词表，仍按设问与主体判断'), findsOneWidget);
    expect(find.text('绝对化'), findsNothing);
  });

  testWidgets('高亮开关生效、点词查看全部类别并可关闭恢复纯文本', (tester) async {
    await tester.pumpWidget(
      app(
        question(
          stem: '材料很长。生产力决定生产关系。',
          options: const [
            ExamOption(label: 'A', text: '一切从实际出发'),
            ExamOption(label: 'B', text: '始终按规律办事'),
            ExamOption(label: 'C', text: '完全依靠市场'),
            ExamOption(label: 'D', text: '无产阶级是唯一领导阶级'),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await openSheet(tester);
    final sheetScrollable = find
        .descendant(
          of: find.byKey(const Key('examTechniqueSheet')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('examTechniqueHighlightSwitch')),
      300,
      scrollable: sheetScrollable,
    );
    await tester.tap(find.byKey(const Key('examTechniqueHighlightSwitch')));
    await tester.pumpAndSettle();
    await closeSheet(tester);

    final stem = tester.widget<Text>(find.byKey(const Key('examQuestionStem')));
    expect(stem.textSpan, isNotNull);
    final stemSpans = _spansOf(stem);
    final highlighted = stemSpans.firstWhere((span) => span.text == '决定');
    expect(highlighted.style?.backgroundColor, isNotNull);
    expect(highlighted.style?.decoration, TextDecoration.underline);

    final optionA = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('examOptionText-A')),
        matching: find.byType(Text),
      ),
    );
    final optionSpans = _spansOf(optionA);
    final highlightedOption = optionSpans.firstWhere(
      (span) => span.text == '一切',
    );
    expect(highlightedOption.style?.backgroundColor, isNotNull);

    await tester.tapOnText(find.textRange.ofSubstring('决定'));
    await tester.pumpAndSettle();

    expect(find.text('墓碑词：决定'), findsOneWidget);
    expect(find.text('夸张／程度'), findsOneWidget);
    expect(find.textContaining('处理：'), findsOneWidget);
    expect(find.textContaining('边界：'), findsOneWidget);
    expect(find.textContaining('大量正确'), findsOneWidget);

    await closeSheet(tester);
    await tester.tapOnText(find.textRange.ofSubstring('一切'));
    await tester.pumpAndSettle();
    expect(find.text('墓碑词：一切'), findsOneWidget);
    expect(find.textContaining('不要机械排除'), findsOneWidget);

    await closeSheet(tester);
    await openSheet(tester);
    final reopenedScrollable = find
        .descendant(
          of: find.byKey(const Key('examTechniqueSheet')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('examTechniqueHighlightSwitch')),
      300,
      scrollable: reopenedScrollable,
    );
    await tester.tap(find.byKey(const Key('examTechniqueHighlightSwitch')));
    await tester.pumpAndSettle();
    await closeSheet(tester);

    final plainStem = tester.widget<Text>(
      find.byKey(const Key('examQuestionStem')),
    );
    expect(plainStem.textSpan, isNull);
    expect(plainStem.data, '材料很长。生产力决定生产关系。');
  });
}

List<TextSpan> _spansOf(Text text) {
  final spans = <TextSpan>[];
  void walk(InlineSpan span) {
    if (span is TextSpan) {
      if (span.text != null) spans.add(span);
      for (final child in span.children ?? const <InlineSpan>[]) {
        walk(child);
      }
    }
  }

  final root = text.textSpan;
  if (root != null) walk(root);
  return spans;
}
