import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/home_shell.dart';
import 'providers/exam_bank_provider.dart';
import 'providers/knowledge_provider.dart';
import 'providers/theme_controller.dart';
import 'providers/update_provider.dart';
import 'services/exam_bank_seed_service.dart';
import 'services/exam_progress_storage.dart';
import 'services/knowledge_point_parser.dart';
import 'services/knowledge_point_storage.dart';
import 'services/knowledge_progress_storage.dart';
import 'services/knowledge_seed_service.dart';
import 'services/update_gateway.dart';
import 'services/update_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final knowledge = KnowledgeProvider(
    storage: KnowledgePointStorage(),
    parser: KnowledgePointParser(),
    progressStorage: KnowledgeProgressStorage(),
    seedService: KnowledgeSeedService(preferences: prefs),
  );
  await knowledge.load();
  final examBank = ExamBankProvider(
    seedService: ExamBankSeedService(),
    progressStorage: ExamProgressStorage(),
  );
  await examBank.load();
  final update = UpdateProvider(
    service: UpdateService(
      gateway: const AndroidUpdateGateway(),
      allowInsecure: kAllowInsecureUpdate,
    ),
    prefs: prefs,
  );
  await update.load();
  final theme = ThemeController(prefs);

  runApp(
    OnePageApp(
      theme: theme,
      update: update,
      knowledge: knowledge,
      examBank: examBank,
    ),
  );
}

class OnePageApp extends StatelessWidget {
  const OnePageApp({
    super.key,
    required this.theme,
    required this.update,
    required this.knowledge,
    required this.examBank,
  });

  final ThemeController theme;
  final UpdateProvider update;
  final KnowledgeProvider knowledge;
  final ExamBankProvider examBank;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: theme),
        ChangeNotifierProvider.value(value: update),
        ChangeNotifierProvider.value(value: knowledge),
        ChangeNotifierProvider.value(value: examBank),
      ],
      child: Consumer<ThemeController>(
        builder: (context, themeController, _) {
          return MaterialApp(
            title: '一页纸',
            debugShowCheckedModeBanner: false,
            theme: buildAppTheme(Brightness.light),
            darkTheme: buildAppTheme(Brightness.dark),
            themeMode: themeController.mode,
            home: const HomeShell(),
          );
        },
      ),
    );
  }
}
