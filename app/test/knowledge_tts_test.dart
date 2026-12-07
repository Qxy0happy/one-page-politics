import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/models/knowledge_point.dart';
import 'package:one_page_politics/services/knowledge_tts.dart';

void main() {
  test('按标题、导语、子知识点标题与正文的顺序拼接', () {
    const point = KnowledgePoint(
      id: '042',
      title: '社会基本矛盾',
      subject: KnowledgeSubject.mayuan,
      intro: [
        KnowledgeParagraph(
          spans: [
            KnowledgeSpan(text: '导语一', color: KnowledgeColor.red),
            KnowledgeSpan(text: '与后续'),
          ],
        ),
        KnowledgeParagraph(spans: [KnowledgeSpan(text: '导语二')]),
      ],
      subPoints: [
        KnowledgeSubPoint(
          id: '042.1',
          title: '生产力',
          body: [
            KnowledgeParagraph(spans: [KnowledgeSpan(text: '子正文一')]),
          ],
        ),
        KnowledgeSubPoint(
          id: '042.2',
          title: '生产关系',
          body: [
            KnowledgeParagraph(spans: [KnowledgeSpan(text: '子正文二')]),
            KnowledgeParagraph(spans: [KnowledgeSpan(text: '子正文三')]),
          ],
        ),
      ],
    );

    final entry = knowledgeTtsEntry(point);

    expect(entry.title, '知识点 042 · 社会基本矛盾');
    expect(entry.body, '导语一与后续\n导语二\n生产力\n子正文一\n生产关系\n子正文二\n子正文三');
    expect(entry.body, isNot(contains('red')));
  });

  test('没有正文的知识点只保留标题，图片占位不参与朗读', () {
    const point = KnowledgePoint(
      id: '037',
      title: '史纲整体脉络',
      subject: KnowledgeSubject.shigang,
      intro: [
        KnowledgeParagraph(
          isImage: true,
          spans: [KnowledgeSpan(text: '[图] 史纲整体脉络')],
        ),
      ],
    );

    final entry = knowledgeTtsEntry(point);

    expect(entry.title, '知识点 037 · 史纲整体脉络');
    expect(entry.body, isEmpty);
  });
}
