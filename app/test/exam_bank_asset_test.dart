import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/services/exam_bank_seed_service.dart';

void main() {
  test('内置 2026 样题可解析', () async {
    final service = ExamBankSeedService(
      loadAsset: (key) => File(key).readAsString(),
    );

    final result = await service.load();

    expect(result.errors, isEmpty);
    expect(result.questions.map((question) => question.id), [
      '2026-01',
      '2026-17',
    ]);
    expect(result.questions.first.answer, ['A']);
    expect(result.questions.last.answer, ['B', 'D']);
  });
}
