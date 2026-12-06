import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/pages/knowledge/knowledge_list_page.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/theme/app_theme.dart';
import 'package:provider/provider.dart';

import 'support/knowledge_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late MemoryKnowledgeStorage storage;
  late KnowledgeProvider provider;

  setUp(() async {
    storage = MemoryKnowledgeStorage();
    provider = KnowledgeProvider(
      storage: storage,
      parser: KnowledgePointParser(),
    );
    await provider.load();
  });

  Widget app(Widget home) {
    return ChangeNotifierProvider<KnowledgeProvider>.value(
      value: provider,
      child: MaterialApp(theme: buildAppTheme(Brightness.light), home: home),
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
    expect(find.text('全部'), findsOneWidget);

    await tester.tap(find.byKey(const Key('knowledgeSubject-mayuan')));
    await tester.pumpAndSettle();
    expect(find.text('001 · 马恩第一个无产阶级政党'), findsOneWidget);
    expect(find.text('037 · 史纲整体脉络'), findsNothing);

    await tester.tap(find.byKey(const Key('knowledgePoint-001')));
    await tester.pumpAndSettle();

    expect(find.text('知识点 001'), findsOneWidget);
    expect(find.text('001 · 马恩第一个无产阶级政党'), findsOneWidget);
    expect(find.text('马原'), findsOneWidget);
    expect(find.text('p.11'), findsOneWidget);
    expect(find.text('标题说明'), findsOneWidget);
    expect(find.text('原稿无 ### 标题。'), findsOneWidget);
    expect(find.text('001.1 · 共产主义者同盟'), findsOneWidget);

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
          pickFile: () async => const KnowledgeImportFile(
            name: 'bad.md',
            content: brokenReviewMarkdown,
          ),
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
    );
    await provider.load();
    await provider.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );

    await tester.pumpWidget(app(const KnowledgeListPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('knowledgePoint-037')));
    await tester.pumpAndSettle();

    expect(find.text('知识点 037'), findsOneWidget);
    expect(find.text('[图] 史纲整体脉络'), findsOneWidget);
    expect(find.text('p.18'), findsOneWidget);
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
