/// 单题进度：与知识点进度独立，ID 为 `YYYY-NN`。
library;

enum ExamAnswerStatus { unseen, correct, wrong }

extension ExamAnswerStatusX on ExamAnswerStatus {
  String get label => switch (this) {
    ExamAnswerStatus.unseen => '未做',
    ExamAnswerStatus.correct => '做对',
    ExamAnswerStatus.wrong => '做错',
  };
}

class ExamProgress {
  const ExamProgress({
    required this.id,
    this.selected = const [],
    this.correct = false,
    this.wrongCount = 0,
    this.starred = false,
    this.answeredAt,
  });

  final String id;
  final List<String> selected;
  final bool correct;
  final int wrongCount;
  final bool starred;
  final DateTime? answeredAt;

  static const _unset = Object();

  /// 以作答时间判定；仅标星但未作答仍为未做。
  bool get isAnswered => answeredAt != null;

  ExamAnswerStatus get status => !isAnswered
      ? ExamAnswerStatus.unseen
      : correct
      ? ExamAnswerStatus.correct
      : ExamAnswerStatus.wrong;

  ExamProgress copyWith({
    List<String>? selected,
    bool? correct,
    int? wrongCount,
    bool? starred,
    Object? answeredAt = _unset,
  }) {
    return ExamProgress(
      id: id,
      selected: selected ?? this.selected,
      correct: correct ?? this.correct,
      wrongCount: wrongCount ?? this.wrongCount,
      starred: starred ?? this.starred,
      answeredAt: identical(answeredAt, _unset)
          ? this.answeredAt
          : answeredAt as DateTime?,
    );
  }

  Map<String, dynamic> toJson() => {
    'selected': selected,
    'correct': correct,
    'wrongCount': wrongCount,
    'starred': starred,
    'answeredAt': answeredAt?.toIso8601String(),
  };

  factory ExamProgress.fromJson(Map<String, dynamic> json) {
    return ExamProgress(
      id: json['id'] as String? ?? '',
      selected:
          (json['selected'] as List?)?.whereType<String>().toList(
            growable: false,
          ) ??
          const [],
      correct: json['correct'] as bool? ?? false,
      wrongCount: json['wrongCount'] as int? ?? 0,
      starred: json['starred'] as bool? ?? false,
      answeredAt: DateTime.tryParse(json['answeredAt'] as String? ?? ''),
    );
  }
}
