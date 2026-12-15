import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/pages/exam/exam_bank_page.dart';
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

  testWidgets('显示统计、清空进度并清理遗留套卷记录', (tester) async {
    SharedPreferences.setMockInitialValues({
      'update.checkOnLaunch': false,
      examSortPreferenceKey: ExamSort.yearAsc.name,
    });
    final prefs = await SharedPreferences.getInstance();
    final knowledge = KnowledgeProvider(
      storage: MemoryKnowledgeStorage(),
      parser: KnowledgePointParser(),
      progressStorage: MemoryKnowledgeProgressStorage(),
      seedService: KnowledgeSeedService.none(),
    );
    await knowledge.load();
    await knowledge.importMarkdown(
      fileName: 'review.md',
      text: sampleReviewMarkdown,
    );
    final examBank = ExamBankProvider(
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
    await examBank.answer('2025-07', ['C']);
    final update = UpdateProvider(
      service: UpdateService(gateway: FakeUpdateGateway()),
      prefs: prefs,
    );
    await update.load();

    var legacyDeleted = false;

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<KnowledgeProvider>.value(value: knowledge),
          ChangeNotifierProvider<ExamBankProvider>.value(value: examBank),
          ChangeNotifierProvider<UpdateProvider>.value(value: update),
        ],
        child: MaterialApp(
          home: SettingsPage(
            deleteLegacyRecords: () async {
              legacyDeleted = true;
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('已做 1'), findsOneWidget);
    expect(find.textContaining('错题 0'), findsOneWidget);
    expect(find.textContaining('覆盖 1 / 3'), findsOneWidget);

    await tester.tap(find.text('清空全部数据'));
    await tester.pumpAndSettle();
    expect(find.text('清空全部数据？'), findsOneWidget);

    await tester.tap(find.text('继续'));
    await tester.pumpAndSettle();
    expect(find.text('再次确认'), findsOneWidget);

    await tester.tap(find.text('清空'));
    await tester.pumpAndSettle();

    expect(examBank.progressFor('2025-07').isAnswered, isFalse);
    expect(legacyDeleted, isTrue);

    expect(prefs.getString(examSortPreferenceKey), ExamSort.yearAsc.name);
  });
}
