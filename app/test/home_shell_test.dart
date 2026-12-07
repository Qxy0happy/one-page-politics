import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/pages/exam/exam_bank_page.dart';
import 'package:one_page_politics/pages/home_shell.dart';
import 'package:one_page_politics/pages/knowledge/knowledge_list_page.dart';
import 'package:one_page_politics/pages/settings_page.dart';
import 'package:one_page_politics/providers/exam_bank_provider.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/providers/update_provider.dart';
import 'package:one_page_politics/services/exam_bank_seed_service.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_seed_service.dart';
import 'package:one_page_politics/services/update_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/exam_fixtures.dart';
import 'support/knowledge_fixtures.dart';
import 'support/update_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('主界面显示知识点、真题、工具箱三个 Tab，知识点默认选中', (tester) async {
    SharedPreferences.setMockInitialValues({'update.checkOnLaunch': false});
    final prefs = await SharedPreferences.getInstance();
    final update = UpdateProvider(
      service: UpdateService(gateway: FakeUpdateGateway()),
      prefs: prefs,
    );
    await update.load();
    final knowledge = KnowledgeProvider(
      storage: MemoryKnowledgeStorage(),
      parser: KnowledgePointParser(),
      progressStorage: MemoryKnowledgeProgressStorage(),
      seedService: KnowledgeSeedService.none(),
    );
    await knowledge.load();
    final examBank = ExamBankProvider(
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

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<UpdateProvider>.value(value: update),
          ChangeNotifierProvider<KnowledgeProvider>.value(value: knowledge),
          ChangeNotifierProvider<ExamBankProvider>.value(value: examBank),
        ],
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pump();

    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.selectedIndex, 0);
    final labels = tester
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .map((destination) => destination.label)
        .toList();
    expect(labels, ['知识点', '真题', '工具箱']);

    final stack = tester.widget<IndexedStack>(find.byType(IndexedStack));
    expect(stack.index, 0);
    expect(stack.children.first, isA<KnowledgeListPage>());
    expect(stack.children[1], isA<ExamBankPage>());
    expect(find.byType(KnowledgeListPage), findsOneWidget);
  });

  testWidgets('发现新版本时点击查看打开设置页', (tester) async {
    SharedPreferences.setMockInitialValues({'update.checkOnLaunch': true});
    final prefs = await SharedPreferences.getInstance();
    final service = FakeUpdateService(gateway: FakeUpdateGateway())
      ..manifest = sampleManifest();
    final update = UpdateProvider(service: service, prefs: prefs);
    await update.load();
    final knowledge = KnowledgeProvider(
      storage: MemoryKnowledgeStorage(),
      parser: KnowledgePointParser(),
      progressStorage: MemoryKnowledgeProgressStorage(),
      seedService: KnowledgeSeedService.none(),
    );
    await knowledge.load();
    final examBank = ExamBankProvider(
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

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<UpdateProvider>.value(value: update),
          ChangeNotifierProvider<KnowledgeProvider>.value(value: knowledge),
          ChangeNotifierProvider<ExamBankProvider>.value(value: examBank),
        ],
        child: const MaterialApp(home: HomeShell()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('发现新版本 v1.2.0'), findsOneWidget);

    await tester.tap(find.text('查看'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPage), findsOneWidget);
  });
}
