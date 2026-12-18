/// 「大题句式」速查页的静态内容；与工具箱的大题内容分开维护。
class BigQuestionSentenceLine {
  const BigQuestionSentenceLine(this.text, {this.label});

  final String? label;
  final String text;
}

class BigQuestionSentenceSection {
  const BigQuestionSentenceSection({required this.title, required this.lines});

  final String title;
  final List<BigQuestionSentenceLine> lines;
}

const List<BigQuestionSentenceSection> bigQuestionSentenceSections = [
  BigQuestionSentenceSection(
    title: '戴帽子句式',
    lines: [
      BigQuestionSentenceLine('A 是 B 的重要基础、重要保障、重要支撑、必然选择、应有之义、重要法宝、历史必然性的体现'),
      BigQuestionSentenceLine('用法：每个角度都用「A 是 B 的……」来包装'),
      BigQuestionSentenceLine('注意：避开「根本」「首要」这类最高级词；用「重要」「必然」更安全。'),
    ],
  ),
  BigQuestionSentenceSection(
    title: '三类万能句式',
    lines: [
      BigQuestionSentenceLine('……是……的必然要求（必然选择）', label: '原因'),
      BigQuestionSentenceLine('……有助于……', label: '意义'),
      BigQuestionSentenceLine('我们要……', label: '措施'),
    ],
  ),
  BigQuestionSentenceSection(
    title: '马原关系句',
    lines: [
      BigQuestionSentenceLine('A 决定 B，B 反作用于 A，二者相互依存、不可分割。'),
      BigQuestionSentenceLine(
        '二者紧密联系、不可分割，一个的变化会带动另一个的变化。（不确定是否有「决定」关系时的模糊写法）',
      ),
      BigQuestionSentenceLine('共性寓于个性之中，并通过个性表现出来。'),
    ],
  ),
  BigQuestionSentenceSection(
    title: '两概念题：五向',
    lines: [
      BigQuestionSentenceLine(
        '区别（A 是 A，B 是 B）→ 联系（A 离不开 B）→ 不可分割（谁也离不开谁）→ 发展（用发展的眼光看）→ 不能（不能割裂、不能只看一面）。',
      ),
    ],
  ),
  BigQuestionSentenceSection(
    title: '单概念题：十二＋一角度',
    lines: [
      BigQuestionSentenceLine('党的领导确保方向正确，彰显党的领导优势', label: '党'),
      BigQuestionSentenceLine('归根结底是马克思主义行，是社会主义初级阶段的必然选择', label: '理论'),
      BigQuestionSentenceLine('彰显制度优越性', label: '制度'),
      BigQuestionSentenceLine('中国特色社会主义道路的具体实践和拓展', label: '路线'),
      BigQuestionSentenceLine('是红色血脉的延续，是百年奋斗的历史结论', label: '历史'),
      BigQuestionSentenceLine('契合中国特色社会主义文化，扎根中华优秀传统文化', label: '文化'),
      BigQuestionSentenceLine('符合国情、阶段、物质条件，顺应时代世界趋势', label: '现实'),
      BigQuestionSentenceLine('经济发展和社会稳定两大奇迹', label: '成就'),
      BigQuestionSentenceLine('满足人民期待，是人民的共同选择，为人民谋福祉', label: '人民'),
      BigQuestionSentenceLine('百年未有之大变局，西方单边主义、霸权主义', label: '环境'),
      BigQuestionSentenceLine('促进共同富裕、经济发展和社会稳定的需要', label: '需求'),
      BigQuestionSentenceLine('开辟新境界、指明方向，提供中国方案', label: '未来'),
      BigQuestionSentenceLine('发展带来新问题、新考验，必须牢牢把握……', label: '问题'),
    ],
  ),
  BigQuestionSentenceSection(
    title: '各科固定句',
    lines: [
      BigQuestionSentenceLine(
        '必写「党的领导」；「高质量发展是全面建设社会主义现代化国家的首要任务」；谈世界意义两句——西方搞单边主义、帮助发展中国家。',
        label: '新思想',
      ),
      BigQuestionSentenceLine(
        '四时期排比：「新民主主义革命时期……社会主义革命和建设时期……改革开放和社会主义现代化建设新时期……党的十八大以来……」；两大矛盾、两大历史任务。',
        label: '史纲',
      ),
      BigQuestionSentenceLine('五词「理想、担当、吃苦、奋斗、信念」。', label: '思修'),
      BigQuestionSentenceLine(
        '开头三段：① 世界之变、时代之变、历史之变加速推进 ② 某些国家大搞单边主义、霸权主义 ③ 人类进步的大方向不会变。',
        label: '当代',
      ),
    ],
  ),
  BigQuestionSentenceSection(
    title: '点题句',
    lines: [
      BigQuestionSentenceLine('……是……的必然要求（题干原话抄一遍）', label: '开头'),
      BigQuestionSentenceLine('总之，……（题干原话再抄一遍）', label: '结尾'),
    ],
  ),
];
