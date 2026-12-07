import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:one_page_politics/models/exam_record.dart';
import 'package:one_page_politics/widgets/exam_record_dialog.dart';

void main() {
  testWidgets('新增真题不显示也不写入条目关联', (tester) async {
    ExamRecord? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              saved = await showExamRecordDialog(context);
            },
            child: const Text('打开'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    expect(find.textContaining('关联错题'), findsNothing);

    await tester.enterText(find.byType(TextField).first, '2026 真题');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.title, '2026 真题');
    expect(saved!.linkedWrongItemIds, isEmpty);
    expect(saved!.totalScore, 0);
  });

  testWidgets('编辑旧记录时清除遗留的条目关联', (tester) async {
    final existing = ExamRecord(
      id: 'r1',
      title: '旧卷',
      date: DateTime(2026, 12, 1),
      createdAt: DateTime(2026, 12, 1, 10),
      singleCorrect: 10,
      multiCorrect: 8,
      linkedWrongItemIds: const ['legacy-item'],
    );
    ExamRecord? saved;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              saved = await showExamRecordDialog(context, existing: existing);
            },
            child: const Text('打开'),
          ),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.id, 'r1');
    expect(saved!.title, '旧卷');
    expect(saved!.totalScore, 26);
    expect(saved!.linkedWrongItemIds, isEmpty);
  });
}
