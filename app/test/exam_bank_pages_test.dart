import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/models/exam_progress.dart';
import 'package:one_page_politics/pages/exam/exam_bank_page.dart';
import 'package:one_page_politics/pages/exam/exam_question_page.dart';
import 'package:one_page_politics/providers/exam_bank_provider.dart';
import 'package:one_page_politics/providers/knowledge_provider.dart';
import 'package:one_page_politics/services/exam_bank_seed_service.dart';
import 'package:one_page_politics/services/knowledge_point_parser.dart';
import 'package:one_page_politics/services/knowledge_seed_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
              examBlock(id: '2025-07'),
              examBlock(
                id: '2025-17',
                metadata: '`多选` · `史纲` · `未归类`',
                answer: '> 答案：AB',
              ),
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

Future<ExamBankProvider> _loadedSortableProvider() async {
  final provider = ExamBankProvider(
    seedService: ExamBankSeedService(
      loadAsset: (key) async {
        if (key == ExamBankSeedService.indexKey) {
          return '# 题库索引\n\n- 2024.md\n- 2025.md\n';
        }
        if (key == '${ExamBankSeedService.assetDirectory}2024.md') {
          return examFile(
            header: '# 2024 真题 · 精选',
            blocks: [
              examBlock(
                id: '2024-01',
                metadata: '`单选` · `时政` · `未归类`',
                source: '> 来源：2024 真题第 1 题',
              ),
            ],
          );
        }
        if (key == '${ExamBankSeedService.assetDirectory}2025.md') {
          return examFile(
            blocks: [
              examBlock(),
              examBlock(
                id: '2025-17',
                metadata: '`多选` · `史纲` · `未归类` · `标签：史纲专题`',
                answer: '> 答案：AB',
              ),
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

void _useTallView(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

double _topOf(WidgetTester tester, String id) {
  return tester.getTopLeft(find.textContaining(id)).dy;
}

Widget _app(ExamBankProvider provider) {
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
    child: const MaterialApp(home: ExamBankPage()),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('列表、科目筛选、答题与详情', (tester) async {
    final provider = await _loadedProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-07'), findsOneWidget);
    expect(find.textContaining('2025-17'), findsOneWidget);

    final subjectChip = find.byKey(const Key('examSubjectFilter-shigang'));
    await tester.ensureVisible(subjectChip);
    await tester.tap(subjectChip);
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-07'), findsNothing);
    expect(find.textContaining('2025-17'), findsOneWidget);

    await tester.tap(find.textContaining('2025-17'));
    await tester.pumpAndSettle();

    expect(find.byType(ExamQuestionPage), findsOneWidget);
    expect(find.text('提交答案'), findsOneWidget);
    expect(find.text('答案：AB'), findsNothing);
    expect(find.text('解析摘要'), findsNothing);

    final optionA = find.text('A. 选项 A');
    await tester.ensureVisible(optionA);
    await tester.tap(optionA);
    await tester.pump();
    final optionB = find.text('B. 选项 B');
    await tester.ensureVisible(optionB);
    await tester.tap(optionB);
    await tester.pump();
    expect(find.byIcon(Icons.check_box), findsNWidgets(2));
    final submitButton = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(submitButton.onPressed, isNotNull);
    final submit = find.text('提交答案');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(provider.statusFor('2025-17'), ExamAnswerStatus.correct);

    expect(find.text('回答正确'), findsOneWidget);
    expect(find.text('答案：AB'), findsOneWidget);
    expect(find.text('解析摘要'), findsOneWidget);

    final original = find.text('解析原文');
    await tester.scrollUntilVisible(
      original,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(original);
    await tester.pumpAndSettle();
    expect(find.textContaining('这是原文第一段'), findsOneWidget);
  });

  testWidgets('做对与做错筛选', (tester) async {
    final provider = await _loadedProvider();
    await provider.answer('2025-07', ['C']);
    await provider.answer('2025-17', ['A']);

    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    final correct = find.byKey(const Key('examStatusFilter-correct'));
    await tester.ensureVisible(correct);
    await tester.tap(correct);
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-07'), findsOneWidget);
    expect(find.textContaining('2025-17'), findsNothing);

    final wrong = find.byKey(const Key('examStatusFilter-wrong'));
    await tester.ensureVisible(wrong);
    await tester.tap(wrong);
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-07'), findsNothing);
    expect(find.textContaining('2025-17'), findsOneWidget);

    await tester.tap(find.textContaining('2025-17'));
    await tester.pumpAndSettle();
    expect(find.text('累计答错 1 次'), findsOneWidget);
  });

  testWidgets('筛选无结果时给出空状态', (tester) async {
    final provider = await _loadedProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    final subjectChip = find.byKey(const Key('examSubjectFilter-shizheng'));
    await tester.ensureVisible(subjectChip);
    await tester.tap(subjectChip);
    await tester.pumpAndSettle();

    expect(find.text('没有符合筛选的真题'), findsOneWidget);
  });

  testWidgets('已映射与未归类筛选', (tester) async {
    final provider = await _loadedProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    final mapped = find.byKey(const Key('examMappingFilter-mapped'));
    await tester.ensureVisible(mapped);
    await tester.tap(mapped);
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-07'), findsOneWidget);
    expect(find.textContaining('2025-17'), findsNothing);

    final unmapped = find.byKey(const Key('examMappingFilter-unmapped'));
    await tester.ensureVisible(unmapped);
    await tester.tap(unmapped);
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-07'), findsNothing);
    expect(find.textContaining('2025-17'), findsOneWidget);
  });

  testWidgets('标签筛选', (tester) async {
    final provider = await _loadedProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    final tagChip = find.byKey(const Key('examTagFilter-墓碑词'));
    await tester.ensureVisible(tagChip);
    await tester.tap(tagChip);
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-07'), findsOneWidget);
    expect(find.textContaining('2025-17'), findsNothing);

    final allTags = find.byKey(const Key('examTagFilter-all'));
    await tester.ensureVisible(allTags);
    await tester.tap(allTags);
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-17'), findsOneWidget);
  });

  testWidgets('上滑后摘要与筛选移出，AppBar 保持', (tester) async {
    tester.view.physicalSize = const Size(500, 320);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final provider = await _loadedProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    final summary = find.textContaining('正确率', skipOffstage: false);
    expect(tester.getTopLeft(summary).dy, greaterThan(0));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -200));
    await tester.pumpAndSettle();

    expect(tester.getBottomLeft(summary).dy, lessThan(0));
    expect(find.text('真题'), findsOneWidget);
  });

  testWidgets('答题使筛选不再命中时仍按进入时快照切换', (tester) async {
    final provider = await _loadedProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    final unseen = find.byKey(const Key('examStatusFilter-unseen'));
    await tester.ensureVisible(unseen);
    await tester.tap(unseen);
    await tester.pumpAndSettle();
    expect(find.textContaining('2025-07'), findsOneWidget);

    await tester.tap(find.textContaining('2025-07'));
    await tester.pumpAndSettle();

    final optionC = find.text('C. 选项 C');
    await tester.ensureVisible(optionC);
    await tester.tap(optionC);
    await tester.pump();
    final submit = find.text('提交答案');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(provider.statusFor('2025-07'), ExamAnswerStatus.correct);

    await tester.fling(
      find.byKey(const Key('examQuestionPager')),
      const Offset(-400, 0),
      1500,
    );
    await tester.pumpAndSettle();
    expect(find.text('2025-17'), findsOneWidget);
  });

  testWidgets('排序按钮默认年份新→旧，可切换并持久化', (tester) async {
    _useTallView(tester);
    final provider = await _loadedSortableProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    expect(find.text('排序：年份新→旧'), findsOneWidget);
    expect(_topOf(tester, '2025-07'), lessThan(_topOf(tester, '2025-17')));
    expect(_topOf(tester, '2025-17'), lessThan(_topOf(tester, '2024-01')));

    await tester.tap(find.byKey(const Key('examSortButton')));
    await tester.pumpAndSettle();
    for (final sort in ExamSort.values) {
      expect(find.byKey(Key('examSortOption-${sort.name}')), findsOneWidget);
    }

    await tester.tap(find.byKey(const Key('examSortOption-yearAsc')));
    await tester.pumpAndSettle();

    expect(find.text('排序：年份旧→新'), findsOneWidget);
    expect(_topOf(tester, '2024-01'), lessThan(_topOf(tester, '2025-07')));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(examSortPreferenceKey), ExamSort.yearAsc.name);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();
    expect(find.text('排序：年份旧→新'), findsOneWidget);
  });

  testWidgets('已保存排序启动生效，无法识别时回退默认', (tester) async {
    _useTallView(tester);
    SharedPreferences.setMockInitialValues({
      examSortPreferenceKey: ExamSort.yearAsc.name,
    });
    final provider = await _loadedSortableProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    expect(find.text('排序：年份旧→新'), findsOneWidget);
    expect(_topOf(tester, '2024-01'), lessThan(_topOf(tester, '2025-07')));

    await tester.pumpWidget(const SizedBox.shrink());
    SharedPreferences.setMockInitialValues({examSortPreferenceKey: 'unknown'});
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();
    expect(find.text('排序：年份新→旧'), findsOneWidget);
  });

  testWidgets('筛选与排序结果成为答题页滑动序列', (tester) async {
    _useTallView(tester);
    final provider = await _loadedSortableProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('examSortButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('examSortOption-yearAsc')));
    await tester.pumpAndSettle();

    final unmapped = find.byKey(const Key('examMappingFilter-unmapped'));
    await tester.ensureVisible(unmapped);
    await tester.tap(unmapped);
    await tester.pumpAndSettle();

    expect(find.textContaining('2025-07'), findsNothing);
    final firstCard = find.textContaining('2024-01');
    await tester.ensureVisible(firstCard);
    await tester.pumpAndSettle();
    await tester.tap(firstCard);
    await tester.pumpAndSettle();

    final page = tester.widget<ExamQuestionPage>(find.byType(ExamQuestionPage));
    expect(page.questions.map((question) => question.id), [
      '2024-01',
      '2025-17',
    ]);
    expect(page.initialIndex, 0);
  });

  testWidgets('状态排序随答题进度实时重排', (tester) async {
    _useTallView(tester);
    final provider = await _loadedSortableProvider();
    await tester.pumpWidget(_app(provider));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('examSortButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('examSortOption-wrongFirst')));
    await tester.pumpAndSettle();
    expect(find.text('排序：错题优先'), findsOneWidget);

    await provider.answer('2025-17', ['A']);
    await tester.pumpAndSettle();

    expect(_topOf(tester, '2025-17'), lessThan(_topOf(tester, '2025-07')));
  });
}
