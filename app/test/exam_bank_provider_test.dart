import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/exam_progress.dart';
import 'package:one_page_politics/models/exam_question.dart';
import 'package:one_page_politics/providers/exam_bank_provider.dart';
import 'package:one_page_politics/services/exam_bank_seed_service.dart';
import 'package:one_page_politics/services/progress_persistence.dart';

import 'support/exam_fixtures.dart';

Map<String, String> _assets() => {
  ExamBankSeedService.indexKey: '# 题库索引\n\n- 2025.md\n',
  '${ExamBankSeedService.assetDirectory}2025.md': examFile(
    blocks: [examBlock()],
  ),
};

Map<String, String> _mixedAssets() => {
  ExamBankSeedService.indexKey: '# 题库索引\n\n- 2024.md\n- 2025.md\n',
  '${ExamBankSeedService.assetDirectory}2024.md': examFile(
    header: '# 2024 真题 · 精选',
    blocks: [examBlock(id: '2024-01', metadata: '`单选` · `时政` · `未归类`')],
  ),
  '${ExamBankSeedService.assetDirectory}2025.md': examFile(
    blocks: [
      examBlock(),
      examBlock(
        id: '2025-17',
        metadata: '`多选` · `史纲` · `未归类` · `标签：史纲专题`',
        answer: '> 答案：AB',
      ),
    ],
  ),
};

ExamBankProvider _provider(
  Map<String, String> assets, {
  ProgressStorage<ExamProgress>? progressStorage,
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

/// 首次写入被闸门挂起，用于验证并发操作按顺序落盘。
class _GatedStorage implements ProgressStorage<ExamProgress> {
  final Completer<void> gate = Completer<void>();
  Map<String, ExamProgress>? saved;
  int saveCalls = 0;

  @override
  Future<Map<String, ExamProgress>> load() async => saved ?? const {};

  @override
  Future<void> save(Map<String, ExamProgress> progress) async {
    saveCalls++;
    if (saveCalls == 1) await gate.future;
    saved = Map.of(progress);
  }

  @override
  Future<void> clear() async {
    saved = null;
  }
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

  test('解析失败时不暴露半套真题', () async {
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

  test('年份、科目与题型筛选', () async {
    final provider = _provider(_mixedAssets());
    await provider.load();

    expect(provider.filtered(year: 2024).map((question) => question.id), [
      '2024-01',
    ]);
    expect(provider.filtered(year: 2025).map((question) => question.id), [
      '2025-07',
      '2025-17',
    ]);
    expect(
      provider
          .filtered(subject: ExamSubject.shigang)
          .map((question) => question.id),
      ['2025-17'],
    );
    expect(
      provider.filtered(type: ExamType.multiple).map((question) => question.id),
      ['2025-17'],
    );
  });

  test('状态、映射与标签筛选及计数', () async {
    final provider = _provider(_mixedAssets());
    await provider.load();
    await provider.answer('2025-07', ['C']);
    await provider.answer('2025-17', ['A']);
    await provider.toggleStar('2024-01');

    expect(
      provider
          .filtered(status: ExamStatusFilter.correct)
          .map((question) => question.id),
      ['2025-07'],
    );
    expect(
      provider
          .filtered(status: ExamStatusFilter.wrong)
          .map((question) => question.id),
      ['2025-17'],
    );
    expect(
      provider
          .filtered(status: ExamStatusFilter.starred)
          .map((question) => question.id),
      ['2024-01'],
    );
    expect(provider.mappedQuestionCount, 1);
    expect(provider.unmappedQuestionCount, 2);
    expect(
      provider
          .filtered(mapping: ExamMappingFilter.mapped)
          .map((question) => question.id),
      ['2025-07'],
    );
    expect(
      provider
          .filtered(mapping: ExamMappingFilter.unmapped)
          .map((question) => question.id),
      ['2025-17', '2024-01'],
    );
    expect(provider.filtered(tag: '史纲专题').map((question) => question.id), [
      '2025-17',
    ]);
  });

  test('多个筛选条件叠加', () async {
    final provider = _provider(_mixedAssets());
    await provider.load();
    await provider.answer('2025-17', ['A']);

    final result = provider.filtered(
      year: 2025,
      subject: ExamSubject.shigang,
      type: ExamType.multiple,
      status: ExamStatusFilter.wrong,
      mapping: ExamMappingFilter.unmapped,
      tag: '史纲专题',
    );

    expect(result.map((question) => question.id), ['2025-17']);
  });

  test('排序预设：年份方向、状态优先与组内顺序', () async {
    final provider = _provider(_mixedAssets());
    await provider.load();

    expect(
      provider.filtered(sort: ExamSort.yearDesc).map((question) => question.id),
      ['2025-07', '2025-17', '2024-01'],
    );
    expect(
      provider.filtered(sort: ExamSort.yearAsc).map((question) => question.id),
      ['2024-01', '2025-07', '2025-17'],
    );

    await provider.answer('2025-07', ['A']);
    expect(
      provider
          .filtered(sort: ExamSort.wrongFirst)
          .map((question) => question.id),
      ['2025-07', '2025-17', '2024-01'],
    );
    expect(
      provider
          .filtered(sort: ExamSort.unseenFirst)
          .map((question) => question.id),
      ['2025-17', '2024-01', '2025-07'],
    );

    await provider.toggleStar('2024-01');
    expect(
      provider
          .filtered(sort: ExamSort.starredFirst)
          .map((question) => question.id),
      ['2024-01', '2025-07', '2025-17'],
    );
  });

  test('错题优先同组按年份题号，不按错误次数', () async {
    final provider = _provider(_mixedAssets());
    await provider.load();
    await provider.answer('2025-17', ['A']);
    await provider.answer('2025-17', ['A']);
    await provider.answer('2025-07', ['A']);

    expect(provider.progressFor('2025-17').wrongCount, 2);
    expect(
      provider
          .filtered(sort: ExamSort.wrongFirst)
          .map((question) => question.id),
      ['2025-07', '2025-17', '2024-01'],
    );
  });

  test('筛选结果按排序预设重排', () async {
    final provider = _provider(_mixedAssets());
    await provider.load();

    expect(
      provider
          .filtered(mapping: ExamMappingFilter.unmapped, sort: ExamSort.yearAsc)
          .map((question) => question.id),
      ['2024-01', '2025-17'],
    );
    expect(
      provider
          .filtered(
            mapping: ExamMappingFilter.unmapped,
            sort: ExamSort.yearDesc,
          )
          .map((question) => question.id),
      ['2025-17', '2024-01'],
    );
  });

  test('读取排序偏好时回退默认值', () {
    expect(examSortFromName('yearAsc'), ExamSort.yearAsc);
    expect(examSortFromName('unknown'), ExamSort.yearDesc);
    expect(examSortFromName(null), ExamSort.yearDesc);
  });

  test('标星未作答仍为未做', () async {
    final provider = _provider(_assets());
    await provider.load();

    await provider.toggleStar('2025-07');

    expect(provider.statusFor('2025-07'), ExamAnswerStatus.unseen);
    expect(provider.doneCount, 0);
    expect(
      provider
          .filtered(status: ExamStatusFilter.unseen)
          .map((question) => question.id),
      ['2025-07'],
    );
  });

  test('题库之外的孤儿进度不影响统计', () async {
    final storage = MemoryExamProgressStorage()
      ..saved = {
        '1999-99': ExamProgress(
          id: '1999-99',
          correct: true,
          answeredAt: DateTime(2020),
        ),
      };
    final provider = _provider(_assets(), progressStorage: storage);

    await provider.load();

    expect(provider.questions, hasLength(1));
    expect(provider.doneCount, 0);
    expect(provider.correctCount, 0);
    expect(provider.wrongCount, 0);
    expect(provider.accuracy, 0);
  });

  test('连续写入串行化，保留各次操作', () async {
    final storage = _GatedStorage();
    final provider = _provider(_assets(), progressStorage: storage);
    await provider.load();

    final star = provider.toggleStar('2025-07');
    final answer = provider.answer('2025-07', ['C']);
    storage.gate.complete();
    await Future.wait([star, answer]);

    expect(storage.saveCalls, 2);
    final saved = storage.saved!['2025-07']!;
    expect(saved.starred, isTrue);
    expect(saved.isAnswered, isTrue);
    expect(saved.correct, isTrue);
  });

  test('清空与写入串行化，清空后不回写旧进度', () async {
    final storage = _GatedStorage();
    final provider = _provider(_assets(), progressStorage: storage);
    await provider.load();

    final star = provider.toggleStar('2025-07');
    final clear = provider.clearProgress();
    storage.gate.complete();
    await Future.wait([star, clear]);

    expect(storage.saved, isNull);
  });
}
