import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/knowledge_point.dart';

void main() {
  const sample = KnowledgePoint(
    id: '095',
    title: '高质量发展',
    subject: KnowledgeSubject.qita,
    pageStart: 35,
    pageEnd: 36,
    titleNote: '取自目录。',
    sourceNote: '原稿说明。',
    intro: [
      KnowledgeParagraph(
        spans: [
          KnowledgeSpan(text: '推动'),
          KnowledgeSpan(text: '高质量', color: KnowledgeColor.red),
          KnowledgeSpan(text: '发展'),
        ],
      ),
      KnowledgeParagraph(
        isImage: true,
        spans: [KnowledgeSpan(text: '[图] 高质量发展')],
      ),
    ],
    subPoints: [
      KnowledgeSubPoint(
        id: '095.1',
        title: '必由之路',
        body: [
          KnowledgeParagraph(
            spans: [
              KnowledgeSpan(text: '高', color: KnowledgeColor.blue),
              KnowledgeSpan(text: '水平科技自立自强'),
            ],
          ),
        ],
      ),
    ],
  );

  test('知识点 JSON 往返保留颜色、页码与子知识点', () {
    final decoded = jsonDecode(jsonEncode(sample.toJson()));
    final restored = KnowledgePoint.fromJson(decoded as Map<String, dynamic>);

    expect(restored.toJson(), sample.toJson());
    expect(restored.subject, KnowledgeSubject.qita);
    expect(restored.pageStart, 35);
    expect(restored.pageEnd, 36);
    expect(restored.intro, hasLength(2));
    expect(restored.intro[1].isImage, isTrue);
    expect(restored.intro[0].spans[1].color, KnowledgeColor.red);
    expect(restored.subPoints.single.id, '095.1');
    expect(
      restored.subPoints.single.body.single.spans.first.color,
      KnowledgeColor.blue,
    );
  });

  test('页码标签覆盖单页、跨页与未知', () {
    expect(sample.pageLabel, 'p.35–36');
    expect(sample.copyWith(pageEnd: 35).pageLabel, 'p.35');
    expect(sample.copyWith(pageStart: null, pageEnd: null).pageLabel, '页码未知');
  });

  test('copyWith 只替换给定字段', () {
    final next = sample.copyWith(title: '新发展', pageEnd: null);

    expect(next.title, '新发展');
    expect(next.id, '095');
    expect(next.pageStart, 35);
    expect(next.pageEnd, isNull);
    expect(next.titleNote, '取自目录。');
    expect(next.subPoints, hasLength(1));
  });

  test('未知科目标签与颜色名返回空', () {
    expect(knowledgeSubjectForLabel('马原'), KnowledgeSubject.mayuan);
    expect(knowledgeSubjectForLabel('史纲'), KnowledgeSubject.shigang);
    expect(knowledgeSubjectForLabel('其他'), KnowledgeSubject.qita);
    expect(knowledgeSubjectForLabel('新思想'), isNull);
    expect(knowledgeColorForName('teal'), KnowledgeColor.teal);
    expect(knowledgeColorForName('yellow'), isNull);
  });
}
