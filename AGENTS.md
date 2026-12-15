# Repository Guidelines

个人 Android 背诵工具「一页纸」的仓库。公开仓库只放应用代码与校验门禁；课程转写、内部规格与本地课程笔记只保留在本地。

> **不可协商**
> - 仓库是 jj colocated：只用 `jj` 做写操作，禁止 `git add/commit/reset/push/tag` 等 Git 写命令。流程见 `skill://jujutsu-workflow`。
> - 不静默安装或升级工具链（JDK、Android SDK/NDK/CMake、Gradle、字体、模拟器镜像）；先说明名称、版本、来源与回退方式，再用 `ask` 获准。
> - 不提交 `srt/`、`.scratch/`、`澄潇宇一页纸/`、`learning-records/`、`lessons/`、`reference/`、密钥或 APK。
> - 课程正文只允许 `app/assets/knowledge_points/{马原,史纲,其他}.md` 三份文件进入仓库；这三份是用户明确同意公开的内置知识点。原稿、转写与审阅中间稿留在本地。
> - 推送前必须运行 `tools/check.sh`；它是唯一校验入口。

## Project Overview

- 单模块 Flutter Android 应用：Dart 包 `one_page_politics`，applicationId `com.qxyhappy.one_page_politics`，应用名「一页纸」。
- 主学习内容是 **100 个知识点 / 53 个子知识点**（马原 36、史纲 58、其他 6），以三份 Markdown 随 APK 内置，首次启动自动导入；不需要用户从文件管理器导入。
- 练习内容是 **208 道真题**（2003–2026，单选/多选），按年份拆成 `app/assets/exam_bank/YYYY.md`，启动时解析；不需要联网。
- 三个 Tab：**知识点**（列表、详情、搜索、筛选、标星、已读/复习次数、朗读；统计摘要、搜索与筛选随滚动折叠）、**真题**（年份/科目/题型/状态/标签/映射筛选，排序预设默认年份新→旧，答题判分，解析摘要与原文，单题进度与标星，选择题技巧面板与墓碑词高亮；摘要与筛选随滚动折叠）、**工具箱**（选择题技巧、大题与抄材料等静态方法；可进入抄材料技巧页；标题行右侧齿轮打开设置页）。设置页集中知识点与题库统计、清空数据、版本与更新。
- 本地优先：知识点、题目进度与音频缓存都在本机；默认系统 TTS 离线；可选 DeepSeek 云语音；应用内更新读取 GitHub Releases 的 `update.json`。
- 仅 Android，API 24+；正式发布只构建 `arm64-v8a`，走侧载，不做 AAB、商店、iOS 或桌面端。
- 当前版本 `1.4.1+11`。改版本时必须同时递增 versionName 与 build number，例如 `1.4.1+11` → `1.4.2+12`。

## Architecture & Data Flow

分层（layer-first）：`pages/` → `providers/`（`ChangeNotifier`）→ `services/` → `models/`；`widgets/`、`theme/` 复用；`data/` 放静态工具箱内容。

**启动**：`app/lib/main.dart` 是组合根：`SharedPreferences` → `KnowledgeProvider.load()`（内部执行内置 seed）→ `ExamBankProvider.load()`（解析题库资产并读取题目进度）→ `UpdateProvider.load()` → `ThemeController` → `MultiProvider` → `MaterialApp(home: HomeShell)`。没有路由包；三个 Tab 用 `IndexedStack + NavigationBar`（知识点 0、真题 1、工具箱 2），设置页与二级页面用 `Navigator.push(MaterialPageRoute(...))`。

**状态与依赖**：`provider` + `context.watch/read`。服务由构造函数注入；平台边界是抽象接口（`TtsEngine`、`UpdateGateway`、`TtsAudioStore`、`TtsHttpTransport`），测试用 fake 实现。TTS 播放状态在 `TtsSheet` 内创建 `TtsService`，不放进全局 Provider。

**内容链路**：`KnowledgeSeedService` 读取 `app/assets/knowledge_points/马原.md`、`史纲.md`、`其他.md` → `KnowledgePointParser` → `KnowledgeProvider`。解析语法以原稿编号块为边界：`# 科目 · 知识点 start–end`、`## NNN · 标题`、`### NNN.M · 子知识点`、元数据行（页码与子知识点数）、`> 标题说明` / `> 原稿说明` / `> [图]`，行内颜色标签为 `<red>` 等六类。首次启动或 seed 修订号提升时按 ID upsert 重导，保留已读、标星与复习次数；不删除用户手动导入的条目。列表中可把本机 Markdown 作为增量导入来源，导入前显示新增/更新/缺失预览。

**题库链路**：`ExamBankSeedService` 读取 `app/assets/exam_bank/index.md` 列出的 `YYYY.md` → `ExamQuestionParser` 严格解析（错误带文件与行号）→ `ExamBankProvider`。真题 ID 为 `YYYY-NN`，每年一个 Markdown，与知识点资产同构；解析失败时不暴露半套真题。答题后 `answer` 记录最近选项，答错时 `wrongCount++`；`toggleStar`、`clearProgress` 与 `questionsForPoint` 分别服务标星、清空与知识点反链。

**持久化**：`KnowledgePointStorage` 写 `knowledge_points.json`，`KnowledgeProgressStorage` 写 `knowledge_point_progress.json`，二者由 `services/json_file_store.dart` 做 `.tmp` → 旧文件改 `.bak` → 重命名，并从 `.bak` 恢复、把坏文件隔离为 `.corrupt-<epochMs>`。`ExamProgressStorage` 写 `exam_progress.json`，schema 为 `{schemaVersion: 1, items: {questionId: {selected, correct, wrongCount, starred, answeredAt}}}`，同样原子写入与损坏隔离；状态以 `answeredAt` 判定（无作答记录=未做；标星但未作答仍为未做），已作答时由 `correct` 区分做对/做错。旧 `exam_records.json` 不再读取，设置页清空数据时若存在会删除。`SharedPreferences` 存主题、seed 修订号、TTS 设置、更新缓存与真题排序偏好。DeepSeek API Key 明文存本机，禁止导出或写日志。

**TTS**：知识点详情把标题与正文转成 `TtsEntry`（`services/knowledge_tts.dart`；图片占位跳过）→ `TtsSettings` → `createTtsService` 选择 `SystemTtsEngine`（flutter_tts）或 `DeepSeekTtsEngine`（HTTPS WAV，缓存键 `v2|voice|text`）。`TtsService` 用 generation 计数作废旧任务，60 秒看门狗，连续 3 次失败进入降级并停止。原生通道 `one_page_politics/tts_audio` 负责 AAC/M4A 编码（失败回退 WAV）与 `MediaPlayer` 播放。

**更新**：`UpdateProvider` 启动静默检查（最多每 24 小时一次，可关）→ 下载到 `updates/`（Range 续传）→ 校验大小、SHA-256、包名、版本与签名 → FileProvider 调系统安装器。清单默认 GitHub Releases；本地联调可用 `--dart-define=UPDATE_MANIFEST_URL=...` 与 `ALLOW_INSECURE_UPDATE=true`，正式构建只接受 HTTPS。原生通道 `one_page_politics/update`。

**设置页**：`SettingsPage` 从工具箱标题行右侧齿轮打开，显示知识点统计与题库统计（总数、已做、正确率、错题、标星、知识点覆盖）、清空全部数据、版本与更新（手动检查、启动检查开关、Releases 入口）。清空数据两次确认，清空知识点进度与题目进度，保留内置知识库与题库。

**工具箱**：`data/toolbox_seed_data.dart` 的静态内容，无网络与持久化依赖；抄材料页与选择题技巧面板复用同一主题，规则集中在 `services/exam_technique_rules.dart`，不新增 Provider 或存储 schema。

## Key Directories

| Path | Purpose |
|---|---|
| `app/lib/pages/` | 三个 Tab、设置页、抄材料技巧页；`pages/knowledge/` 为知识点列表与详情，`pages/exam/` 为真题列表与答题详情 |
| `app/lib/providers/` | `KnowledgeProvider`、`ExamBankProvider`、`UpdateProvider`、`ThemeController` |
| `app/lib/services/` | 知识点 seed/解析/存储/导入导出/朗读转换、题库解析/seed/进度存储、选择题与抄材料规则、TTS、更新 |
| `app/lib/models/` | `KnowledgePoint` / `KnowledgeSubPoint`、`KnowledgeProgress`、`ExamQuestion` / `ExamProgress`、`TtsEntry`、`UpdateManifest`、工具箱模型 |
| `app/lib/widgets/` | TTS 面板、更新对话框、进度错误条、选择题技巧面板 |
| `app/lib/theme/` | `AppColors` 与 `buildAppTheme(Brightness)` |
| `app/lib/data/` | 静态工具箱内容 |
| `app/assets/knowledge_points/` | 内置课程正文：马原、史纲、其他三份 Markdown |
| `app/assets/exam_bank/` | 内置题库：`index.md` 与 2003–2026 的 `YYYY.md`；原始 PDF/docx 不进仓库 |
| `app/test/` | 单元/组件测试；共享 fake 在 `test/support/` |
| `app/android/` | Gradle、Manifest、FileProvider、两个 Kotlin 原生通道 |
| `tools/` | `check.sh`、`make_update_manifest.sh`、`setup-release-key.sh` |
| `.github/workflows/` | `ci.yml`、可复用的 `flutter-ci.yml`、tag 触发的 `release.yml` |
| `docs/agents/` | issue tracker、triage labels、domain 约定 |
| `docs/adr/` | 领域与架构决策记录（ADR），从 `0001` 起编号；0003 是知识点内容模型，0004 题库，0005 三 Tab 与作战室移除 |
| `GLOSSARY.md` | 领域术语；写 UI/文档前先对齐用词 |
| 根 `assets/` | 课程页面素材（`course.css`、`quiz.js`），不是应用资源 |

公开仓库白名单以 `.gitignore` 与 `tools/check.sh` 的 `FORBIDDEN` 正则共同约束。`tools/check.sh` 还断言 `app/assets/exam_bank/` 只包含 `index.md` 与 `YYYY.md`、至少跟踪一份题库资产，且仓库不跟踪原始 `pdf/docx/pptx`。`srt/`、`.scratch/`、`澄潇宇一页纸/`、`learning-records/`、`lessons/`、`reference/`、`MISSION.md`、`NOTES.md`、`RESOURCES.md`、`澄潇宇考研政治主张整理.md` 均为本地资料。

## Development Commands

```bash
# 唯一门禁：白名单 → dart format → flutter analyze → flutter test → release 构建 → APK 断言
tools/check.sh
SKIP_BUILD=1 tools/check.sh                       # 约 10 秒，只查代码
TARGET_PLATFORM=android-arm64 tools/check.sh
TARGET_PLATFORM=android-arm64 RELEASE_CERT_SHA256=<sha256> tools/check.sh

# 单步
cd app && dart format --output=none --set-exit-if-changed lib test
cd app && flutter analyze
cd app && flutter test
cd app && flutter test test/knowledge_provider_test.dart
cd app && flutter test test/knowledge_provider_test.dart --plain-name '<用例名或片段>'
cd app && flutter build apk --release
cd app && flutter run -d <device>

# 安装产物
adb install -r app/build/app/outputs/flutter-apk/app-release.apk
```

构建阶段需要 `JAVA_HOME`（必须带 `jlink`；GraalVM 会在 `JdkImageTransform` 失败）与 `ANDROID_HOME`。Gradle 已关闭 SDK/JDK 自动下载（`android.builder.sdkDownload=false`、`org.gradle.java.installations.auto-download=false`）。

**发布**：

1. 修改 `app/pubspec.yaml` 的 `version: X.Y.Z+N`，两段都递增。
2. 运行 `TARGET_PLATFORM=android-arm64 RELEASE_CERT_SHA256=<sha256> tools/check.sh`。
3. `jj describe`，`jj bookmark set main -r @`，`jj git push --bookmark main`。
4. 打 tag 并推送：`jj tag set vX.Y.Z -r @`，`jj git push --tag vX.Y.Z`。
5. `release.yml` 校验 tag 与 versionName 一致、证书匹配，构建 arm64 APK，并上传 `.apk`、`.sha256` 与 `update.json`。

首次发布前运行一次 `tools/setup-release-key.sh`（生成 `~/.config/one-page-politics/` 下的 PKCS12 keystore，并写入 GitHub secrets）。`tools/make_update_manifest.sh` 由 CI 调用生成清单；本机需要 `jq`。

**VCS**：仓库有 `.jj/`，不要执行 Git 写操作，也不要用 `gh pr checkout`。子代理开工前先 `jj new`；`jj describe` 只改当前提交描述，直接在同一提交上编辑会改写共享基线。并行实现用 `~/.local/bin/jj-ws`，规程见 `skill://jj-ws`。GitHub 推送走 HTTPS；必要时先 `gh auth setup-git`。

**Issue 与规格**：issue 在 GitHub Issues（使用 `gh` CLI）管理；规格文件保存在本地 `.scratch/<feature>/spec.md`（不入库）。triage 标签固定为 `needs-triage`、`needs-info`、`ready-for-agent`、`ready-for-human`、`wontfix`。

## Code Conventions & Common Patterns

- **Material 导入**：Flutter 3.50 起统一 `import 'package:material_ui/material_ui.dart';`，不要用 `flutter/material.dart`。
- **文件与命名**：snake_case 文件名；一个文件一个公开主类；私有 widget 以 `_` 前缀放同文件。UI 文案与 doc comment 用简体中文，标识符与 API 名用英文。
- **模型**：不可变；`const` 构造、`final` 字段、手写 `copyWith`（可空字段用 sentinel）与手写 `toJson/fromJson`。不用 freezed / build_runner / 代码生成。
- **枚举**：用 enum + extension getter 提供中文标签，例如 `KnowledgeSubjectX`、`KnowledgeColor`、`KnowledgeFilterX`。
- **状态**：新增全局状态先考虑 `ChangeNotifier` + Provider；不要引入 Riverpod/Bloc 或第二套 DI。
- **异步**：可能被新操作取代的流程用 generation 计数或 token 作废；fire-and-forget 用 `unawaited`；`await` 后检查 `mounted`；控制器/计时器在 `dispose` 中释放。
- **错误**：解析器返回 `KnowledgeParseResult.errors`（文件与行号）；服务抛带 `message` 的类型化异常；Provider 捕获后暴露 `error` / `seedError` / `progressError`，不崩溃。`app/lib` 内不要用 `print`/`debugPrint` 记日志。
- **内容改动**：只改 `app/assets/knowledge_points/*.md` 或对应解析/导入导出测试；保持 `NNN` / `NNN.M` 编号稳定，避免重导时产生重复或缺失。正文变化时递增 `KnowledgeSeedService.revision`，让升级后的安装重新 seed。
- **题库改动**：只改 `app/assets/exam_bank/*.md` 或题库解析/内容校验测试；真题 ID 为 `YYYY-NN`，必须与年份、题号一致并保持稳定，移除真题的进度会被忽略；新增年份要登记到 `index.md`。原始 PDF/docx 不进仓库，新增/修订后运行 `SKIP_BUILD=1 tools/check.sh`。
- **编号与颜色**：知识点 ID 是三位编号 `NNN`，子知识点是 `NNN.M`；颜色标签只表示原稿视觉强调，不推断考点语义，也不显示字面标签。
- **权限与门禁联动**：release 必须声明 `INTERNET` 与 `REQUEST_INSTALL_PACKAGES`，禁止存储权限。改 Manifest、版本或更新逻辑时同步更新 `tools/check.sh` 的断言与测试。
- **测试替身**：手写 fake（`implements` 接口或 `extends` 真类），不用 mockito/mocktail；平台通道用 `TestDefaultBinaryMessengerBinding` 模拟。
- **依赖**：新增包或改变构建/状态管理方案前先讨论；当前生产依赖只有 `material_ui`、`provider`、`path_provider`、`shared_preferences`、`file_picker`、`flutter_tts`。

## Important Files

| Path | Why |
|---|---|
| `app/lib/main.dart` | 组合根与 Provider 装配 |
| `app/lib/pages/home_shell.dart` | 三 Tab 外壳与启动更新提示 |
| `app/lib/services/knowledge_seed_service.dart` | 内置三份 Markdown、seed 修订号与重导判定 |
| `app/lib/services/knowledge_point_parser.dart` | 知识点审阅稿语法、编号、颜色、页码与标题说明 |
| `app/lib/providers/knowledge_provider.dart` | 知识点库、搜索、筛选、导入预览与进度中心 |
| `app/lib/services/knowledge_point_storage.dart` / `knowledge_progress_storage.dart` | `knowledge_points.json` 与 `knowledge_point_progress.json` |
| `app/lib/services/json_file_store.dart` | 知识点 JSON 的原子写入、备份恢复与损坏隔离 |
| `app/lib/services/knowledge_point_exporter.dart` | 知识点库导出为可重新导入的 Markdown |
| `app/lib/services/knowledge_tts.dart` | 把知识点标题与正文转成朗读条目 |
| `app/lib/services/exam_question_parser.dart` | 题库 Markdown 语法、ID、选项、答案与知识点引用校验 |
| `app/lib/services/exam_bank_seed_service.dart` | `index.md` 与年份资产加载 |
| `app/lib/services/exam_progress_storage.dart` | `exam_progress.json` 的原子写入、备份恢复与损坏隔离 |
| `app/lib/providers/exam_bank_provider.dart` | 真题、筛选、统计、答题、标星与知识点反链 |
| `app/lib/pages/exam/` | 真题列表、筛选与答题详情 |
| `app/lib/pages/settings_page.dart` | 统计、清空数据、版本与更新 |
| `app/lib/pages/knowledge/` | 知识点列表、详情、搜索、导入/导出与进度反馈 |
| `app/lib/services/tts_service.dart` | 播放状态机、暂停、降级与看门狗 |
| `app/lib/services/tts_engine.dart` / `deepseek_tts_engine.dart` / `tts_audio_store.dart` | 系统/云 TTS 与原生音频通道 |
| `app/lib/services/tts_service_factory.dart` | 按设置组装 TTS 后端 |
| `app/lib/services/update_service.dart` / `update_gateway.dart` | 清单获取、下载、校验、安装 |
| `app/lib/models/update_manifest.dart` | 清单 schema 与字段校验 |
| `app/lib/providers/update_provider.dart` | 24h 静默检查、进度、安装门控 |
| `app/lib/pages/tab3_toolbox_page.dart` + `data/toolbox_seed_data.dart` | 静态工具箱内容 |
| `app/lib/pages/copy_material_page.dart` | 抄材料技巧页：真题样例、粘贴分析、帽子/车轱辘模板 |
| `app/lib/widgets/exam_technique_sheet.dart` | 真题答题页的选择题技巧底部面板 |
| `app/lib/services/exam_technique_rules.dart` | 墓碑词匹配、最后设问、抄材料分析与模板生成（纯 Dart） |
| `app/assets/knowledge_points/*.md` | 内置课程正文 |
| `app/assets/exam_bank/*.md` | 内置题库（`index.md` + `YYYY.md`） |
| `app/pubspec.yaml` / `app/analysis_options.yaml` | 版本、依赖、lint |
| `app/android/app/src/main/AndroidManifest.xml` / `MainActivity.kt` | 权限、FileProvider、原生通道注册 |
| `app/android/app/build.gradle.kts` | signing、ABI 过滤、SDK/Java 版本 |
| `tools/check.sh` | 唯一校验入口 |
| `.github/workflows/flutter-ci.yml` / `release.yml` | CI 与发布 |
| `README.md` / `app/README.md` / `app/docs/device-acceptance.md` | 使用、构建、真机/模拟器验收 |

文档可能滞后：版本以 `app/pubspec.yaml` 为准；`app/README.md` 的版本号、`device-acceptance.md` 的测试数量与 APK 哈希是历史记录，不要当作当前值。领域决策记录在 `docs/adr/`，从 `0001` 起编号。

## Runtime/Tooling Preferences

- **Flutter/Dart**：CI 固定 Flutter `3.50.0`、Dart `^3.14.0`；本机使用 stable。Android compileSdk/targetSdk `36`，minSdk `24`。
- **JDK/Gradle**：CI 用 Temurin JDK `25`；Gradle `9.5.0`、AGP `9.3.1`、Kotlin `2.4.20`，Java/Kotlin target `17`。
- **签名**：release 使用专用 PKCS12 keystore；`key.properties` 存在时启用 release signing，否则回退 debug 签名。keystore 丢失将无法发布可覆盖安装的新版本，必须离线备份。
- **工具链安装**：任何 JDK/SDK/NDK/CMake/Gradle/字体/镜像的下载或升级都必须先征得同意；不要修改全局 `flutter config`、`~/.gradle/gradle.properties`、`JAVA_HOME` 等配置。
- **VCS**：jj；不要用 Git 写命令。提交信息跟随仓库历史语言；无历史时用中文，类型前缀保持英文。
- **Hooks**：当前仓库没有 `lefthook.yml`，不要假设 pre-commit/pre-push 会自动跑检查；推送前手动执行 `tools/check.sh`。
- **技能锁**：`skills-lock.json` 当前为空（`{"version":2,"skills":{}}`）。
- **网络边界**：除可选的 DeepSeek TTS 与 GitHub Releases 更新检查外，不引入后端、分析或遥测。

## Testing & QA

- 框架：仅 `flutter_test`；现有 31 个测试文件、259 个测试。没有 `integration_test/`、golden、mockito、`dart_test.yaml` 或覆盖率门槛。
- 目录：测试名与被测模块对应（`knowledge_point_parser_test.dart`、`knowledge_provider_test.dart`、`knowledge_seed_test.dart`、`tts_service_test.dart` 等）；共享 fixture 放 `app/test/support/`。
- 常用模式：
  - `SharedPreferences.setMockInitialValues({...})` 后 `await SharedPreferences.getInstance()`。
  - 临时目录 `Directory.systemTemp.createTemp(...)`，`tearDown` 递归删除。
  - 平台通道用 `setMockMethodCallHandler` / `handlePlatformMessage`，`tearDown` 清理。
  - 下载测试用本机 `HttpServer`（支持 Range/416/取消）；时间与随机数用注入的 `clock`/`now`/`Random(seed)`。
  - 长异步用 `Completer` 门控与带超时的 `waitFor`；widget 测试用 `pumpAndSettle()`，防抖用显式 `pump(Duration)`。
- 命令：

```bash
cd app && flutter test
cd app && flutter test test/update_service_test.dart
cd app && flutter test test/update_service_test.dart --plain-name '<用例名或片段>'
cd app && flutter test --coverage      # 生成 app/coverage/lcov.info，非门禁
```

- 交付前至少运行 `SKIP_BUILD=1 tools/check.sh`；推送或发布前运行完整 `tools/check.sh`。CI 的 `ci.yml` 在 push `main`/`device-tts-release` 与 PR 上调用同一脚本。
- 真机/模拟器验收记录在 `app/docs/device-acceptance.md`；音频、系统 TTS、安装器与签名覆盖安装必须用真机确认，模拟器无音频，不能替代听感结论。

## Agent skills

### Issue tracker

Issues live in the repo's GitHub Issues (Qxy0happy/one-page-politics). See `docs/agents/issue-tracker.md`.

### Triage labels

Five canonical triage roles using the default label strings. See `docs/agents/triage-labels.md`.

### Domain docs

Single-context: root `GLOSSARY.md` plus `docs/adr/`. See `docs/agents/domain.md`.
