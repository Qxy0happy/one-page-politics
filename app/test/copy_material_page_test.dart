import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/pages/copy_material_page.dart';
import 'package:one_page_politics/pages/knowledge/knowledge_list_page.dart';
import 'package:one_page_politics/pages/tab3_toolbox_page.dart';
import 'package:one_page_politics/providers/exam_bank_provider.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/services/exam_bank_seed_service.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_seed_service.dart';
import 'package:one_page_politics/theme/app_theme.dart';
import 'package:provider/provider.dart';

import 'support/exam_fixtures.dart';
import 'support/knowledge_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late KnowledgeProvider provider;
  late ExamBankProvider examBank;

  setUp(() async {
    provider = KnowledgeProvider(
      storage: MemoryKnowledgeStorage(),
      parser: KnowledgePointParser(),
      progressStorage: MemoryKnowledgeProgressStorage(),
      seedService: KnowledgeSeedService.none(),
    );
    await provider.load();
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
  });

  Widget app(Widget home) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<KnowledgeProvider>.value(value: provider),
        ChangeNotifierProvider<ExamBankProvider>.value(value: examBank),
      ],
      child: MaterialApp(theme: buildAppTheme(Brightness.light), home: home),
    );
  }

  testWidgets('空状态也显示抄材料入口并打开样例页', (tester) async {
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    expect(find.text('还没有知识点'), findsOneWidget);
    expect(find.byKey(const Key('copyMaterialEntry')), findsOneWidget);

    await tester.tap(find.byKey(const Key('copyMaterialEntry')));
    await tester.pumpAndSettle();

    expect(find.byType(CopyMaterialPage), findsOneWidget);
    expect(find.text('抄材料技巧'), findsOneWidget);
    expect(find.text('2026 考研'), findsOneWidget);
    expect(find.text('第 34 题'), findsOneWidget);
    expect(find.text('马原'), findsOneWidget);
    expect(find.text('材料分析'), findsOneWidget);
  });

  testWidgets('样例展示四不抄、定位、降重与可复制模板', (tester) async {
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('copyMaterialEntry')), findsOneWidget);
    await tester.tap(find.byKey(const Key('copyMaterialEntry')));
    await tester.pumpAndSettle();

    expect(find.textContaining('资本的技术构成与资本的价值构成之间存在密切联系'), findsOneWidget);

    final scrollable = find
        .descendant(
          of: find.byKey(const Key('copyMaterialSampleList')),
          matching: find.byType(Scrollable),
        )
        .first;

    await tester.scrollUntilVisible(
      find.text('四不抄'),
      300,
      scrollable: scrollable,
    );
    expect(find.text('四不抄'), findsOneWidget);
    expect(find.textContaining('改写为比例变化'), findsOneWidget);
    expect(find.textContaining('不抄'), findsWidgets);
    expect(find.textContaining('概括或省略'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('定位'),
      300,
      scrollable: scrollable,
    );
    expect(find.text('可抄'), findsNWidgets(2));
    expect(find.text('需改写'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('降重'),
      300,
      scrollable: scrollable,
    );
    expect(find.text('原句'), findsNWidgets(2));
    expect(find.text('改写'), findsNWidgets(2));

    await tester.scrollUntilVisible(
      find.byKey(const Key('copyMaterialTemplates')),
      300,
      scrollable: scrollable,
    );
    expect(find.text('资本技术构成是资本价值构成的重要基础。'), findsOneWidget);
    expect(
      find.text(
        '资本技术构成决定资本价值构成，资本价值构成反作用于资本技术构成，'
        '二者紧密联系、不可分割。',
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.byKey(const Key('copyTemplateCopyHat')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('copyTemplateCopyHat')));
    await tester.pump();
    expect(copied, <String>['资本技术构成是资本价值构成的重要基础。']);
    expect(find.text('已复制'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('copyTemplateConceptA')), '');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('先填两个概念'));
    expect(find.text('先填两个概念'), findsOneWidget);
  });

  testWidgets('粘贴材料后分句、标记原因、统计字数并复制可抄句', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await tester.pumpWidget(app(const CopyMaterialPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('copyMaterialSegmentPaste')));
    await tester.pumpAndSettle();

    final analyze = find.byKey(const Key('copyMaterialAnalyzeButton'));
    expect(tester.widget<FilledButton>(analyze).onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('copyMaterialInput')),
      '增长 5%。例如利润提高。实践是检验真理的唯一标准。',
    );
    await tester.enterText(
      find.byKey(const Key('copyMaterialStemInput')),
      '请说明材料体现的哲学道理。',
    );
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(analyze).onPressed, isNotNull);

    await tester.tap(analyze);
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('copyMaterialSummary'))).data,
      '共 3 句 · 可直接抄 1 句 · 需改写 2 句 · 共 25 字',
    );
    expect(
      tester
          .widget<Text>(find.byKey(const Key('copyMaterialLastQuestion')))
          .data,
      '请说明材料体现的哲学道理。',
    );

    final scrollable = find
        .descendant(
          of: find.byKey(const Key('copyMaterialPasteList')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('需改写 / 不抄'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('具体数字：改写为比例、趋势或「一部分」'), findsOneWidget);
    expect(find.text('具体例子：概括规律，省略具体例子'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('可抄句'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('实践是检验真理的唯一标准。'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('copySentenceButton-0')),
      200,
      scrollable: scrollable,
    );
    await tester.tap(find.byKey(const Key('copySentenceButton-0')));
    await tester.pump();
    expect(copied, <String>['实践是检验真理的唯一标准。']);

    await tester.scrollUntilVisible(
      find.byKey(const Key('copyMaterialTemplates')),
      300,
      scrollable: scrollable,
    );
    expect(find.byKey(const Key('copyTemplateEmpty')), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(const Key('copyMaterialLimitations')),
      200,
      scrollable: scrollable,
    );
    expect(find.textContaining('人名识别不可靠'), findsOneWidget);
  });

  testWidgets('全部句子命中规则时提示先概括再改写', (tester) async {
    await tester.pumpWidget(app(const CopyMaterialPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('copyMaterialSegmentPaste')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('copyMaterialInput')),
      '增长 5%。',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('copyMaterialAnalyzeButton')));
    await tester.pumpAndSettle();

    final scrollable = find
        .descendant(
          of: find.byKey(const Key('copyMaterialPasteList')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('没有可直接照抄的句子，先概括再改写'),
      200,
      scrollable: scrollable,
    );
    expect(find.text('没有可直接照抄的句子，先概括再改写'), findsOneWidget);

    await tester.drag(scrollable, const Offset(0, 1000));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('copyMaterialSegmentSample')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('copyMaterialSegmentPaste')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('copyMaterialInput')))
          .controller
          ?.text,
      '增长 5%。',
    );
  });

  testWidgets('工具箱分区改名并可从大题分区打开抄材料页', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: const Tab3ToolboxPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('选择题技巧'), findsOneWidget);
    expect(find.text('选择题兵法'), findsNothing);

    await tester.tap(find.text('大题与抄材料'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('openCopyMaterialButton')), findsOneWidget);
    await tester.tap(find.byKey(const Key('openCopyMaterialButton')));
    await tester.pumpAndSettle();

    expect(find.byType(CopyMaterialPage), findsOneWidget);
  });
}
