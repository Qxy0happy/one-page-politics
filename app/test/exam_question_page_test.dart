import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/models/exam_question.dart';
import 'package:one_page_politics/pages/exam/exam_question_page.dart';
import 'package:one_page_politics/providers/exam_bank_provider.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/services/exam_bank_seed_service.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_seed_service.dart';
import 'package:provider/provider.dart';

import 'support/exam_fixtures.dart';
import 'support/knowledge_fixtures.dart';

Future<ExamBankProvider> _loadedProvider() async {
  final provider = ExamBankProvider(
    seedService: ExamBankSeedService(
      loadAsset: (key) async {
        if (key == ExamBankSeedService.indexKey) {
          return '# 题库索引\n\n- 2025.md\n';
        }
        if (key == '${ExamBankSeedService.assetDirectory}2025.md') {
          return examFile(
            blocks: [
              examBlock(id: '2025-01', answer: '> 答案：A'),
              examBlock(id: '2025-02', stem: '第二题题干。', answer: '> 答案：B'),
              examBlock(id: '2025-03', stem: '第三题题干。', answer: '> 答案：A'),
            ],
          );
        }
        throw StateError('缺少 asset：$key');
      },
    ),
    progressStorage: MemoryExamProgressStorage(),
  );
  await provider.load();
  return provider;
}

Widget _app(
  ExamBankProvider provider, {
  int initialIndex = 0,
  List<ExamQuestion>? questions,
}) {
  final knowledge = KnowledgeProvider(
    storage: MemoryKnowledgeStorage(),
    parser: KnowledgePointParser(),
    progressStorage: MemoryKnowledgeProgressStorage(),
    seedService: KnowledgeSeedService.none(),
  );
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<ExamBankProvider>.value(value: provider),
      ChangeNotifierProvider<KnowledgeProvider>.value(value: knowledge),
    ],
    child: MaterialApp(
      home: ExamQuestionPage(
        questions: questions ?? provider.questions,
        initialIndex: initialIndex,
      ),
    ),
  );
}

Future<void> _fling(WidgetTester tester, double dx) async {
  await tester.fling(
    find.byKey(const Key('examQuestionPager')),
    Offset(dx, 0),
    1500,
  );
  await tester.pumpAndSettle();
}

Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  testWidgets('未作答锁定向下一道，答题后可左右切换且重做重新锁定', (tester) async {
    final provider = await _loadedProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    expect(find.text('2025-01'), findsOneWidget);

    await _fling(tester, -400);
    await _fling(tester, 400);
    expect(find.text('2025-01'), findsOneWidget);

    await _tapVisible(tester, find.text('A. 选项 A'));
    await _tapVisible(tester, find.text('提交答案'));
    await tester.pumpAndSettle();

    expect(find.text('回答正确'), findsOneWidget);
    expect(find.text('左右滑动切换题目'), findsOneWidget);

    await _fling(tester, -400);
    expect(find.text('2025-02'), findsOneWidget);
    expect(find.text('左右滑动切换题目'), findsNothing);

    // 当前题未作答，向下一道锁定。
    await _fling(tester, -400);
    expect(find.text('2025-02'), findsOneWidget);

    // 向上一道始终可滑。
    await _fling(tester, 400);
    expect(find.text('2025-01'), findsOneWidget);
    expect(find.text('左右滑动切换题目'), findsNothing);

    // 重做中按未作答处理，重新提交后恢复向下一道。
    await _tapVisible(tester, find.text('重做'));
    expect(find.text('提交答案'), findsOneWidget);
    await _fling(tester, -400);
    expect(find.text('2025-01'), findsOneWidget);

    await _tapVisible(tester, find.text('A. 选项 A'));
    await _tapVisible(tester, find.text('提交答案'));
    await tester.pumpAndSettle();
    await _fling(tester, -400);
    expect(find.text('2025-02'), findsOneWidget);
  });

  testWidgets('本次会话保留未提交选项与重做状态', (tester) async {
    final provider = await _loadedProvider();
    await provider.answer('2025-01', ['A']);
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    await _fling(tester, -400);
    expect(find.text('2025-02'), findsOneWidget);

    await _tapVisible(tester, find.text('B. 选项 B'));
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);

    await _fling(tester, 400);
    expect(find.text('2025-01'), findsOneWidget);
    await _fling(tester, -400);
    expect(find.text('2025-02'), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
    expect(find.text('提交答案'), findsOneWidget);

    await _fling(tester, 400);
    expect(find.text('2025-01'), findsOneWidget);
    await _tapVisible(tester, find.text('重做'));
    expect(find.text('提交答案'), findsOneWidget);
    await _fling(tester, -400);
    expect(find.text('2025-01'), findsOneWidget);
  });

  testWidgets('首尾不循环且向上一道始终可滑', (tester) async {
    final provider = await _loadedProvider();
    await provider.answer('2025-03', ['A']);
    await tester.pumpWidget(_app(provider, initialIndex: 2));
    await tester.pumpAndSettle();

    expect(find.text('2025-03'), findsOneWidget);
    await _fling(tester, -400);
    expect(find.text('2025-03'), findsOneWidget);

    await _fling(tester, 400);
    expect(find.text('2025-02'), findsOneWidget);
    await _fling(tester, 400);
    expect(find.text('2025-01'), findsOneWidget);
    await _fling(tester, 400);
    expect(find.text('2025-01'), findsOneWidget);
  });

  testWidgets('进入已作答题目不提示，提交后只提示一次', (tester) async {
    final provider = await _loadedProvider();
    await provider.answer('2025-01', ['A']);
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    expect(find.text('回答正确'), findsOneWidget);
    expect(find.text('左右滑动切换题目'), findsNothing);

    await _tapVisible(tester, find.text('重做'));
    await _tapVisible(tester, find.text('A. 选项 A'));
    await _tapVisible(tester, find.text('提交答案'));
    await tester.pumpAndSettle();
    expect(find.text('左右滑动切换题目'), findsOneWidget);
  });

  testWidgets('只有一道题时不显示滑动提示', (tester) async {
    final provider = await _loadedProvider();
    await tester.pumpWidget(
      _app(provider, questions: [provider.questions.first]),
    );
    await tester.pumpAndSettle();

    await _tapVisible(tester, find.text('A. 选项 A'));
    await _tapVisible(tester, find.text('提交答案'));
    await tester.pumpAndSettle();
    expect(find.text('左右滑动切换题目'), findsNothing);
  });
}
