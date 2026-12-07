import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/pages/home_shell.dart';
import 'package:one_page_politics/pages/knowledge/knowledge_list_page.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/providers/study_provider.dart';
import 'package:one_page_politics/providers/update_provider.dart';
import 'package:one_page_politics/providers/war_room_provider.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_seed_service.dart';
import 'package:one_page_politics/services/md_parser_service.dart';
import 'package:one_page_politics/services/storage_service.dart';
import 'package:one_page_politics/services/update_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/knowledge_fixtures.dart';
import 'support/update_fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('主界面只有知识点、工具箱、作战室三个 Tab，知识点默认选中', (tester) async {
    SharedPreferences.setMockInitialValues({'update.checkOnLaunch': false});
    final prefs = await SharedPreferences.getInstance();
    final storage = StorageService(prefs);
    final study = StudyProvider(storage: storage, parser: MdParserService());
    final warRoom = WarRoomProvider(
      storage: storage,
      prefs: prefs,
      study: study,
    );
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

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<StudyProvider>.value(value: study),
          ChangeNotifierProvider<WarRoomProvider>.value(value: warRoom),
          ChangeNotifierProvider<UpdateProvider>.value(value: update),
          ChangeNotifierProvider<KnowledgeProvider>.value(value: knowledge),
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
    expect(labels, ['知识点', '工具箱', '作战室']);

    final stack = tester.widget<IndexedStack>(find.byType(IndexedStack));
    expect(stack.index, 0);
    expect(stack.children.first, isA<KnowledgeListPage>());
    expect(find.byType(KnowledgeListPage), findsOneWidget);
  });
}
