import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/exam_progress.dart';
import 'package:one_page_politics/providers/exam_bank_provider.dart';
import 'package:one_page_politics/services/exam_bank_seed_service.dart';

import 'support/exam_fixtures.dart';

Map<String, String> _assets() => {
  ExamBankSeedService.indexKey: '# 题库索引\n\n- 2025.md\n',
  '${ExamBankSeedService.assetDirectory}2025.md': examFile(
    blocks: [examBlock()],
  ),
};

ExamBankProvider _provider(
  Map<String, String> assets, {
  MemoryExamProgressStorage? progressStorage,
}) {
  return ExamBankProvider(
    seedService: ExamBankSeedService(
      loadAsset: (key) async {
        final text = assets[key];
        if (text == null) throw StateError('缺少 asset：$key');
        return text;
      },
    ),
    progressStorage: progressStorage ?? MemoryExamProgressStorage(),
  );
}

void main() {
  test('加载有效题库', () async {
    final provider = _provider(_assets());

    await provider.load();

    expect(provider.loading, isFalse);
    expect(provider.error, isNull);
    expect(provider.questions, hasLength(1));
  });

  test('按知识点反查与映射集合', () async {
    final provider = _provider(_assets());
    await provider.load();

    expect(provider.questionsForPoint('003').map((question) => question.id), [
      '2025-07',
    ]);
    expect(provider.questionsForPoint('999'), isEmpty);
    expect(provider.mappedKpIds, containsAll(['003', '012']));
  });

  test('解析失败时不暴露半套题目', () async {
    final provider = _provider({
      ExamBankSeedService.indexKey: '# 题库索引\n\n- 2025.md\n',
      '${ExamBankSeedService.assetDirectory}2025.md': examFile(
        blocks: [examBlock(answer: null)],
      ),
    });

    await provider.load();

    expect(provider.questions, isEmpty);
    expect(provider.error, contains('缺少答案'));
  });

  test('索引缺失时报错', () async {
    final provider = _provider(const {});

    await provider.load();

    expect(provider.questions, isEmpty);
    expect(provider.error, contains('无法读取题库索引'));
  });

  test('作答、重做与统计', () async {
    final provider = _provider(_assets());
    await provider.load();

    await provider.answer('2025-07', ['A']);
    expect(provider.statusFor('2025-07'), ExamAnswerStatus.wrong);
    expect(provider.progressFor('2025-07').wrongCount, 1);
    expect(provider.doneCount, 1);
    expect(provider.correctCount, 0);
    expect(provider.accuracy, 0);

    await provider.answer('2025-07', ['C']);
    expect(provider.statusFor('2025-07'), ExamAnswerStatus.correct);
    expect(provider.progressFor('2025-07').wrongCount, 1);
    expect(provider.correctCount, 1);
    expect(provider.accuracy, 1);
  });

  test('标星、清空与重启恢复', () async {
    final storage = MemoryExamProgressStorage();
    final provider = _provider(_assets(), progressStorage: storage);
    await provider.load();

    await provider.toggleStar('2025-07');
    expect(provider.isStarred('2025-07'), isTrue);

    final restored = _provider(_assets(), progressStorage: storage);
    await restored.load();
    expect(restored.isStarred('2025-07'), isTrue);

    await restored.clearProgress();
    expect(restored.isStarred('2025-07'), isFalse);

    final cleared = _provider(_assets(), progressStorage: storage);
    await cleared.load();
    expect(cleared.progressFor('2025-07').isAnswered, isFalse);
  });
}
