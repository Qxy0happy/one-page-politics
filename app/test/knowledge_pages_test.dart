import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/pages/exam/exam_question_page.dart';
import 'package:one_page_politics/pages/knowledge/knowledge_detail_page.dart';
import 'package:one_page_politics/pages/knowledge/knowledge_list_page.dart';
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

  late MemoryKnowledgeStorage storage;
  late MemoryKnowledgeProgressStorage progressStorage;
  late KnowledgeProvider provider;
  late ExamBankProvider examBank;

  setUp(() async {
    storage = MemoryKnowledgeStorage();
    progressStorage = MemoryKnowledgeProgressStorage();
    provider = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: progressStorage,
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
            return examFile(
              blocks: [examBlock(metadata: '`单选` · `马原` · `知识点 001`')],
            );
          }
          throw StateError('缺少 asset：$key');
        },
      ),
      progressStorage: MemoryExamProgressStorage(),
    );
    await examBank.load();
  });

  Widget app(Widget home, {Brightness brightness = Brightness.light}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<KnowledgeProvider>.value(value: provider),
        ChangeNotifierProvider<ExamBankProvider>.value(value: examBank),
      ],
      child: MaterialApp(theme: buildAppTheme(brightness), home: home),
    );
  }

  testWidgets('空状态引导导入知识点', (tester) async {
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    expect(find.text('还没有知识点'), findsOneWidget);
    expect(find.text('导入知识点'), findsOneWidget);
  });

  testWidgets('列表按科目筛选，点击进入彩色详情', (tester) async {
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    expect(find.text('001 · 马恩第一个无产阶级政党'), findsOneWidget);
    expect(find.text('037 · 史纲整体脉络'), findsOneWidget);
    expect(find.text('全部 3'), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgeSubject-mayuan')));
    await tester.pumpAndSettle();
    expect(find.text('001 · 马恩第一个无产阶级政党'), findsOneWidget);
    expect(find.text('037 · 史纲整体脉络'), findsNothing);

    await tester.tap(find.byKey(const Key('knowledgePoint-001')));
    await tester.pumpAndSettle();

    expect(find.text('知识点 001 · 1/1'), findsOneWidget);
    expect(find.text('001 · 马恩第一个无产阶级政党'), findsOneWidget);
    expect(find.text('马原'), findsOneWidget);
    expect(find.text('p.11'), findsOneWidget);
    expect(find.text('标题说明'), findsOneWidget);
    expect(find.text('原稿无 ### 标题。'), findsOneWidget);
    expect(find.text('001.1 · 共产主义者同盟'), findsOneWidget);
    expect(find.byKey(const Key('knowledgeDetailTts')), findsOneWidget);
    expect(find.byTooltip('朗读'), findsOneWidget);

    final richTexts = tester.widgetList<RichText>(find.byType(RichText));
    final plain = richTexts.map((rich) => rich.text.toPlainText()).join('\n');
    expect(plain, isNot(contains('<blue>')));
    expect(plain, isNot(contains('</red>')));
    expect(plain, contains('第一个无产阶级政党'));

    final spans = <TextSpan>[];
    for (final rich in richTexts) {
      _collectSpans(rich.text, spans);
    }
    final red = spans.firstWhere((span) => span.text == '第一个无产阶级政党');
    expect(red.style?.color, AppColors.red);
    final blue = spans.firstWhere((span) => span.text == '马克思和恩格斯建立的');
    expect(blue.style?.color, AppColors.blue);
  });

  testWidgets('导入解析错误时显示文件与行号且不保存', (tester) async {
    await tester.pumpWidget(
      app(
        KnowledgeListPage(
          pickFiles: () async => const [
            KnowledgeSourceFile(fileName: 'bad.md', text: brokenReviewMarkdown),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('导入知识点'));
    await tester.pumpAndSettle();

    expect(find.text('导入失败'), findsOneWidget);
    expect(find.textContaining('bad.md:8'), findsOneWidget);
    expect(find.textContaining('颜色标签未闭合'), findsOneWidget);
    expect(provider.points, isEmpty);

    await tester.tap(find.text('知道了'));
    await tester.pumpAndSettle();
    expect(storage.saved, isNull);
  });

  testWidgets('详情渲染图片占位与原稿说明', (tester) async {
    provider = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: progressStorage,
      seedService: KnowledgeSeedService.none(),
    );
    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('knowledgePoint-037')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('knowledgePoint-037')));
    await tester.pumpAndSettle();

    expect(find.text('知识点 037 · 2/3'), findsOneWidget);
    expect(find.text('[图] 史纲整体脉络'), findsOneWidget);
    expect(find.text('p.18'), findsOneWidget);
  });

  testWidgets('索引摘要显示知识点与子知识点计数', (tester) async {
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);

    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('knowledgeIndexSummary'))).data,
      '4 知识点 · 3 子知识点',
    );
  });

  testWidgets('上滑后头部移出，AppBar 保持', (tester) async {
    tester.view.physicalSize = const Size(500, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    final summary = find.byKey(
      const Key('knowledgeIndexSummary'),
      skipOffstage: false,
    );
    expect(tester.getTopLeft(summary).dy, greaterThan(0));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await tester.pumpAndSettle();

    expect(tester.getBottomLeft(summary).dy, lessThan(0));
    expect(find.text('知识点'), findsOneWidget);
  });

  testWidgets('一次导入多份文件先预览后确认并提示计数', (tester) async {
    await tester.pumpWidget(
      app(
        KnowledgeListPage(
          pickFiles: () async => const [
            KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
            KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
            KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('knowledgeImportButton')));
    await tester.pumpAndSettle();

    expect(find.text('导入预览'), findsOneWidget);
    expect(find.text('新增 4 条'), findsOneWidget);
    expect(find.text('更新 0 条'), findsOneWidget);
    expect(find.text('缺失 0 条'), findsOneWidget);
    expect(storage.saved, isNull);

    await tester.tap(find.text('开始导入'));
    await tester.pumpAndSettle();

    expect(find.text('导入完成：新增 4，更新 0，缺失 0'), findsOneWidget);
    expect(provider.points, hasLength(4));
    expect(storage.saved, hasLength(4));
  });

  testWidgets('预览取消时不写入任何知识点', (tester) async {
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: mayuanThreeMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);
    await tester.pumpWidget(
      app(
        KnowledgeListPage(
          pickFiles: () async => const [
            KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('knowledgeImportButton')));
    await tester.pumpAndSettle();
    expect(find.text('新增 2 条'), findsOneWidget);

    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();

    expect(find.text('导入预览'), findsNothing);
    expect(storage.saved, hasLength(3));
    expect(provider.points, hasLength(3));
  });

  testWidgets('重新导入预览更新与缺失数量，确认后隐藏缺失条目', (tester) async {
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
    ]);
    await provider.markRead('002');
    await tester.pumpWidget(
      app(
        KnowledgeListPage(
          pickFiles: () async => const [
            KnowledgeSourceFile(
              fileName: '马原.md',
              text: updatedMayuanOneMarkdown,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('knowledgeImportButton')));
    await tester.pumpAndSettle();

    expect(find.text('新增 0 条'), findsOneWidget);
    expect(find.text('更新 1 条'), findsOneWidget);
    expect(find.text('缺失 1 条'), findsOneWidget);

    await tester.tap(find.text('开始导入'));
    await tester.pumpAndSettle();

    expect(find.text('导入完成：新增 0，更新 1，缺失 1'), findsOneWidget);
    expect(find.byKey(const Key('knowledgePoint-002')), findsNothing);
    expect(provider.isRead('002'), isTrue);
  });

  testWidgets('进度保存失败在列表与详情显示反馈', (tester) async {
    provider = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
      progressStorage: FailingKnowledgeProgressStorage(),
      seedService: KnowledgeSeedService.none(),
    );
    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('knowledgeStar-001')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('knowledgeProgressError')), findsOneWidget);
    expect(find.textContaining('进度保存失败'), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgePoint-001')));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('knowledgeDetailProgressError')),
      findsOneWidget,
    );
  });

  testWidgets('导出整库为 Markdown 并反馈保存路径', (tester) async {
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    String? savedName;
    String? savedText;
    await tester.pumpWidget(
      app(
        KnowledgeListPage(
          saveExport: (fileName, text) async {
            savedName = fileName;
            savedText = text;
            return '/tmp/knowledge.md';
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('knowledgeExportButton')));
    await tester.pumpAndSettle();

    expect(find.text('已导出：/tmp/knowledge.md'), findsOneWidget);
    expect(
      savedName,
      matches(RegExp(r'^knowledge_points_\d{4}-\d{2}-\d{2}\.md$')),
    );
    expect(savedText, contains('## 001 · 马恩第一个无产阶级政党'));
    expect(savedText, contains('<a id="kp-037"></a>'));
    expect(savedText, isNot(contains('isRead')));
  });

  testWidgets('空库导出给出提示且不调用保存', (tester) async {
    var called = false;
    await tester.pumpWidget(
      app(
        KnowledgeListPage(
          saveExport: (fileName, text) async {
            called = true;
            return '/tmp/knowledge.md';
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('knowledgeExportButton')));
    await tester.pumpAndSettle();

    expect(find.text('没有可导出的知识点'), findsOneWidget);
    expect(called, isFalse);
  });

  testWidgets('取消选择文件时不写入', (tester) async {
    await tester.pumpWidget(
      app(KnowledgeListPage(pickFiles: () async => null)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('knowledgeImportButton')));
    await tester.pumpAndSettle();

    expect(storage.saved, isNull);
    expect(find.text('还没有知识点'), findsOneWidget);
  });

  testWidgets('搜索命中子知识点后打开详情并高亮滚动定位', (tester) async {
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
      KnowledgeSourceFile(fileName: '长条目.md', text: longReviewMarkdown),
    ]);
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('knowledgeSearchField')),
      '命中文本',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('knowledgeHit-001')), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgeHit-001')));
    await tester.pumpAndSettle();

    final target = find.byKey(const ValueKey('knowledgeSubPoint-001.1'));
    expect(target, findsOneWidget);
    expect(tester.widget<Container>(target).decoration, isNotNull);
    expect(find.text('命中文本'), findsOneWidget);
    final top = tester.getTopLeft(target).dy;
    expect(top, inInclusiveRange(0, 599));
  });

  testWidgets('打开详情标记已读并只计一次复习，重建与换主题不重复', (tester) async {
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    expect(find.text('全部 3'), findsOneWidget);
    expect(find.text('未读 3'), findsOneWidget);
    expect(find.text('标星 0'), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgePoint-001')));
    await tester.pumpAndSettle();

    expect(provider.isRead('001'), isTrue);
    expect(provider.progressFor('001').reviewCount, 1);
    expect(find.text('已读'), findsOneWidget);
    expect(find.text('复习 1 次'), findsOneWidget);

    await provider.toggleStar('001');
    await tester.pumpAndSettle();
    expect(provider.progressFor('001').reviewCount, 1);

    await tester.pumpWidget(
      app(const KnowledgeListPage(), brightness: Brightness.dark),
    );
    await tester.pumpAndSettle();
    expect(provider.progressFor('001').reviewCount, 1);
    expect(find.text('复习 1 次'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('未读 2'), findsOneWidget);
    expect(find.text('标星 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgePoint-001')));
    await tester.pumpAndSettle();
    expect(provider.progressFor('001').reviewCount, 2);
    expect(find.text('复习 2 次'), findsOneWidget);
  });

  testWidgets('列表与详情都能切换标星并立即持久化', (tester) async {
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    Icon listStarIcon() => tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('knowledgeStar-001')),
        matching: find.byType(Icon),
      ),
    );
    expect(listStarIcon().icon, Icons.star_border);

    await tester.tap(find.byKey(const Key('knowledgeStar-001')));
    await tester.pumpAndSettle();

    expect(provider.isStarred('001'), isTrue);
    expect(progressStorage.saved!['001']!.isStarred, isTrue);
    expect(listStarIcon().icon, Icons.star);

    await tester.tap(find.byKey(const Key('knowledgePoint-001')));
    await tester.pumpAndSettle();

    Icon detailStarIcon() => tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('knowledgeDetailStar')),
        matching: find.byType(Icon),
      ),
    );
    expect(detailStarIcon().icon, Icons.star);

    await tester.tap(find.byKey(const Key('knowledgeDetailStar')));
    await tester.pumpAndSettle();

    expect(provider.isStarred('001'), isFalse);
    expect(detailStarIcon().icon, Icons.star_border);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(listStarIcon().icon, Icons.star_border);
  });

  testWidgets('状态筛选计数与科目、搜索可叠加', (tester) async {
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);
    await provider.markRead('001');
    await provider.toggleStar('037');

    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    expect(find.text('全部 4'), findsOneWidget);
    expect(find.text('未读 3'), findsOneWidget);
    expect(find.text('标星 1'), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgeFilter-unread')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('knowledgePoint-001')), findsNothing);
    expect(find.byKey(const Key('knowledgePoint-002')), findsOneWidget);
    expect(find.byKey(const Key('knowledgePoint-037')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('knowledgePoint-095')),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.byKey(const Key('knowledgePoint-095')), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgeFilter-starred')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('knowledgePoint-037')), findsOneWidget);
    expect(find.byKey(const Key('knowledgePoint-001')), findsNothing);

    await tester.tap(find.byKey(const Key('knowledgeSubject-mayuan')));
    await tester.pumpAndSettle();
    expect(find.text('没有符合筛选的知识点'), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgeFilter-all')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('knowledgeSearchField')),
      '高质量发展',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('knowledgeHit-001')), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgeFilter-starred')));
    await tester.pumpAndSettle();
    expect(find.text('没有匹配的知识点'), findsOneWidget);
  });

  testWidgets('筛选状态下子知识点搜索定位仍有效', (tester) async {
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
      KnowledgeSourceFile(fileName: '长条目.md', text: longReviewMarkdown),
    ]);
    await provider.markRead('001');

    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('knowledgeFilter-unread')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('knowledgePoint-001')), findsNothing);

    await tester.tap(find.byKey(const Key('knowledgeFilter-all')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('knowledgeSearchField')),
      '命中文本',
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('knowledgeHit-001')), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgeHit-001')));
    await tester.pumpAndSettle();
    final target = find.byKey(const ValueKey('knowledgeSubPoint-001.1'));
    expect(target, findsOneWidget);
    expect(tester.getTopLeft(target).dy, inInclusiveRange(0, 599));
  });

  testWidgets('知识点详情显示相关真题并可跳到题目与知识点', (tester) async {
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    final point = provider.pointById('001')!;

    await tester.pumpWidget(
      app(
        KnowledgeDetailPage(
          points: provider.points,
          initialIndex: provider.points.indexOf(point),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('相关真题'), findsOneWidget);
    await tester.tap(find.text('2025-07 · 马原 · 单选'));
    await tester.pumpAndSettle();
    expect(find.byType(ExamQuestionPage), findsOneWidget);

    await tester.tap(find.byKey(const Key('examKnowledgeChip-001')));
    await tester.pumpAndSettle();
    expect(find.byType(KnowledgeDetailPage), findsOneWidget);
    expect(find.text('知识点 001 · 1/3'), findsOneWidget);
    await _flingKnowledge(tester, -400);
    expect(find.text('知识点 037 · 2/3'), findsOneWidget);
  });

  testWidgets('知识点详情左右滑动切换并逐点标记已读一次', (tester) async {
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('knowledgePoint-001')));
    await tester.pumpAndSettle();
    expect(find.text('知识点 001 · 1/3'), findsOneWidget);
    expect(provider.progressFor('001').reviewCount, 1);

    await _flingKnowledge(tester, -400);
    expect(find.text('知识点 037 · 2/3'), findsOneWidget);
    expect(find.text('037 · 史纲整体脉络'), findsOneWidget);
    expect(provider.isRead('037'), isTrue);
    expect(provider.progressFor('037').reviewCount, 1);

    await tester.tap(find.byKey(const Key('knowledgeDetailStar')));
    await tester.pumpAndSettle();
    expect(provider.isStarred('037'), isTrue);
    expect(provider.isStarred('001'), isFalse);

    await _flingKnowledge(tester, 400);
    expect(find.text('知识点 001 · 1/3'), findsOneWidget);
    expect(provider.progressFor('001').reviewCount, 1);

    await _flingKnowledge(tester, 400);
    expect(find.text('知识点 001 · 1/3'), findsOneWidget);
    await _flingKnowledge(tester, -400);
    await _flingKnowledge(tester, -400);
    expect(find.text('知识点 095 · 3/3'), findsOneWidget);
    await _flingKnowledge(tester, -400);
    expect(find.text('知识点 095 · 3/3'), findsOneWidget);
  });

  testWidgets('未读筛选入口滑动使用进入时快照', (tester) async {
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('knowledgeFilter-unread')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('knowledgePoint-001')));
    await tester.pumpAndSettle();
    expect(find.text('知识点 001 · 1/4'), findsOneWidget);
    expect(provider.isRead('001'), isTrue);

    await _flingKnowledge(tester, -400);
    expect(find.text('知识点 002 · 2/4'), findsOneWidget);
    await _flingKnowledge(tester, 400);
    expect(find.text('知识点 001 · 1/4'), findsOneWidget);
    expect(provider.progressFor('001').reviewCount, 1);
  });

  testWidgets('搜索结果成为滑动序列且高亮只属于初始点子知识点', (tester) async {
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '马原.md', text: multiMayuanMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('knowledgeSearchField')), '正文');
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('knowledgeHit-001')), findsOneWidget);
    expect(find.byKey(const Key('knowledgeHit-037')), findsOneWidget);
    expect(find.byKey(const Key('knowledgeHit-095')), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgeHit-001')));
    await tester.pumpAndSettle();
    expect(find.text('知识点 001 · 1/3'), findsOneWidget);
    final highlighted = find.byKey(const ValueKey('knowledgeSubPoint-001.2'));
    expect(tester.widget<Container>(highlighted).decoration, isNotNull);

    await _flingKnowledge(tester, -400);
    expect(find.text('知识点 037 · 2/3'), findsOneWidget);
    await _flingKnowledge(tester, 400);
    expect(find.text('知识点 001 · 1/3'), findsOneWidget);
    expect(tester.widget<Container>(highlighted).decoration, isNotNull);
  });

  testWidgets('滑动切换后各知识点保留自己的滚动位置', (tester) async {
    await provider.importFiles(const [
      KnowledgeSourceFile(fileName: '长条目.md', text: longReviewMarkdown),
      KnowledgeSourceFile(fileName: '史纲.md', text: multiShigangMarkdown),
      KnowledgeSourceFile(fileName: '其他.md', text: multiQitaMarkdown),
    ]);
    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('knowledgePoint-001')));
    await tester.pumpAndSettle();

    final scrollView = find.byKey(
      const PageStorageKey<String>('knowledgeDetailScroll-001'),
    );
    final scrollable = find.descendant(
      of: scrollView,
      matching: find.byType(Scrollable),
    );
    await tester.drag(scrollView, const Offset(0, -400));
    await tester.pumpAndSettle();
    final offset = tester.state<ScrollableState>(scrollable).position.pixels;
    expect(offset, greaterThan(0));

    await _flingKnowledge(tester, -400);
    await _flingKnowledge(tester, -400);
    expect(find.text('知识点 095 · 3/3'), findsOneWidget);
    await _flingKnowledge(tester, 400);
    await _flingKnowledge(tester, 400);
    expect(find.text('知识点 001 · 1/3'), findsOneWidget);
    expect(
      tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(
                const PageStorageKey<String>('knowledgeDetailScroll-001'),
              ),
              matching: find.byType(Scrollable),
            ),
          )
          .position
          .pixels,
      closeTo(offset, 1),
    );
  });
}

void _collectSpans(InlineSpan span, List<TextSpan> out) {
  if (span is TextSpan) {
    if (span.text != null) out.add(span);
    final children = span.children;
    if (children != null) {
      for (final child in children) {
        _collectSpans(child, out);
      }
    }
  }
}

Future<void> _flingKnowledge(WidgetTester tester, double dx) async {
  await tester.fling(
    find.byKey(const Key('knowledgeDetailPager')),
    Offset(dx, 0),
    1500,
  );
  await tester.pumpAndSettle();
}
