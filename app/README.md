# 一页纸政治（one_page_politics）

服务至 2026-12-19 的个人 Android 背诵工具。学习数据保存在本机；默认使用系统离线语音。可选的 DeepSeek 云语音需要网络与 API Key，release 因此声明 `INTERNET` 权限。

功能规格与工单保存在本地 `.scratch/`，不随仓库发布；验收记录见 `app/docs/device-acceptance.md`。

当前版本：`1.4.1+11`（release `v1.4.1`），仅 arm64-v8a。

## 三个 Tab

| Tab | 用途 |
|---|---|
| 知识点 | 内置 100 个知识点 / 53 个子知识点；科目筛选、已读/未读/标星、全文搜索、彩色正文、朗读（系统离线语音或 DeepSeek 云语音，合成音频本地压制缓存） |
| 真题 | 内置 208 道真题（2003–2026）；年份/科目/题型/状态/标签/映射筛选与排序切换、答题即时判分、解析摘要与第三方原文、单题进度与标星、知识点反链与「未归类」 |
| 工具箱 | 选择题技巧、大题与抄材料等静态方法资料；可进入抄材料技巧页；标题行右侧齿轮打开设置页 |

## 题库

- 资产在 `app/assets/exam_bank/`：`index.md` 列出 2003–2026 的 `YYYY.md`，共 208 道单选/多选；原始 PDF/docx 不进仓库。
- 真题 ID 为 `YYYY-NN`，每年一个 Markdown，每题含题干、4/5 个选项、答案、解析摘要、可展开原文、来源、标签与 0..n 个知识点映射。
- `ExamBankSeedService` 读取资产，`ExamQuestionParser` 严格解析（错误带文件与行号），`ExamBankProvider` 暴露筛选、排序、统计、`answer`、`toggleStar`、`clearProgress` 与 `questionsForPoint`。
- 进度只写 `exam_progress.json`：`{schemaVersion: 1, items: {questionId: {selected, correct, wrongCount, starred, answeredAt}}}`；无作答记录=未做，标星但未作答仍为未做；已作答时 `correct` 为真/假表示做对/做错；移除真题的旧进度忽略。
- 清空数据只清知识点进度与题目进度，内置知识库与题库保留；知识点详情显示相关真题，未映射题仍可浏览与练习。
- 真题答题页可从入口列表左右滑动切换相邻真题：从真题 Tab 进入使用当前筛选与排序结果快照，从知识点「相关真题」进入使用该列表；向下一道仅在当前题已作答后可用（重做中按未作答），向上一道始终可滑；首尾不循环；本次访问保留未提交选项、重做状态、技巧高亮、解析展开与滚动位置，不持久化。
- 真题 Tab 排序预设：年份旧→新、年份新→旧、未做优先、错题优先、标星优先；默认年份新→旧；状态类组内按年份新→旧、题号升序；排序偏好写入 SharedPreferences，清空数据不重置。

## 知识点内容

- 内置正文在 `app/assets/knowledge_points/`：`马原.md`（36 个）、`史纲.md`（58 个）、`其他.md`（6 个），合计 100 个知识点、53 个子知识点。
- 首次启动自动导入，不需要从文件管理器选择文件；`KnowledgeSeedService.revision` 提升后，升级安装会按编号更新正文，并保留已读、标星与复习次数。
- 知识点按原稿编号 `NNN` 与子知识点 `NNN.M` 识别；颜色标签只作视觉强调，界面不显示 `<red>` 等字面标签。
- 列表可把本机 Markdown 增量导入：先显示新增/更新/缺失预览，确认后落库；缺失条目隐藏但进度保留。
- 导出生成可重新导入的 Markdown，保留编号、颜色标签与说明结构。
- 进度存在应用文档目录：`knowledge_points.json`（库）与 `knowledge_point_progress.json`（已读、标星、复习次数），与题目进度文件分离。
- 知识点详情页可从入口列表左右滑动切换相邻知识点：知识点列表使用当前筛选结果快照，搜索结果使用搜索命中序列，真题答题页知识点芯片使用完整库顺序；滑到即标记已读并累加一次复习次数（同一详情会话每个点最多一次）；首尾不循环；各点独立保留滚动位置。

## 技巧工具

- **选择题技巧**：真题答题页 AppBar 的灯泡打开底部面板；显示最后一句设问、单选四步或多选疑罪从无、本题墓碑词；高亮开关在题干与选项上标出墓碑词，点词查看全部类别、处理策略与边界；阿榜补充默认折叠；不阻断提交，也不改判分与进度。
- **抄材料技巧**：工具箱「大题与抄材料」打开。真题样例为 2026 考研第 34 题（马原，材料分析，第（1）问）；粘贴材料后按句末标点与换行分句，标记数字、出处、引语、比喻、例子与长句，列出可抄句并统计字数，生成帽子/车轱辘模板。分析是确定性启发式，不判断语义，不保存草稿。
- 两个工具都在本地运行，不新增依赖、网络、权限或存储 schema；材料样例不进入题库，也不记录题目进度。

## 应用内更新

- 更新源：`https://github.com/Qxy0happy/one-page-politics/releases/latest/download/update.json`。
- 触发：设置页手动检查；启动时静默检查，最多每 24 小时请求一次，可在设置页关闭。启动检查只读取清单，不自动下载。
- 清单字段：`schemaVersion`、`versionCode`、`versionName`、`minSdk`、`publishedAt`、`notes`、`apk.url`、`apk.size`、`apk.sha256`。应用只接受 HTTPS 更新地址；本地联调可用 `--dart-define=UPDATE_MANIFEST_URL=... --dart-define=ALLOW_INSECURE_UPDATE=true` 覆盖，正式构建不设置后者。
- 下载：完整 APK，写入 `getTemporaryDirectory()/updates/`；中断后用 Range 续传，`.part` 保留到下次重试。Android 侧载不支持字节级差分包。
- 校验：安装前计算 SHA-256、读取安装包包名与 versionCode，并比较下载包与已安装应用的签名证书；任一不一致都拒绝安装。校验通过后再交给系统安装器。
- 安装：`UpdateInstaller.kt` 通过 FileProvider 暴露缓存目录中的 APK，调起 `application/vnd.android.package-archive`。用户在系统界面确认安装；应用不会静默安装。
- 权限与组件：`INTERNET`、`REQUEST_INSTALL_PACKAGES`、`androidx.core.content.FileProvider`（authority `${applicationId}.fileprovider`，路径 `cache/updates/`）。不申请存储权限。
- 状态与文件：
  - `lib/services/update_service.dart`：清单获取、下载、续传、大小校验。
  - `lib/services/update_gateway.dart`：版本读取、APK 校验、安装、权限设置、打开链接的平台通道。
  - `lib/providers/update_provider.dart`：24 小时缓存、跳过版本、下载进度、安装结果。
  - `lib/widgets/update_dialog.dart`：版本说明、进度、错误与重试。
  - `android/app/src/main/kotlin/com/qxyhappy/one_page_politics/UpdateInstaller.kt`：原生实现。
- 失败处理：网络失败、清单格式错误、大小不符、SHA-256 不符、包名/版本号/签名不符、系统版本过低、缺少安装权限都会在界面给出原因，不改动学习数据。

## 构建

环境：Flutter 3.50 / Dart 3.14（`sdk: ^3.14.0`），使用现有 Android SDK 与带 `jlink` 的 JDK；项目不使用代码生成。

```bash
tools/check.sh            # 白名单、格式、分析、259 个测试、release 构建与 APK 断言
SKIP_BUILD=1 tools/check.sh  # 只查代码
```

发布包只构建 arm64-v8a：

```bash
TARGET_PLATFORM=android-arm64 tools/check.sh
```

产物为：

```text
app/build/app/outputs/flutter-apk/app-release.apk
```

指定签名证书指纹后，脚本会在 APK 签名不一致时失败：

```bash
TARGET_PLATFORM=android-arm64 RELEASE_CERT_SHA256=<证书 SHA-256> tools/check.sh
```

脚本使用 `JAVA_HOME` 指向的 JDK。GraalVM 的 `jlink` 会在 `JdkImageTransform` 失败；此时把 `JAVA_HOME` 指向 Temurin/OpenJDK。CI 使用 Temurin。

构建、权限、签名与版本的核对命令见 [docs/device-acceptance.md](docs/device-acceptance.md) 的“构建与静态检查”。

## 图标

- 源文件：仓库根目录 `assets/app-icon/icon.jpeg`（2048×2048）。
- Android 资源：`app/android/app/src/main/res/mipmap-*` 的 `ic_launcher.png` 用于 API 24–25；`ic_launcher_foreground.png` 与 `mipmap-anydpi-v26/ic_launcher.xml` 用于 API 26+ 自适应图标。
- 前景按源图 75% 居中，放在 `#1A1613` 深墨底上，保证纸页主体落在自适应图标安全区；背景色保存在 `values/ic_launcher_background.xml`。

## 签名与个人侧载

- v1.2.0 起使用专用 release keystore。首次配置运行：

  ```bash
  tools/setup-release-key.sh
  ```

  脚本在 `~/.config/one-page-politics/` 生成 PKCS12 keystore 与密码文件，并写入 GitHub Actions secrets；keystore 与密码必须离线备份。
- 本地没有 `app/android/key.properties` 时，Gradle 退回 debug 签名，便于开发；正式发布必须由 Release 工作流注入专用 keystore。
- `app/android/key.properties` 与 `*.keystore` 已被 `.gitignore` 忽略，不得提交。
- 包名固定为 `com.qxyhappy.one_page_politics`；版本号取自 `pubspec.yaml`（当前 `1.4.1+11`）。
- 覆盖安装要求签名一致。v1.1.0 及更早版本使用本机 debug 签名，无法覆盖升级到专用签名版本；首次安装专用签名版本（v1.2.0 或更高）前必须卸载旧版，学习进度、题目进度与音频缓存会丢失。v1.2.0 及之后的专用签名版本可互相覆盖。
- 后续更新递增 build number，不更换签名。`tools/check.sh` 的 `RELEASE_CERT_SHA256` 断言与 Release 工作流会阻止错误签名的发布。

## 安装

USB 调试方式：

```bash
adb devices
adb install -r app/build/app/outputs/flutter-apk/app-release.apk
```

手动方式：把 `app-release.apk` 传到手机，用文件管理器打开并按提示允许“安装未知应用”。已安装旧版时直接覆盖安装；签名不一致时必须先卸载。

安装后首次启动会自动导入内置知识点并加载题库。卸载会删除本机进度与题目进度；重装只恢复内置正文与题库，不恢复已读、标星、复习次数或题目进度。

应用内更新：知识点页 → 设置 → 检查更新；或等待启动时的静默提示。下载完成后按系统界面提示确认安装。首次使用前需允许本应用安装未知应用。

## TTS 故障排查

系统设置路径（不同厂商名称略有差异）：**设置 → 系统 → 语言和输入法 → 文字转语音输出**（Text-to-speech output）。

1. 确认默认引擎可用，并对引擎执行一次“试听”。
2. 确认已安装中文语音数据；应用不下载、不捆绑语音包。
3. 回到应用，打开任知识点详情 → 朗读；播控条诊断行应显示引擎名称与所选语言。
4. 点“试听”朗读固定短句；失败时按 SnackBar 给出的原因处理后重试。
5. 连续 3 条朗读失败会进入“语音引擎无响应”降级态，点“重试”从当前知识点继续。
6. 仍无中文语音时，按面板提示安装语音数据后点“重试”重新初始化。

TTS 的任何失败都不会写入知识点的已读、标星、复习次数或题目进度。

### DeepSeek 云语音（可选）

1. 打开知识点详情 → 朗读 → 朗读设置 → 选择 DeepSeek → 填写 API Key → 保存并连接。
2. 音色可选 `stella`（海星，女声）或 `tide`（暗潮，男声）；云端合成不支持调节语速。
3. 首次合成后，音频压制为 AAC/M4A 并保存到应用私有目录 `filesDir/tts_cache`；编码器不可用时回退保存 WAV。同一音色与文本再次朗读直接播放本地文件，不再请求网络。
4. 失败提示对应关系：`401/403` 密钥无效，`400` 文本为空或未通过内容审核，`429` 请求过于频繁，`503` 服务繁忙，`504` 合成超时。按提示处理后可点“重试”。
5. API Key 以明文保存在本机 `SharedPreferences`，不随 Markdown 导出；清除应用数据或卸载会同时删除密钥与音频缓存。
6. 切回“系统语音”即恢复完全离线，不受 DeepSeek 网络错误影响。

## 验收

真机/模拟器验收清单、环境字段与证据记录见 [docs/device-acceptance.md](docs/device-acceptance.md)。真机音频听感、系统语音设置交互与最终系统安装确认只能人工确认；模拟器用于构建、导入、朗读面板与功能回归。

## 已知边界

- 仅面向 Android 个人侧载；仅 arm64-v8a，最低 Android 7.0（API 24）。不做应用商店、AAB、iOS/桌面。
- 知识点正文与题库随 APK 内置，应用内不提供编辑；更新内容需要改 assets 并发布新版本。
- 题库只按单题练习，不提供套卷模式、计时、自动计分或独立错题本；工具箱保留静态方法，并新增选择题技巧面板与抄材料技巧页两个离线工具。
- v1.3.0 移除作战室、双计时器、学习遍数与套卷记录，旧数据不迁移；统计、清空与更新在设置页。
- v1.4.0 新增选择题技巧面板与抄材料技巧页；材料样例只有 2026 考研第 34 题一题，不进入题库，也不记录题目进度。
- v1.4.1 知识点页移除抄材料入口卡与编号跳转，统计压缩为单行；知识点与真题页头部随滚动折叠，AppBar 常驻；抄材料技巧只从工具箱进入。
- 应用内更新只下载完整 APK，不做字节级差分包；不做后台下载、静默安装与系统级自动更新。
- 启动检查需要访问 GitHub；可在设置页关闭，关闭后只保留手动检查。
- 不提供进度备份/恢复、云同步与多设备迁移；卸载或更换签名会丢失本机进度与题目进度。
- 专用 keystore 与密码丢失后，无法再发布可覆盖安装的新版本；脚本会提示备份，但不提供密钥托管。
- DeepSeek API Key 以明文保存在本机 `SharedPreferences`，仅适合个人设备；不提供加密存储与缓存容量管理。
- 不提供后台播放、锁屏播放、蓝牙/耳机路由、音频焦点与通话打断处理。
