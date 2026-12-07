import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/services/exam_bank_seed_service.dart';

import 'support/exam_fixtures.dart';

ExamBankSeedService _service(Map<String, String> assets) {
  return ExamBankSeedService(
    loadAsset: (key) async {
      final text = assets[key];
      if (text == null) throw StateError('缺少 asset：$key');
      return text;
    },
  );
}

void main() {
  const indexKey = ExamBankSeedService.indexKey;
  const directory = ExamBankSeedService.assetDirectory;

  test('按索引加载多年份题目', () async {
    final assets = {
      indexKey: '# 题库索引\n\n- 2025.md\n- 2003.md\n',
      '${directory}2025.md': examFile(blocks: [examBlock()]),
      '${directory}2003.md': examFile(
        header: '# 2003 真题 · 精选',
        blocks: [
          examBlock(
            id: '2003-16',
            metadata: '`多选` · `马原` · `未归类`',
            options: '- A. 甲\n- B. 乙\n- C. 丙\n- D. 丁\n- E. 戊',
            answer: '> 答案：ABCE',
            analysis: null,
          ),
        ],
      ),
    };

    final result = await _service(assets).load();

    expect(result.isValid, isTrue);
    expect(result.questions.map((question) => question.id), [
      '2025-07',
      '2003-16',
    ]);
  });

  test('索引缺失、空索引、坏索引行、缺文件分别报错', () async {
    final missingIndex = await _service(const {}).load();
    expect(missingIndex.errors.single.message, contains('无法读取题库索引'));

    final emptyIndex = await _service({indexKey: '# 题库索引\n'}).load();
    expect(emptyIndex.errors.single.message, contains('题库索引为空'));

    final badLine = await _service({indexKey: '# 题库索引\n\n- 2025\n'}).load();
    expect(badLine.errors.single.message, contains('无法识别的索引行'));

    final missingFile = await _service({indexKey: '# 题库索引\n\n- 2025.md\n'})
        .load();
    expect(missingFile.errors.single.message, contains('无法读取题目文件'));
  });

  test('文件头年份不一致会报错', () async {
    final assets = {
      indexKey: '# 题库索引\n\n- 2025.md\n',
      '${directory}2025.md': examFile(
        header: '# 2024 真题 · 精选',
        blocks: [examBlock()],
      ),
    };

    final result = await _service(assets).load();

    expect(result.errors.map((error) => error.message).join(), contains('不一致'));
  });

  test('索引重复年份报错', () async {
    final assets = {
      indexKey: '# 题库索引\n\n- 2025.md\n- 2025.md\n',
      '${directory}2025.md': examFile(blocks: [examBlock()]),
    };

    final result = await _service(assets).load();

    expect(
      result.errors.map((error) => error.message).join(),
      contains('重复年份'),
    );
  });

  test('一个文件坏不影响另一个文件的有效题目', () async {
    final assets = {
      indexKey: '# 题库索引\n\n- 2025.md\n- 2024.md\n',
      '${directory}2025.md': examFile(blocks: [examBlock()]),
      '${directory}2024.md': examFile(
        header: '# 2024 真题 · 精选',
        blocks: [
          examBlock(
            id: '2024-07',
            metadata: '`单选` · `马原` · `未归类`',
            answer: '> 答案：E',
          ),
        ],
      ),
    };

    final result = await _service(assets).load();

    expect(result.questions.map((question) => question.id), ['2025-07']);
    expect(result.errors, isNotEmpty);
  });
}
