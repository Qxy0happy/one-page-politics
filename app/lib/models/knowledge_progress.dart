/// 知识点的阅读进度与标星；ID 为原稿编号 `NNN`，与 549 条目进度完全分离。
library;

class KnowledgeProgress {
  const KnowledgeProgress({
    required this.id,
    this.isRead = false,
    this.isStarred = false,
    this.reviewCount = 0,
  });

  final String id;
  final bool isRead;
  final bool isStarred;
  final int reviewCount;

  KnowledgeProgress copyWith({
    bool? isRead,
    bool? isStarred,
    int? reviewCount,
  }) {
    return KnowledgeProgress(
      id: id,
      isRead: isRead ?? this.isRead,
      isStarred: isStarred ?? this.isStarred,
      reviewCount: reviewCount ?? this.reviewCount,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'isRead': isRead,
    'isStarred': isStarred,
    'reviewCount': reviewCount,
  };

  factory KnowledgeProgress.fromJson(Map<String, dynamic> json) {
    return KnowledgeProgress(
      id: json['id'] as String? ?? '',
      isRead: json['isRead'] as bool? ?? false,
      isStarred: json['isStarred'] as bool? ?? false,
      reviewCount: json['reviewCount'] as int? ?? 0,
    );
  }
}
