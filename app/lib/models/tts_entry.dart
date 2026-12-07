/// 朗读条目：与具体内容模型无关的「标题 + 正文」。
///
/// 调用方负责把业务字段转换成 [TtsEntry]；语音服务只关心标题与正文的
/// 朗读顺序，不依赖知识点、条目或卡片类型。
class TtsEntry {
  const TtsEntry({required this.title, this.body = ''});

  final String title;
  final String body;
}
