import 'package:flutter_test/flutter_test.dart';
import 'package:one_page_politics/services/exam_technique_rules.dart';

void main() {
  group('findTombstoneMatches', () {
    test('优先最长匹配且不重叠', () {
      final matches = findTombstoneMatches('自然而然');

      expect(matches, hasLength(1));
      expect(matches.single.word, '自然而然');
      expect(matches.single.start, 0);
      expect(matches.single.end, 4);
    });

    test('同一个词命中多个类别时全部列出', () {
      final matches = findTombstoneMatches('唯一');

      expect(matches, hasLength(1));
      expect(
        matches.single.categories.map((category) => category.name),
        containsAll(<String>['绝对化', '“一”字类']),
      );
    });

    test('相邻命中互不重叠且位置正确', () {
      const text = '一切始终完全';
      final matches = findTombstoneMatches(text);

      expect(matches.map((match) => match.word), <String>['一切', '始终', '完全']);
      for (final match in matches) {
        expect(text.substring(match.start, match.end), match.word);
      }
    });

    test('空文本与无命中返回空列表', () {
      expect(findTombstoneMatches(''), isEmpty);
      expect(findTombstoneMatches('马克思主义基本原理'), isEmpty);
    });

    test('决定仍命中，边界提示不要机械排除', () {
      final match = findTombstoneMatches('生产力决定生产关系').single;

      expect(match.word, '决定');
      expect(match.start, 3);
      expect(match.end, 5);
      expect(match.categories.single.name, '夸张／程度');
      expect(match.categories.single.boundary, contains('大量正确'));
    });
  });

  group('tombstoneMatchAt', () {
    test('命中区间内任意偏移返回同一匹配', () {
      const text = '生产力决定生产关系';

      expect(tombstoneMatchAt(text, 3)?.word, '决定');
      expect(tombstoneMatchAt(text, 4)?.word, '决定');
    });

    test('未命中、越界与空文本返回 null', () {
      const text = '生产力决定生产关系';

      expect(tombstoneMatchAt(text, 2), isNull);
      expect(tombstoneMatchAt(text, 5), isNull);
      expect(tombstoneMatchAt(text, -1), isNull);
      expect(tombstoneMatchAt(text, text.length), isNull);
      expect(tombstoneMatchAt('', 0), isNull);
    });
  });

  group('lastQuestionSentence', () {
    test('取最后一个非空句并保留标点', () {
      expect(
        lastQuestionSentence('材料很长。请说明资本技术构成与价值构成的关系？'),
        '请说明资本技术构成与价值构成的关系？',
      );
    });

    test('没有句末标点时返回整段', () {
      expect(lastQuestionSentence('没有句末标点'), '没有句末标点');
    });

    test('忽略尾部空白与空行', () {
      expect(lastQuestionSentence('第一句。\n第二句！\n\n  '), '第二句！');
      expect(lastQuestionSentence('   '), '');
    });

    test('分号不切分最后一句设问', () {
      expect(
        lastQuestionSentence('总述。变化的一个方面；还有和这个变化同时存在的另一个方面，这就是（ ）。'),
        '变化的一个方面；还有和这个变化同时存在的另一个方面，这就是（ ）。',
      );
    });
  });

  group('analyzeCopyMaterial', () {
    test('分句保留标点、忽略空行并区分可抄与需改写', () {
      final analysis = analyzeCopyMaterial('第一句没有规则。\n\n增长 5%。例如利润提高。');

      expect(analysis.totalSentences, 3);
      expect(analysis.copyableCount, 1);
      expect(analysis.rewriteCount, 2);
      expect(analysis.copyableSentences.single.text, '第一句没有规则。');
      expect(analysis.rewriteSentences[0].text, '增长 5%。');
      expect(analysis.rewriteSentences[0].issues, <CopyMaterialIssue>[
        CopyMaterialIssue.number,
      ]);
      expect(analysis.rewriteSentences[1].text, '例如利润提高。');
      expect(analysis.rewriteSentences[1].issues, <CopyMaterialIssue>[
        CopyMaterialIssue.example,
      ]);
    });

    test('一句命中多个原因时全部保留', () {
      final analysis = analyzeCopyMaterial('《马克思恩格斯文集》第五卷指出：增长达到 5%。');

      expect(analysis.rewriteSentences.single.issues, <CopyMaterialIssue>[
        CopyMaterialIssue.number,
        CopyMaterialIssue.citation,
        CopyMaterialIssue.quotation,
      ]);
    });

    test('引号、比喻与长句各自命中', () {
      expect(
        analyzeCopyMaterial('他说：「要实事求是。」').rewriteSentences.single.issues,
        contains(CopyMaterialIssue.quotation),
      );
      expect(
        analyzeCopyMaterial('改革像春风一样吹遍大地。').rewriteSentences.single.issues,
        contains(CopyMaterialIssue.metaphor),
      );
      final long = '${'长' * 81}。';
      expect(
        analyzeCopyMaterial(long).rewriteSentences.single.issues,
        contains(CopyMaterialIssue.longSentence),
      );
    });

    test('空输入返回空分析', () {
      final analysis = analyzeCopyMaterial('  \n\n ');

      expect(analysis.isEmpty, isTrue);
      expect(analysis.totalSentences, 0);
      expect(analysis.copyableCount, 0);
      expect(analysis.rewriteCount, 0);
      expect(analysis.characterCount, 0);
    });

    test('字数按 Unicode 码点统计且不计空白', () {
      expect(analyzeCopyMaterial('增长 5%。\n\n实践。').characterCount, 8);
    });

    test('分号留在同一句内，不把后半句误判为可抄句', () {
      final analysis = analyzeCopyMaterial('增长 5%；实践是检验真理的唯一标准。');

      expect(analysis.totalSentences, 1);
      expect(analysis.rewriteSentences.single.issues, <CopyMaterialIssue>[
        CopyMaterialIssue.number,
      ]);
      expect(analysis.copyableSentences, isEmpty);
    });
  });

  group('buildCopyMaterialTemplates', () {
    test('两个概念生成帽子句与关系句', () {
      final templates = buildCopyMaterialTemplates('资本技术构成', '资本价值构成');

      expect(templates.isComplete, isTrue);
      expect(templates.hat, contains('资本技术构成'));
      expect(templates.hat, contains('资本价值构成'));
      expect(templates.relation, contains('决定'));
      expect(templates.relation, contains('反作用'));
    });

    test('任一概念为空时返回空模板', () {
      expect(buildCopyMaterialTemplates(' ', '资本价值构成').isComplete, isFalse);
      expect(buildCopyMaterialTemplates('资本技术构成', '').isComplete, isFalse);
    });
  });
}
