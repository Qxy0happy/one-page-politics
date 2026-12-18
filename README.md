# 一页纸 · 澄潇宇考研政治

个人 Android 背诵工具：把澄潇宇考研政治的知识点做成可浏览、可标星、可朗读、可自测的本地应用。学习数据保存在本机；默认使用系统离线语音，可选的 DeepSeek 云语音需要网络与 API Key，release 因此声明 `INTERNET` 权限。

**[下载最新 release](https://github.com/Qxy0happy/one-page-politics/releases/latest)** · 当前版本 `1.4.1+11`（release `v1.4.1`）

## 功能

| Tab | 用途 |
|---|---|
| 知识点 | 内置 100 个知识点 / 53 个子知识点；科目筛选、已读/未读/标星、全文搜索、彩色正文与朗读 |
| 真题 | 内置 208 道真题（2003–2026）；年份/科目/题型/状态/标签/映射筛选与排序切换、答题即时判分、解析摘要与原文、单题进度与标星 |
| 工具箱 | 选择题技巧、大题与抄材料等静态复习资料；可进入抄材料技巧页；标题栏右侧进入设置页 |

- **内置知识库**：马原 36、史纲 58、其他 6，共 100 个知识点；首次启动自动导入，无需从文件管理器选择文件。
- **真题题库**：208 道单选/多选，覆盖 2003–2026；每年一个 Markdown（`app/assets/exam_bank/YYYY.md`），真题 ID 为 `YYYY-NN`；按命题手法精选，2010–2026 为主，不含材料分析题。
- **答题与进度**：选完选项立即判对错，先显示 2–4 句解析摘要，再展开第三方原文；单题记录未做/做对/做错、最近选项、错误次数与标星，重做会更新最近答案。
- **滑动切题**：真题答题后可在入口列表内左右滑动切换上一道/下一道；向下一道需先作答当前题，向上一道始终可用；重做中不能向下一道，首尾不循环；返回仍回到原列表。
- **排序**：真题 Tab 摘要行右侧可切换年份旧→新、年份新→旧、未做优先、错题优先、标星优先；默认年份新→旧，偏好保存在本机；从列表进入真题答题页后按当前筛选与排序结果左右滑动。
- **知识点反链**：知识点详情显示相关真题；未映射题进「未归类」，仍可浏览与练习。
- **知识点滑动**：进入知识点详情页后，可在入口列表内左右滑动切换相邻知识点：知识点列表使用当前筛选结果快照，搜索结果使用搜索命中序列，真题答题页知识点芯片使用完整库顺序；滑到即计一次已读与复习次数，首尾不循环；每个知识点保留自己的滚动位置。
- **选择题技巧**：真题答题页 AppBar 的灯泡打开底部面板，先看最后一句设问，再按单选四步或多选疑罪从无作答；可高亮题干与选项里的墓碑词，点词查看类别、策略与边界；阿榜补充默认折叠，不阻断答题、不改判分。
- **抄材料技巧**：工具箱「大题与抄材料」进入；2026 考研第 34 题样例展示四不抄、定位、降重与帽子/车轱辘；粘贴自己的材料可得到分句、原因标签、可抄句与字数，不保存草稿。
- **大题句式**：知识点首页标题栏的「大题句式」图标打开只读速查页，展示戴帽子句式、三类万能句式、马原关系句、两概念题五向、单概念题十二＋一角度、各科固定句与点题句。
- **设置页**：工具箱标题行右侧进入，集中知识点与题库统计、清空数据、版本与更新。
- **进度保留**：已读、标星与复习次数写在独立的进度文件；内置内容修订后按编号更新正文，进度不丢。
- **搜索**：搜索标题、正文与子知识点。
- **彩色正文**：按原稿保留红、蓝、琥珀等六类行内颜色；颜色只作视觉强调，不推断考点语义。
- **本地优先**：知识点、知识点进度与题目进度都在本机；默认系统语音完全离线。DeepSeek 云语音为可选项，仅在使用时访问网络。
- **朗读**：系统语音或 DeepSeek 云语音朗读知识点标题与正文；云语音合成音频在本机压制为 AAC/M4A 缓存，同一音色与文本再次朗读不再请求网络。
- **应用内更新**：手动检查，或启动时静默检查（最多每 24 小时一次，可关闭）。发现新版本后下载完整 APK，校验 SHA-256、包名、版本号与签名，再调起系统安装器；安装必须由用户在系统界面确认。

## 应用内更新

- 更新源固定为 GitHub Releases 的 `update.json`：

  ```text
  https://github.com/Qxy0happy/one-page-politics/releases/latest/download/update.json
  ```

- `update.json` 包含 `versionCode`、`versionName`、`minSdk`、更新说明，以及 APK 的 `url`、`size`、`sha256`。应用只接受 HTTPS 地址；本地联调可通过编译参数覆盖。
- Android 侧载只接受完整 APK，没有字节级差分包；下载支持 Range 断点续传，失败后可继续，不必从零开始。
- 安装前校验 SHA-256、包名、版本号，以及下载包与已安装应用的签名证书是否一致；任一不一致都拒绝调起安装器。
- 应用声明 `REQUEST_INSTALL_PACKAGES`，并通过 FileProvider 把缓存中的 APK 交给系统安装器。用户仍需在系统界面允许“安装未知应用”并确认安装；应用不会静默安装。
- 启动检查只读取小清单，不自动下载；网络失败不影响学习功能。手动检查会显示失败原因。
- 更新检查失败、签名不一致或系统版本过低时，界面给出明确原因，不会改动学习数据。
- 手动检查与启动检查开关都在**设置页**；启动静默检查发现新版本时，SnackBar 的「查看」直接打开设置页。

## DeepSeek 云语音（可选）

1. 打开知识点详情 → 朗读 → 朗读设置 → 选择 DeepSeek，填写 API Key 并保存。
2. 音色可选 `stella`（海星，女声）或 `tide`（暗潮，男声）；云端合成不支持调节语速。
3. 合成音频按“音色 + 文本”缓存在应用私有目录 `tts_cache`，优先 AAC/M4A；编码器不可用时回退 WAV。
4. API Key 以明文保存在本机 `SharedPreferences`，不随 Markdown 导出；费用按 DeepSeek 账户的字符计费规则结算。
5. 失败提示：`401/403` 密钥无效，`400` 文本为空或未通过内容审核，`429` 请求过于频繁，`503` 服务繁忙，`504` 合成超时。

## 安装

1. 从 [Releases](https://github.com/Qxy0happy/one-page-politics/releases/latest) 下载 APK（当前为 `one-page-politics-1.4.1.apk`，arm64-v8a）和 `.sha256`。
2. 在手机上允许“安装未知应用”，打开 APK 安装。
3. 校验：

   ```bash
  sha256sum -c one-page-politics-1.4.1.apk.sha256
   ```

4. 覆盖安装需要签名一致。v1.2.0 起使用专用 release keystore；如果手机上仍是 v1.1.0 或更早的 debug 签名版本，必须先卸载旧版再安装。卸载会删除本机学习进度、题目进度与音频缓存。
5. 首次启动会自动导入内置知识点并加载题库；卸载后重装会重新导入正文，但已读、标星、复习次数与题目进度不会恢复。
6. 首次使用系统朗读前，请在系统设置中安装中文离线语音数据（设置 → 系统 → 语言和输入法 → 文字转语音输出；不同机型名称略有差异）。

## 从源码构建

环境：Flutter 3.50 / Dart 3.14、Android SDK、带 `jlink` 的 JDK 25 或 27（Temurin 或 OpenJDK）。

```bash
git clone https://github.com/Qxy0happy/one-page-politics.git
cd one-page-politics
tools/check.sh
```

`tools/check.sh` 依次执行白名单、题库资产与原始文档检查、格式检查、静态分析、259 个测试、release 构建与 APK 断言（版本、权限、FileProvider、ABI、签名）。CI 使用同一脚本；只查代码时设 `SKIP_BUILD=1`（约 10 秒）。

发布包只构建 arm64-v8a：

```bash
TARGET_PLATFORM=android-arm64 tools/check.sh
```

指定签名证书指纹后，脚本会拒绝其他签名的 APK：

```bash
TARGET_PLATFORM=android-arm64 RELEASE_CERT_SHA256=<证书 SHA-256> tools/check.sh
```

产物：`app/build/app/outputs/flutter-apk/app-release.apk`。

脚本使用 `JAVA_HOME` 指向的 JDK。GraalVM 的 `jlink` 会在 `JdkImageTransform` 失败；此时显式指定 OpenJDK：

```bash
JAVA_HOME=/path/to/openjdk tools/check.sh
```

## 发布与更新清单

首次发布前，在本机运行一次签名与 secrets 向导：

```bash
tools/setup-release-key.sh
```

脚本会在 `~/.config/one-page-politics/` 生成专用 PKCS12 keystore 与密码文件，并把以下 GitHub Actions secrets 写入当前仓库：

| Secret | 内容 |
|---|---|
| `KEYSTORE_BASE64` | keystore 的 Base64 |
| `KEYSTORE_PASSWORD` | keystore 密码 |
| `KEY_ALIAS` | key 别名 |
| `KEY_PASSWORD` | key 密码 |
| `RELEASE_CERT_SHA256` | 证书 SHA-256，供 `check.sh` 断言 |

keystore 与密码必须离线备份；丢失后无法再发布可覆盖安装的新版本。脚本会明确提示首次安装需要卸载旧版。

发布步骤：

1. 修改 `app/pubspec.yaml` 的版本名与 build number，两者都要递增（例如 `1.4.1+11` → `1.4.2+12`）。
2. 运行 `TARGET_PLATFORM=android-arm64 RELEASE_CERT_SHA256=<指纹> tools/check.sh`。
3. 提交并推送 `main`：`jj bookmark set main -r @`，`jj git push --bookmark main`。
4. 创建并推送 tag：`jj tag set v1.4.1 -r @`，`jj git push --tag v1.4.1`。
5. `Release` 工作流（`.github/workflows/release.yml`）会用专用 keystore 构建 arm64 APK，上传 APK、`.sha256` 与 `update.json` 到对应 release。
6. 工作流会校验 tag 与 `pubspec.yaml` 版本一致，并断言 APK 的签名证书等于 `RELEASE_CERT_SHA256`；任一项不符即失败，不会发布。

`update.json` 由 `tools/make_update_manifest.sh` 生成，结构如下：

```json
{
  "schemaVersion": 1,
  "versionCode": 11,
  "versionName": "1.4.1",
  "minSdk": 24,
  "publishedAt": "2026-12-07T12:00:00Z",
  "notes": "更新说明",
  "apk": {
    "url": "https://github.com/Qxy0happy/one-page-politics/releases/download/v1.4.1/one-page-politics-1.4.1.apk",
    "size": 20260000,
    "sha256": "<64 位十六进制>"
  }
}
```

## 目录

```text
assets/
└── app-icon/icon.jpeg    # 图标源文件（2048×2048）
app/
├── lib/
│   ├── pages/            # 三个 Tab、设置页、知识点与真题详情
│   ├── providers/        # 知识点、题库、更新、主题
│   ├── services/         # 知识点与题库 seed/解析/存储、TTS、更新下载与平台通道
│   ├── models/           # 知识点、进度、真题、更新清单
│   ├── widgets/          # TTS 面板、更新对话框
│   ├── data/             # 静态工具箱内容
│   └── theme/
├── test/                 # 解析、seed、朗读、更新、题库、设置页与 UI 测试
├── assets/
│   ├── knowledge_points/ # 内置马原/史纲/其他知识点
│   └── exam_bank/        # 内置题库：index.md 与 2003–2026 的 YYYY.md
└── android/
.github/workflows/
├── ci.yml                # push / PR 的代码与构建检查
├── flutter-ci.yml        # 可复用工作流；release 为 true 时发布
└── release.yml           # tag 触发的发布
tools/
├── check.sh              # 唯一校验入口
├── make_update_manifest.sh
└── setup-release-key.sh
```

## 版本与边界

- 当前版本：`1.4.1+11`（release `v1.4.1`）；Android 7.0（API 24）及以上，仅 arm64-v8a。
- 仅面向 Android 个人侧载；默认系统语音离线，DeepSeek 云语音需要网络；更新检查需要访问 GitHub，可在设置页关闭启动检查。
- 知识点正文与题库随 APK 内置，不在应用内编辑；如需更正，修改 `app/assets/knowledge_points/` 或 `app/assets/exam_bank/` 并发布新版本。
- 题库只按单题练习，不提供套卷模式、计时、自动计分或独立错题本；工具箱保留静态方法，并新增选择题技巧面板与抄材料技巧页两个离线工具。
- 2026 材料分析题答案缺失，首版不收录（仅 1–33 选择题）。
- v1.3.0 移除作战室、双计时器、学习遍数与套卷记录，旧数据不迁移；统计、清空与更新移到设置页。
- v1.4.0 新增选择题技巧面板与抄材料技巧页；材料样例只有 2026 考研第 34 题一题，不进入题库，也不记录题目进度。
- v1.4.1 知识点页移除抄材料入口卡与编号跳转，统计压缩为单行；知识点与真题页头部随滚动折叠，AppBar 常驻；抄材料技巧只从工具箱进入。
- 应用内更新只下载完整 APK，不做字节级差分包；支持断点续传，不做后台下载、静默安装或系统级自动更新。
- v1.2.0 起使用专用 release keystore。v1.1.0 及更早的 debug 签名版本无法覆盖升级，首次安装需要卸载；卸载会丢失本机进度、题目进度与音频缓存。
- 不提供进度备份/恢复、云同步与多设备迁移；keystore 丢失后无法发布可覆盖安装的新版本。
- 不提供后台播放、锁屏播放、蓝牙/耳机路由。
- 不做 iOS/桌面、应用商店、AAB 与正式签名密钥托管。

## 内容来源

内置知识点整理自澄潇宇考研政治一页纸资料，仅供个人备考使用；内容版权归原作者。三份内置 Markdown 经用户确认后随公开仓库与 Release 发布。

内置题库精选自 2003–2026 年真题及公开解析资料，按一页纸标准筛选、清洗 OCR 并重写解析摘要；原始 PDF/docx 只留在本地，不随仓库与 Release 发布。第三方解析原文版权归原作者；如需下架，删除对应真题并发布新版本，旧进度按真题 ID 忽略。

抄材料技巧页的 2026 考研第 34 题材料样例摘自公开真题与《马克思恩格斯文集》第五卷，只作方法演示，不进入题库。
