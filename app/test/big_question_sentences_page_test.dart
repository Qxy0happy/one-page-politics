import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/pages/big_question_sentences_page.dart';
import 'package:one_page_politics/pages/knowledge/knowledge_list_page.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_seed_service.dart';
import 'package:one_page_politics/theme/app_theme.dart';
import 'package:provider/provider.dart';

import 'support/knowledge_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('大题句式页只读展示七个区块', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: const BigQuestionSentencesPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('大题句式'), findsOneWidget);
    expect(find.text('戴帽子句式'), findsOneWidget);
    expect(find.text('三类万能句式'), findsOneWidget);
    expect(find.text('马原关系句'), findsOneWidget);
    expect(find.text('两概念题：五向'), findsOneWidget);
    expect(find.text('单概念题：十二＋一角度'), findsOneWidget);
    expect(find.text('各科固定句'), findsOneWidget);
    expect(find.text('点题句'), findsOneWidget);

    expect(
      find.text('A 是 B 的重要基础、重要保障、重要支撑、必然选择、应有之义、重要法宝、历史必然性的体现'),
      findsOneWidget,
    );
    expect(find.text('……是……的必然要求（必然选择）'), findsOneWidget);
    expect(find.text('共性寓于个性之中，并通过个性表现出来。'), findsOneWidget);
    expect(find.text('彰显党的领导优势'), findsNothing);
    expect(find.text('党的领导确保方向正确，彰显党的领导优势'), findsOneWidget);
    expect(
      find.text('开头三段：① 世界之变、时代之变、历史之变加速推进 ② 某些国家大搞单边主义、霸权主义 ③ 人类进步的大方向不会变。'),
      findsOneWidget,
    );
    expect(find.text('总之，……（题干原话再抄一遍）'), findsOneWidget);
  });

  testWidgets('知识点首页 AppBar 入口打开大题句式页', (tester) async {
    final provider = KnowledgeProvider(
      storage: MemoryKnowledgeStorage(),
      parser: KnowledgePointParser(),
      progressStorage: MemoryKnowledgeProgressStorage(),
      seedService: KnowledgeSeedService.none(),
    );
    await provider.load();
    await tester.pumpWidget(
      ChangeNotifierProvider<KnowledgeProvider>.value(
        value: provider,
        child: MaterialApp(
          theme: buildAppTheme(Brightness.light),
          home: const KnowledgeListPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final entry = find.byKey(const Key('openBigQuestionSentencesButton'));
    expect(entry, findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(BigQuestionSentencesPage), findsOneWidget);
    expect(find.text('大题句式'), findsOneWidget);
  });
}
