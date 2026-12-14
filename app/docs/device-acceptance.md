# 真机验收记录

配套文档：[app/README.md](../README.md)；验收流程依据 [spec.md §6](../../.scratch/one-page-politics-device/spec.md)。

执行规则：

- 在飞行模式下按顺序执行；每项记录“通过 / 失败 / 待人工”与证据位置（截图文件名、日志片段或命令输出）。
- 只记录实际观察到的结果，不预填构建产物数据；构建结果由 release 构建任务写入“构建与静态检查”。
- 2026-11-20 已连接真机 HONOR AAK-AN00 完成七步检查；模拟器结果不再替代真机结论。无中文 TTS 引擎一项因设备上没有现成的无中文引擎而未复现，单独标注。

> 以下记录对应 DeepSeek 云语音加入之前的版本。当前 release 主清单已声明 `android.permission.INTERNET`，用于可选的 DeepSeek 后端；“无网络权限”一项不再适用，系统语音仍可离线使用。新增能力的规格与验收项见 [.scratch/deepseek-tts/spec.md](../../.scratch/deepseek-tts/spec.md)。

## 2026-11-21 增量构建记录

- 构建：`cd app/android && JAVA_HOME=/usr/lib/jvm/java-27-openjdk ./gradlew assembleRelease`；`assembleRelease` 成功，约 1 分 30 秒。
- 产物：`app/build/app/outputs/flutter-apk/app-release.apk`，54,640,110 字节（约 52.1 MiB），versionName `1.1.0`、versionCode `2`，SHA-256 `411963a8bbe12d792257bc0a989647155ee4e5aa856f0c7cd7184565612e672c`。
- 权限：`aapt2 dump permissions` 显示 `android.permission.INTERNET` 与 AndroidX 私有权限；INTERNET 仅用于可选的 DeepSeek 后端。
- 签名：沿用本机 debug 签名，`apksigner` 证书 SHA-256 摘要 `9ee59fcf9f36e0699079ae7ce2d7ce1f94215010db5a3b0373d19bbc41e97e50`。
- 已覆盖：Dart 静态检查、92 项单元与组件测试、原生 Kotlin 编译、完整 release 打包、清单权限与签名核对。
- 未覆盖：真实 DeepSeek API Key 下的合成、`filesDir/tts_cache` 落盘、AAC 听感与两处停顿；本次 `adb devices` 为空，需要真机人工确认。

## 环境与产物

| 字段 | 值 | 采集方式 |
|---|---|---|
| 记录日期 / 记录人 | 2026-11-20；构建、模拟器回归、真机操作由代理执行；中文语音可用性由用户确认 | — |
| 设备型号 | HONOR `AAK-AN00`（`AAK_AN00`，序列号 `A4UF6R6113000198`） | `adb shell getprop ro.product.model` |
| Android 版本 | 16（SDK 36；`ro.build.version.release=16`） | `adb shell getprop ro.build.version.release` |
| 系统 TTS 引擎 | `com.hihonor.voiceengine`（验收中曾临时切换到 `com.google.android.tts`，结束后已恢复） | 播控条诊断行，或 `adb shell settings get secure tts_default_synth` |
| 所选语言 | `zh-Hans`（HONOR 引擎）；Google TTS 下为 `zh-CN` | 播控条诊断行，或 `adb shell settings get secure tts_default_locale` |
| APK 版本（versionName+code） | `1.0.0`（versionCode `1`） | `aapt2 dump badging app-release.apk \| head -1` |
| APK 路径 | `app/build/app/outputs/flutter-apk/app-release.apk` | 构建输出 |
| APK 大小 | `52 582 418` 字节（约 50.1 MiB） | `stat -c '%s' app-release.apk` |
| SHA-256 | `4b13a8cbe49740de78bbf8a8c44ddb44a643bef1fb67b3d10185ab0706b97b23` | `sha256sum app-release.apk` |
| 签名证书摘要 | 主题 `C=US, O=Android, CN=Android Debug`；SHA-256 `9ee59fcf9f36e0699079ae7ce2d7ce1f94215010db5a3b0373d19bbc41e97e50` | `apksigner verify --print-certs app-release.apk` |

## 构建与静态检查

由 release 构建任务于 2026-11-20 执行，以下为实际输出摘要。

| 检查项 | 命令 | 结果 | 证据 |
|---|---|---|---|
| 静态分析 | `cd app && flutter analyze` | 通过：`No issues found! (ran in 1.1s)` | 终端输出 |
| 单元/组件测试 | `cd app && flutter test` | 通过：`+47: All tests passed!`（47 个测试） | 终端输出 |
| release 构建 | `cd app && flutter build apk --release` | 成功：`Built build/app/outputs/flutter-apk/app-release.apk (52.6MB)`，Gradle `assembleRelease` 用时 55.3s；为 TTS 试听隔离与状态辅助的复查修复后重建，体积与上次一致，SHA-256 更新 | 终端输出、APK 路径 |
| 无网络权限 | `aapt2 dump permissions app-release.apk` | 通过：只列出 `com.qxyhappy.one_page_politics.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION`，无 `android.permission.INTERNET`，无需 merger 移除规则 | 见本节末输出摘要 |
| TTS 服务查询 | `aapt2 dump xmltree --file AndroidManifest.xml app-release.apk` | 通过：`<queries>` 保留 `android.intent.action.TTS_SERVICE`（另有 `PROCESS_TEXT`、`GET_CONTENT`） | 见本节末输出摘要 |
| 签名有效 | `apksigner verify --print-certs app-release.apk` | 通过：`Signer #1 certificate DN: C=US, O=Android, CN=Android Debug`；证书 SHA-256 `9ee59fcf9f36e0699079ae7ce2d7ce1f94215010db5a3b0373d19bbc41e97e50` | 终端输出 |
| 包名/版本/SDK | `aapt2 dump badging app-release.apk` | 通过：包名 `com.qxyhappy.one_page_politics`、`versionCode='1'`、`versionName='1.0.0'`、`minSdkVersion:'24'`、`targetSdkVersion:'36'`、`compileSdkVersion='36'` | 终端输出 |

命令输出摘要：

```text
$ sha256sum app-release.apk
4b13a8cbe49740de78bbf8a8c44ddb44a643bef1fb67b3d10185ab0706b97b23  app-release.apk

$ aapt2 dump permissions app-release.apk
package: com.qxyhappy.one_page_politics
permission: com.qxyhappy.one_page_politics.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION
uses-permission: name='com.qxyhappy.one_page_politics.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'

$ aapt2 dump xmltree --file AndroidManifest.xml app-release.apk   # 节选
E: intent
    E: action
        A: android:name="android.intent.action.TTS_SERVICE"
E: intent
    E: action
        A: android:name="android.intent.action.GET_CONTENT"
```

说明：`DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` 是 AndroidX Core 自动生成的应用私有签名级权限，不是网络权限；release 清单不含 `INTERNET`。

## 代理回归（无头模拟器，2026-11-20）

本节记录代理在最终产物上的无头模拟器回归。所用的 APK 即“环境与产物”与“构建与静态检查”记录的最终 release 包（复查修复后重建，SHA-256 `4b13a8cbe49740de78bbf8a8c44ddb44a643bef1fb67b3d10185ab0706b97b23`，52 582 418 字节），未使用修复前的旧包。模拟器无音频、无真实语音引擎配置，因此下列结果只证明构建、安装、启动、四 Tab 与播控条结构，不构成听感或系统语音设置结论。

命令与结果：

```bash
$ sha256sum app/build/app/outputs/flutter-apk/app-release.apk   # 本节回归所用产物
4b13a8cbe49740de78bbf8a8c44ddb44a643bef1fb67b3d10185ab0706b97b23  …/app-release.apk

$ adb install -r app-release.apk
Performing Streamed Install
Success
```

`flutter analyze` 与 `flutter test` 的结果见“构建与静态检查”（同一提交、同一产物：0 issue、47 个测试通过）；本轮回归只重跑设备侧步骤。

| 步骤 | 命令 | 结果 |
|---|---|---|
| 启动模拟器 | `emulator -avd medium_phone -no-window -no-audio -no-boot-anim -no-snapshot-save` | 成功，设备连上后 `sys.boot_completed=1`，全过程约 14 秒；设备 `emulator-5554`，Android 16（`ro.build.version.release=16`），型号 `sdk_gphone64_x86_64` |
| 安装 | `adb install -r app-release.apk` | `Success`；`dumpsys package` 显示 `versionName=1.0.0`、`versionCode=1`、`minSdk=24`、`targetSdk=36` |
| 冷启动 | `adb shell am start -W -n com.qxyhappy.one_page_politics/.MainActivity` | `Status: ok`，`LaunchState: COLD`，`TotalTime: 2569`；`dumpsys activity` 中 `topResumedActivity` 为该 Activity，且保持前台 |
| 四 Tab | `uiautomator dump` | 底部四个 Tab 均存在：`一页纸 · Tab 1 of 4`、`反射场 · Tab 2 of 4`、`工具箱 · Tab 3 of 4`、`作战室 · Tab 4 of 4` |
| 内置内容 | 同上 dump | 标题 `一页纸\n549 / 549 条`；分类按钮 `马原 142`、`史纲 199`、`思修 33`、`新思想 114`（另有 `二轮冲刺 201`、`仅标星 0`、`仅模糊 0`、`全部`）；条目卡片含题干与解析，三态按钮 `眼熟 / 模糊 / 标星` 可见 |
| 磨耳朵面板 | 点击 `磨耳朵` 后再次 dump | 面板标题 `离线磨耳朵`；诊断行 `引擎 com.google.android.tts · 语言 zh-CN`；`试听` 按钮、进度 `0 / 0`、语速 `1.0x / 1.25x / 1.5x`、`单列表循环`、说明文字均可见；点 `关闭并停止朗读` 后回到主列表（`549 / 549 条` 重新可见），Activity 仍为 resumed |
| 异常日志 | `adb logcat -d \| grep -icE "FATAL EXCEPTION\|E/flutter\|Unhandled Exception\|ANR in com.qxyhappy"` | 输出 `0`（无匹配）；应用进程 `pidof` 存活（`5000`） |
| 收尾 | `adb emu kill` | `OK: killing emulator, bye bye`；`adb devices` 列表为空，无 emulator/qemu-system 残留进程 |

注：模拟器内预装的 `com.android.cli.interact.instrumentation` 会占用 UiAutomation 注册导致首次 `uiautomator dump` 返回空层级（`java.lang.IllegalStateException: UiAutomationService … already registered!`）。执行 `adb shell am force-stop com.android.cli.interact.instrumentation`、待界面渲染后重跑 dump 即正常。该问题属于模拟器环境，与应用无关。

结论：最终产物在模拟器上的安装、冷启动、四 Tab、549 条内置内容、磨耳朵面板诊断/试听/语速/循环控件均通过，无崩溃与 ANR 记录；模拟器无音频，以下人工项仍未覆盖。模拟器报告的引擎与语言来自其自带 Google TTS 配置，不作为真机语音设置证据。

## 真机验收（HONOR AAK-AN00，2026-11-20）

设备：HONOR `AAK-AN00`，Android 16（SDK 36），1272×2800 / 560 dpi。应用此前未安装；本轮为全新安装，验收结束后已用“清空全部数据”恢复到 549 条、0 进度的初始状态。

关键命令：

```bash
adb devices -l
# A4UF6R6113000198 device product:AAK-AN00 model:AAK_AN00

adb install -r app/build/app/outputs/flutter-apk/app-release.apk
# Success

adb shell am start -W -n com.qxyhappy.one_page_politics/.MainActivity
# Status: ok；首次冷启动 TotalTime: 204，飞行模式冷启动 198，覆盖安装后 202
```

关键观察：

| 项目 | 结果 |
|---|---|
| 内置内容 | 首次启动 `549 / 549 条`；导入验收条目后 `550 / 550 条`；清空后回到 `549 / 549 条` |
| TTS 诊断 | HONOR 引擎：`引擎 com.hihonor.voiceengine · 语言 zh-Hans`；临时切到 Google TTS：`引擎 com.google.android.tts · 语言 zh-CN` |
| 试听 | 面板显示“试听中…”后正常回到“试听”，无失败 SnackBar；用户在媒体音量约 11/16 时确认中文语音可用。初始媒体音量为 0/16（静音），验收后已恢复为 0 |
| 整队朗读 | 进度从 `1 / 550` 前进到 `2 / 550`；暂停后停在 `3 / 549`，3 秒内不前进；继续后到 `4 / 549`；下一条 `5 / 549`，上一条 `4 / 549` |
| 语速/循环 | `1.25x`、`1.5x`、`1.0x` 逐项选中状态正确；`单列表循环` 可打开 |
| 持久化 | 标星 1、模糊 12（是非训练产生）、真题 `Mock1_acceptance` 26 分（10 + 8×2）、遍数 1、计时器 `29:55`；`am force-stop` 后重开仍为计时器 `29:36`、标星 1、模糊 12、真题 26 分、遍数 1 |
| 覆盖安装 | 标星 1 后 `adb install -r` 成功；重开后仍为 `549 / 549 条`、`仅标星 1`，数据未被清除 |
| 飞行模式 | `cmd connectivity airplane-mode enable` 后 `airplane_mode_on=1`，冷启动 `550 / 550 条`，TTS 队列推进到 `2 / 550`；随后 `disable`，移动数据恢复 `IN_SERVICE` |
| 导入 | 选择 `device_acceptance.md`：预览“新增 1、更新 0、保留 0、缺失 549”；确认后 `550 / 550 条` |
| 导出 | 保存 `one_page_politics_2026-11-20.md`，文件 `73 131` 字节 |
| 导出再导入 | 预览“新增 0、更新 550、保留 0、缺失 0”；确认后仍为 `550` 条，标星/模糊/真题保持 |
| 反射场 | 是非滑卡进入 `1 / 15` 并判定后到 `2 / 15`；帽子配对第一批 4 组全部匹配后进入 `第 2 / 4 批`；双胞胎辨析选择“五四运动”后显示“回答正确”与 A/B 特征；政经计算器利润题输入 `60` 后显示“回答正确”与算式 |
| 工具箱 | 两段均可切换；单选卡展开显示 5 条；十二＋一角度、三位一体（“高质量发展”生成原因/意义/措施）、戴帽子句式、分科目口袋卡均可见 |
| 作战室 | 双计时器、遍数、真题记录、CustomPainter 折线图（0–50、35/40 虚线、26 分点）均可见并可用 |
| 清空全部数据 | 二次确认后回到 `549` 条、模糊 0、标星 0、真题 0、遍数 0、计时器 `30:00` |
| 收尾 | 删除设备上的验收 `.md` 与导出文件；媒体音量恢复 0；`svc power stayon false`；TTS 引擎恢复 `com.hihonor.voiceengine`；飞行模式关闭 |

未覆盖：设备上没有现成的“无中文 TTS 引擎”。把默认引擎切到 Google TTS 后仍有 `zh-CN`，因此“系统未安装中文语音”的不可用面板与重试路径未能在真机复现；该路径由 `tts_service_test.dart` 的不可用/重试用例覆盖。

## 七步真机检查

| # | 检查项 | 操作要点 | 结果 | 证据 |
|---|---|---|---|---|
| 1 | 冷启动与内置内容 | 飞行模式下从最近任务清除后冷启动，确认内置一页纸加载完成、条目可滚动 | 通过：飞行模式冷启动 `Status: ok`，`550 / 550 条`（验收时；清空后 `549`），四 Tab、条目卡与三态按钮正常，滚动无异常 | 见“真机验收”关键观察 |
| 2 | 磨耳朵初始化 | 打开磨耳朵，确认诊断行显示引擎与所选语言，“试听”朗读固定短句且不改队列与学习状态 | 通过：诊断行 `引擎 com.hihonor.voiceengine · 语言 zh-Hans`；试听从“试听中…”正常回到“试听”，无失败 SnackBar；用户确认中文语音可用 | 见“真机验收”；音频可用性由用户确认 |
| 3 | 整队朗读控制 | 开始朗读，逐项验证暂停/继续、上一条/下一条、1.0x/1.25x/1.5x 语速、单列表循环与进度显示 | 通过：`1/550→2/550`；暂停停在 `3/549`，继续 `4/549`；下一条 `5/549`，上一条 `4/549`；三档语速选中状态正确；循环开关可打开 | 操作序列见“真机验收” |
| 4 | 无中文语音与恢复 | 在系统设置停用中文语音或切换到无中文引擎，重开播控条确认提示与“重试”；恢复语音后重试成功 | 部分通过：临时把默认引擎切到 `com.google.android.tts`，应用正确选择 `zh-CN`；恢复 `com.hihonor.voiceengine` 后回到 `zh-Hans`。设备上没有现成的无中文引擎，不可用面板与重试未在真机复现，由 47 个测试覆盖 | 引擎切换命令与诊断行见“真机验收” |
| 5 | 学习状态持久化 | 设置若干条三态与标星、记录一套真题、启动计时器，强制停止应用后重开，确认全部保留 | 通过：标星 1、模糊 12、真题 26 分、遍数 1、计时器 `29:55`；`am force-stop` 后重开为计时器 `29:36`，其余全部保留；同签名 `adb install -r` 覆盖安装后标星仍为 1 | 见“真机验收” |
| 6 | Markdown 导入/导出 | 用系统文件选择器导入 `.md`，确认摘要与写入；导出后再次导入，确认按 `id` 命中而非重复新增 | 通过：导入预览“新增 1、更新 0、缺失 549”，确认后 `550` 条；导出 `73 131` 字节；导出再导入预览“新增 0、更新 550、缺失 0”，确认后仍为 `550` 条，进度保留 | 见“真机验收” |
| 7 | 其余功能走查 | 反射场四种模式、工具箱两段、作战室计时/计分/折线图各走通一遍 | 通过（关键交互）：是非 `1/15→2/15`；配对第一批 4 组全消后进入 `2/4`；双胞胎选择“五四运动”后显示“回答正确”与 A/B 特征；计算器利润题 `60` 正确并显示算式；工具箱两段与三位一体可用；作战室计时、真题记录、35/40 折线图可见。未完整跑完每局全部题量，逻辑由 47 个测试覆盖 | 见“真机验收” |

任何一项失败时记录复现步骤；TTS 异常另附日志：

```bash
adb logcat -d | grep -iE "tts|texttospeech|speech" > tts-logcat.txt
```

## 人工检查点（真机验收后）

- [x] 真机音频可用性：用户确认中文语音可用；详细音质、断句与语速舒适度未量化。
- [x] 系统“文字转语音输出”中的引擎切换：HONOR 与 Google TTS 均可用，均能选中中文；验收后恢复 HONOR 引擎。
- [x] 飞行模式下的离线冷启动与朗读：冷启动 `550` 条，队列推进到 `2/550`。
- [x] 暂停/继续、上一条/下一条、三档语速、循环与进度：真机逐项通过。
- [x] 同签名覆盖安装：`adb install -r` 成功，标星与条目数据保留。
- [x] 七步中除“无中文引擎降级”外的项目。
- [ ] 无中文 TTS 引擎/停用中文语音数据的降级复现：设备上两个引擎都带中文；需要在系统设置中停用中文语音数据，或安装一个不含中文的引擎后再验证。
- [ ] 音质主观评价（可选）：如需量化断句、语速舒适度，建议由用户按日常听力习惯再听一轮。

结论：真机验收通过（1–3、5–7 通过；第 4 项的无中文降级路径因设备上没有现成无中文引擎而未复现，已由单元测试覆盖）。最终 APK 为 `4b13a8…`，应用在验收后已清空测试数据并恢复到 `549` 条、0 进度；媒体音量、常亮、飞行模式与 TTS 引擎均已恢复。

## 应用内更新验收（2026-11-21，模拟器）

应用内更新需要两个同签名、versionCode 递增的构建，以及一个可被设备访问的更新源。正式发布包为 arm64-v8a；下面的模拟器流程用 x86_64 构建验证清单获取、下载、校验、权限提示与系统安装器链路，不替代真机的最终安装确认。

本次实测环境：`sdk_gphone64_x86_64`，Android 16（SDK 36）；首包 `1.2.0（3）`，次包 `1.2.1（4）`，均为 x86_64、本机 debug 签名，更新源为宿主机 `http://10.0.2.2:8000`。正式包为 arm64-v8a 与专用签名。

### 构建

首包（v1.2.0，versionCode 3）：

```bash
cd app
flutter build apk --release --target-platform android-x64 \
  --build-name=1.2.0 --build-number=3 \
  --dart-define=UPDATE_MANIFEST_URL=http://10.0.2.2:8000/update.json \
  --dart-define=ALLOW_INSECURE_UPDATE=true
cp build/app/outputs/flutter-apk/app-release.apk /tmp/update-acceptance/first.apk
```

次包（v1.2.1，versionCode 4）：同样的命令，改 `--build-name=1.2.1 --build-number=4`，输出为 `second.apk`。两次必须使用同一签名（本地默认为 `~/.android/debug.keystore`）。

### 本地更新源

```bash
mkdir -p /tmp/update-acceptance
cd /tmp/update-acceptance
cp /path/to/second.apk one-page-politics-1.2.1.apk
SHA="$(sha256sum one-page-politics-1.2.1.apk | awk '{print $1}')"
SIZE="$(stat -c %s one-page-politics-1.2.1.apk)"
jq -n --arg sha "$SHA" --argjson size "$SIZE" '{
  schemaVersion: 1,
  versionCode: 4,
  versionName: "1.2.1",
  minSdk: 24,
  publishedAt: "2026-11-21T12:00:00Z",
  notes: "验收用更新",
  apk: {url: "http://10.0.2.2:8000/one-page-politics-1.2.1.apk", size: $size, sha256: $sha}
}' > update.json
python3 -m http.server 8000 --bind 0.0.0.0
```

模拟器通过 `10.0.2.2` 访问宿主机；`ALLOW_INSECURE_UPDATE=true` 只用于本地联调，正式构建不设置。

### 步骤与结果

| # | 检查项 | 操作要点 | 结果 | 证据 |
|---|---|---|---|---|
| 1 | 首包安装与启动 | `adb install -r first.apk`，冷启动，确认版本卡显示 `1.2.0（3）` | 通过：安装成功；版本卡显示 `当前 1.2.0（3）` | 模拟器截图 |
| 2 | 静默检查 | 启动后等待 SnackBar“发现新版本 v1.2.1”；点“查看”进入作战室 | 通过：启动后出现 SnackBar `发现新版本 v1.2.1`；本地 HTTP 日志 `GET /update.json 200` | 服务日志、截图 |
| 3 | 更新对话框 | 版本卡点“查看”，确认版本、大小、日期与说明；点“稍后”后保留“新版本”入口 | 通过：显示 `发现新版本 v1.2.1`、`当前版本 1.2.0（3）`、`19.4 MB · 2026-11-21` 与说明；`稍后` 后版本卡保留 `新版本 v1.2.1 / 查看` | 截图 |
| 4 | 下载与续传 | 点“下载并安装”，观察进度；中途取消，再次下载应从 `.part` 续传 | 部分通过：点击后日志出现 `GET /one-page-politics-1.2.1.apk 200`，下载与校验完成；取消/续传未在模拟器重复，由 `update_service_test.dart` 的 Range、取消与 416 用例覆盖 | 服务日志、测试输出 |
| 5 | 校验与安装 | 下载完成后显示校验，再调起系统安装器；允许“安装未知应用”并确认安装 | 通过：未授权时打开系统“安装未知应用”页；授权后点“下载并安装”调起 `PackageInstallerActivity`，确认后安装成功 | 截图、`dumpsys window` |
| 6 | 升级结果 | 返回应用后版本卡显示 `1.2.1（4）`；再次检查显示已是最新 | 通过：`dumpsys package` 显示 `versionCode=4`、`versionName=1.2.1`；版本卡 `当前 1.2.1（4）`，无更新提示 | 命令输出、截图 |
| 7 | 校验失败 | 把 `update.json` 的 `sha256` 改错，手动检查应显示 SHA-256 不一致且不调起安装器 | 未执行：Dart 层“校验失败不调起安装器”由 `update_provider_test.dart` 覆盖；原生 SHA-256 计算未在模拟器构造错包 | 测试输出、代码审查 |
| 8 | 签名不一致 | 用另一把 keystore 签次包，校验应显示签名不一致且不调起安装器 | 未执行：同一单元测试覆盖 `VerifyResult` 失败路径；原生签名比对未在模拟器构造异签名包 | 测试输出、代码审查 |

补充观察：首包发现 `1.2.1` 后强制停止并重开，24 小时缓存内未重复请求 `update.json`，版本卡与 SnackBar 仍从本地保存的清单恢复；升级到 `1.2.1（4）` 后更新提示清除。

失败时记录 `adb logcat -d | grep -iE "update|packageinstaller|PackageInstaller"` 的相关片段，并附截图。

结论：应用内更新主链路在模拟器上通过（清单获取、对话框、下载、权限、系统安装器、升级到 `1.2.1/4`）。负向的 SHA-256/签名不一致路径未在模拟器构造，分别由单元测试与代码审查覆盖；真机 OEM 安装器、正式 arm64 包与专用签名包仍需在发布前人工确认。

## DeepSeek 真机回归（2026-11-21）

设备：HONOR `AAK-AN00`，Android 16（SDK 36），应用 `1.2.2`（5），使用真机已保存的 DeepSeek API Key。

- 现象：整队朗读时连续 6 条失败，横幅为「播报异常 · 已跳过 6 条 · 播放器错误（1/-2147483648）」；`logcat` 显示 `NuPlayerDriver: notifyPrepareCompleted -2147483648` 与 `MediaPlayerNative: error (1, -2147483648)`。
- 取证：应用缓存 `files/tts_cache` 中只有 `.wav`、没有 `.m4a`；试听句对应的 `a5ecd6e27da7338d.wav` 头部为 `RIFF ff ff ff ff … data ff ff ff ff`，实际格式为 24 kHz / 16 位 / 单声道 PCM。取证期间临时安装同签名可调试包读取私有目录，随后恢复正式 release。
- 根因：DeepSeek 边合成边返回，流式 WAV 的长度字段是占位值 `0xFFFFFFFF`；`WavPcmParser` 因声明长度超过文件而放弃解析，退回保存原始 WAV，`MediaPlayer` 无法准备播放。
- 修复：解析 `data` 块时按实际剩余字节截断；回退 WAV 重写 RIFF 与 `data` 长度；缓存键前缀由 `v1` 升为 `v2`，避免复用旧文件。
- 验证：修复后试听与整队朗读正常，日志使用 `c2.android.aac.decoder`（AAC/M4A 路径），无 `MediaPlayer` 错误，队列由 `1 / 549` 前进到 `2 / 549`；`tools/check.sh` 全量通过（125 个测试、release 构建与 APK 断言），549 条内容保留。

## 知识点库迁移验收（2026-12-07，Android 模拟器）

本节对应知识点迁移 ticket 05，运行在 Android 模拟器 `sdk_gphone64_x86_64`（AVD `medium_phone`，Android 16 / SDK 36，1080×2400 / 420 dpi），**不是真机**；模拟器无音频输出，听感结论不适用。检查项与操作步骤来自 `.scratch/knowledge-points-migration/issues/05-migration-acceptance-release.md` 与本地操作手册。

### 环境与产物

| 字段 | 值 |
|---|---|
| 设备 | `emulator-5554`，`sdk_gphone64_x86_64`，Android 16（SDK 36），1080×2400 / 420 dpi |
| 应用 | `com.qxyhappy.one_page_politics` 1.2.4（versionCode 7） |
| 门禁 | `TARGET_PLATFORM=android-arm64 tools/check.sh`：`dart format` 无改动、`flutter analyze` 无问题、`flutter test` **210 个全部通过**、release 构建与版本/权限/ABI/签名断言全部通过；写入本记录后按同一命令重跑，结果一致，上表哈希取自重跑产物 |
| arm64 侧载包 | `~/.cache/one-page-kp-notes/artifacts/one-page-1.2.4-arm64.apk`；19 365 812 字节；仅 `arm64-v8a`；SHA-256 `7fbf22e91bdb95486a3f6e4cc338c65b02e4358ebc79072f423e9b17df0a1fcd` |
| x86_64 验收包 | `~/.cache/one-page-kp-notes/artifacts/one-page-1.2.4-x64.apk`；20 732 296 字节；仅 `x86_64`；SHA-256 `99b8fa907b76125e0304ee5908820b5ed09f1c0d35b158df1108f7dd3e501c4b` |
| 签名 | `app/android/key.properties` 不存在，release 回退本机 debug 签名；两个包证书均为 `CN=Android Debug`，SHA-256 `9ee59fcf9f36e0699079ae7ce2d7ce1f94215010db5a3b0373d19bbc41e97e50`，未使用专用 release keystore |
| 截图 | `~/.cache/one-page-kp-notes/artifacts/`（仓库外；文件名见各检查项） |

构建与安装命令：

```bash
cd app && flutter build apk --release --target-platform android-x64
cp build/app/outputs/flutter-apk/app-release.apk <artifacts>/one-page-1.2.4-x64.apk
cd .. && TARGET_PLATFORM=android-arm64 tools/check.sh
adb uninstall com.qxyhappy.one_page_politics   # 磁盘仅约 0.8 GB 可用，先卸载旧包
adb install -r <artifacts>/one-page-1.2.4-x64.apk
```

导入用三份审阅稿位于本机 `/sdcard/Download/kp/`（`马原.md`、`史纲.md`、`其他.md`），未加入仓库或 assets。

### 检查项与结果

| # | 检查项 | 结果 | 证据 |
|---|---|---|---|
| 1 | 全新安装后一次导入马原/史纲/其他 | 通过：导入预览 `新增 100 / 更新 0 / 缺失 0`；导入后索引为 `100 / 知识点 / 53 / 子知识点 / 36 / 马原 / 58 / 史纲 / 6 / 其他`，`全部 100`、`未读 100`、`标星 0`，无错误提示 | `24-index.png` |
| 2 | 颜色渲染 | 通过：001 与 095 正文按原稿显示多色（琥珀/蓝/红），界面无字面 `<red>` 等标签 | `25-detail-001.png`、`09-subpoint-search.png` |
| 3 | 子知识点 | 通过：095 详情显示 `子知识点 2`，并列出 `095.1`、`095.2` | `09-subpoint-search.png` |
| 4 | 页码与标题说明（001/037） | 通过：001 为 `p.11`，标题说明「原稿无 ### 标题，取自目录。」；037 为 `p.18`，标题说明「原稿仅有章节标题与图注，标题取自图注。」 | `25-detail-001.png`、`08-detail-037.png` |
| 5 | 编号跳转 | 通过：`跳转到知识点` 输入 `095` 后直接打开 095 详情 | `09-subpoint-search.png` |
| 6 | 搜索命中 | 通过：ASCII `1871` 仅命中 `036 · 巴黎公社`，计数 `全部 100 / 未读 97 / 标星 1` 不变 | `26-search-1871.png` |
| 7 | 子知识点定位 | 通过：中文搜索 `高水平科技` 命中 095.1；打开结果后 095.1 整段高亮并滚动到顶部 | `09-subpoint-search.png` |
| 8 | 已读与复习次数 | 通过：首次打开 001 显示 `已读` 与 `复习 1 次` | `25-detail-001.png` |
| 9 | 标星与状态筛选 | 通过：001 标星后图标变为 `取消标星`，列表计数 `全部 100 / 未读 99 / 标星 1` | 语义树输出（`全部 100`、`未读 99`、`标星 1`） |
| 10 | 强制停止与重启持久化 | 通过：`am force-stop` 后冷启动，索引仍为 100，`未读 97 / 标星 1`，001 仍为已读；再次打开显示 `复习 2 次`（原记录 1 次上追加） | `10-after-restart.png` |
| 11 | 重新导入单科（马原.md） | 通过：预览 `新增 0 / 更新 36 / 缺失 0`；导入后 `未读 97 / 标星 1` 与 001 标星均保留 | `12-reimport-done.png` |
| 12 | 导出 | 通过：从知识点页导出，SAF 保存到 `/sdcard/Download/kp/knowledge_points_2026-12-07.md`（86 894 字节）；设备上文件存在 | `13-export-save.png`、`14-export-done.png` |
| 13 | 导出文件重新导入 | 通过：预览 `新增 0 / 更新 100 / 缺失 0`，说明 ID 与内容往返稳定；导入后计数与标星保留 | `15-picker-exported.png` |
| 14 | 一页纸回归 | 通过：`549 / 549 条`；搜索 `共产主义` 命中 3 条；条目卡片展开/遮罩正常。现版本 549 条目没有独立详情页，回归项为列表、搜索与卡片展开 | `16-tab1.png`、`18-tab1-search.png` |
| 15 | 反射场回归 | 通过：四个入口齐全（是非滑卡 55 条、帽子配对 78 条、双胞胎辨析 10 条、政经计算器） | `19-reflex.png` |
| 16 | 工具箱回归 | 通过：选择题兵法、白名单与反例警示区、墓碑词红黑榜等分区正常渲染 | `20-toolbox.png` |
| 17 | 作战室回归 | 通过：两个 30:00 计时器、遍数 `+1`、真题 `记一套卷`、导入/导出/恢复内置/清空数据与 MD 规范入口均在；当前 549 条、模糊 0、标星 0、真题 0 套 | `21-warroom.png` |
| 18 | 应用内更新 | 通过：版本卡 `当前 1.2.4（7）`；手动检查后 SnackBar 显示 `已是最新版本`，未提示远端 v1.2.3 | `22-update-check.png` |
| 19 | TTS | 部分通过：`tts_default_synth` 为 `null`，但已安装 `com.google.android.tts`；磨耳朵面板显示 `引擎 com.google.android.tts · 语言 zh-CN`，点试听后进入 `试听中…`，`logcat` 加载 `cmn-cn` 语音模型。模拟器无音频输出，**听感未验证** | `23-tts.png`、`logcat` |

补充观察：

- 验收前模拟器曾出现一次 `com.android.systemui` 的 ANR 对话框，点「等待」后恢复；应用进程无崩溃或 ANR，`logcat` 无 `AndroidRuntime`/`FATAL` 记录。
- 导入/导出与进度文件均只影响知识点库；验收全程未改动 549 条目、真题记录与计时器数据。
- 构建产物与截图均保存在仓库外的 `~/.cache/one-page-kp-notes/artifacts/`，`.scratch/` 保持未跟踪，未新增课程源文件或生成物。

结论：知识点库迁移在模拟器上按 ticket 05 清单通过；arm64 侧载包通过全量门禁（210 个测试）且仅含 `arm64-v8a`，x86_64 验收包完成设备侧验收。TTS 仅验证到引擎与试听启动，听感待真机；正式发布仍需在真机确认安装器、音频与专用 release 签名覆盖安装。

## 知识点替换验收（2026-12-07，Android 模拟器，v1.2.5）

本次验证 549 条目与反射场移除后的知识点版本。设备是 Android 模拟器，不是真机；音频听感、系统安装器与专用 release 签名覆盖安装仍需真机确认。

### 环境与产物

| 字段 | 值 |
|---|---|
| 设备 | AVD `medium_phone`；`ro.product.model=sdk_gphone64_x86_64` |
| 系统 | Android 16（`ro.build.version.release=16`，SDK `36`） |
| 构建工具 | 本机 Flutter `3.51.0-1.0.pre-608`（main）、Dart `3.15.0`；未使用 `pub get`，命令带 `--no-pub` |
| 安装方式 | 先 `adb uninstall com.qxyhappy.one_page_politics`，再全新安装 x64 验收包；未从 `/sdcard` 导入任何文件 |
| 版本 | `versionName=1.2.5`、`versionCode=8` |
| x86_64 验收包 | `flutter build apk --release --target-platform android-x64 --no-pub`；20,141,596 字节；SHA-256 `7175a57b426d0a050aff369966c6f99eec19dcd9df343a7c4a15ac033f6c493f` |
| 签名 | `key.properties` 不存在，release 回退 debug 签名；证书 `C=US, O=Android, CN=Android Debug`，SHA-256 `9ee59fcf9f36e0699079ae7ce2d7ce1f94215010db5a3b0373d19bbc41e97e50` |
| arm64 门禁包 | `TARGET_PLATFORM=android-arm64 tools/check.sh` 在本机 Flutter 3.51 上成功；18,734,008 字节；SHA-256 `3823891061b2de76fd7fa8fd324796388eab21814bcd012962cba73c28604991`；同样为 debug 签名；未在 x86_64 模拟器安装 |
| 测试 | `SKIP_BUILD=1 tools/check.sh` → `+202: All tests passed!`；arm64 全量门禁同样 `+202: All tests passed!` |
| 截图 | 仓库外 `~/.cache/one-page-kp-notes/artifacts/`；文件名见各检查项 |

### 检查项与结果

| # | 检查项 | 结果 | 证据 |
|---|---|---|---|
| 1 | 主界面恰好三个 Tab，无一页纸/反射场 | 通过：底部只有 `知识点`、`工具箱`、`作战室`；语义树无「一页纸」「反射场」 | 首次启动 UI 树；`32-restart-1.2.5.png` |
| 2 | 首次启动自动导入内置知识点 | 通过：未做任何文件导入，索引显示 `100 / 知识点 / 53 / 子知识点 / 36 / 马原 / 58 / 史纲 / 6 / 其他`；状态 `全部 100 / 未读 100 / 标星 0` | 首次启动 UI 树 |
| 3 | 001 详情：颜色、页码、标题说明 | 通过：`马原`、`p.11`、`已读`、`复习 1 次`、标题说明「原稿无 ### 标题，取自目录。」；正文蓝/琥珀多色，无字面 `<red>` | `28-detail-001-1.2.5.png` |
| 4 | 095 详情：子知识点、页码、颜色 | 通过：`其他`、`p.35`、`子知识点 2`，列出 `095.1`、`095.2`；正文多色 | `29-detail-095-1.2.5.png` |
| 5 | 搜索 `1871` 命中 036 | 通过：唯一结果 `036 · 巴黎公社`，摘要含「1871 年爆发的巴黎公社革命」；计数保持 `全部 100` | `30-search-1871-1.2.5.png` |
| 6 | 编号跳转 095 | 通过：输入 `095` 后直接打开详情，显示 095.1 / 095.2 | `29-detail-095-1.2.5.png` |
| 7 | 已读、标星与复习次数 | 通过：打开 001 后 `已读`、`复习 1 次`；标星后按钮变 `取消标星`，列表计数 `全部 100 / 未读 98 / 标星 1`；再次打开 001 显示 `复习 2 次` | `31-star-001-1.2.5.png`；UI 树 |
| 8 | 强制停止与重启持久化 | 通过：`am force-stop` 后冷启动，仍为 `100 / 53 / 36 / 58 / 6`、`全部 100 / 未读 98 / 标星 1`；001 仍已读，重开显示 `复习 3 次` | `32-restart-1.2.5.png`；UI 树 |
| 9 | TTS 朗读打开并显示知识点标题/正文 | 通过（交互）：详情 → 朗读打开「离线磨耳朵」；引擎 `com.google.android.tts · 语言 zh-CN`；点播放后显示 `1 / 1`、`知识点 001 · 马恩第一个无产阶级政党` 与正文「马克思和恩格斯建立的第一个无产阶级政党：共产主义者同盟」 | `33-tts-1.2.5.png` |
| 10 | 作战室计时器 | 通过：解题方法计时从 `30:00` 跑到 `29:55`，暂停后保持 `29:55` | UI 树 |
| 11 | 作战室学习遍数 | 通过：点 `+1 记一遍` 后为 `1`，显示 `上次：2026-12-07` | UI 树 |
| 12 | 作战室真题新增/编辑/删除 | 通过：新增 `TestPaper`（单选 12、多选 10，总分 32）；编辑为 `TestPaper2`；删除后回到「还没有真题记录」，`真题 0 套` | UI 树 |
| 13 | 作战室知识点统计 | 通过：新增真题后显示 `共 100 个 · 已读 2 · 标星 1 · 真题 1 套`；删真题后 `真题 0 套` | UI 树 |
| 14 | 作战室检查更新 | 通过：版本卡 `当前 1.2.5（8）`；手动检查返回 SnackBar「已是最新版本」 | UI 树 |
| 15 | 清空全部数据保留知识库 | 通过：两次确认后计时器回 `30:00`、遍数 `0`、统计 `共 100 个 · 已读 0 · 标星 0 · 真题 0 套`；知识点 Tab 仍为 `100 / 53`、`全部 100 / 未读 100 / 标星 0` | `35-cleared-1.2.5.png`；UI 树 |
| 16 | 工具箱 | 通过：`选择题兵法` 的白名单与反例警示区、单选 5 条、多选 4 条、墓碑词红黑榜正常；`大题与抄材料` 的十二＋一角度、三位一体句式转换器正常 | `36-toolbox-1.2.5.png` |

### 未验证与观察

- **TTS 音频未验证**：模拟器无音频输出，只确认面板、引擎与朗读条目文本；听感、语速与停顿需真机确认。
- **真机安装器与专用签名未验证**：本次为 debug 签名 x64 验收包；正式 arm64 包由门禁构建，覆盖安装与专用 keystore 仍需真机发布时确认。
- **内容观察**：095.1 的子知识点标题在原稿审阅稿中为「科比公主爱打农药 是歌姬 没有福目」，语义明显异常；本次只验证展示，未擅自改正文，留待内容所有者按原稿确认。
- 构建产物与截图均在仓库外 `~/.cache/one-page-kp-notes/artifacts/`；验收后已卸载/重装，未新增仓库内 APK、截图或课程源文件。

## 题库与三 Tab 验收（2026-12-07，v1.3.0，Android 模拟器）

本节对应题库与作战室移除的 ticket 07，验收在 Android 模拟器执行；截图保存在仓库外 `~/.cache/one-page-kp-notes/artifacts/v1.3.0-*.png`。

### 环境与产物

| 字段 | 值 |
|---|---|
| 设备 | AVD `medium_phone`，Android 16 / SDK 36，x86_64，1080×2400 |
| 应用 | `com.qxyhappy.one_page_politics` 1.3.0（versionCode 9） |
| 验收包 | `cd app && flutter build apk --release --target-platform android-x64`；`app/build/app/outputs/flutter-apk/app-release.apk`，19,976,973 字节，SHA-256 `dd79cee5…3adf` |
| 门禁 | `SKIP_BUILD=1 tools/check.sh`：233 项测试通过；`TARGET_PLATFORM=android-arm64 tools/check.sh`：release 构建与 APK 断言通过，arm64 包 18.6 MB，SHA-256 `1c0ad329…df21` |
| 截图 | `~/.cache/one-page-kp-notes/artifacts/v1.3.0-*.png` |

### 检查项与结果

| # | 检查项 | 操作 | 结果 | 证据 |
|---|---|---|---|---|
| 1 | 三个 Tab | 冷启动，确认底部为 `知识点`、`真题`、`工具箱`，无作战室入口 | 通过：三 Tab 均可见，默认知识点 | `v1.3.0-exam-list.png` |
| 2 | 真题筛选 | 真题 Tab 按年份、科目、题型、状态、标签与映射筛选；列表计数随筛选变化 | 通过：筛选条全部可见；`2026` + `未归类` 组合只剩 2026 年未映射题；计数 208 / 已映射 128 / 未归类 80 | `v1.3.0-year-filter.png`、`v1.3.0-unmapped.png` |
| 3 | 答题与判分 | 打开题目，选择选项提交，确认即时对错、正确答案与解析摘要；展开第三方原文 | 通过：2003-05 答对；2004-01 答错；均显示对错、正确答案、摘要，原文可展开 | `v1.3.0-answer-correct.png`、`v1.3.0-answer-wrong.png`、`v1.3.0-analysis.png` |
| 4 | 重做、错误次数与标星 | 重做更新最近答案；答错时错误次数递增；标星后状态筛选可命中 | 通过：2004-01 先答错（累计答错 1 次），重做改答对；2003-05 标星后列表显示星标 | `v1.3.0-redo.png`、`v1.3.0-exam-list.png` |
| 5 | 进度重启保留 | 作答后 `am force-stop` 并冷启动，状态、错误次数与标星保留 | 通过：重启后真题 Tab 仍为已做 1、做对 1，2003-05 保留绿勾与星标 | `v1.3.0-restart.png` |
| 6 | 知识点反链 | 打开有映射的知识点详情，相关真题可进入；题目知识点 chips 可跳到知识点详情 | 通过：027「货币的本质和职能」显示相关真题 2003-05、2014-19、2022-03；题目详情 chips 可跳转 | `v1.3.0-backlinks.png` |
| 7 | 未归类 | 映射筛选 `未归类` 只显示 `kpIds` 为空的题目，仍可答题 | 通过：未归类 80 道；列表仅显示未映射题，2004-01 可正常作答 | `v1.3.0-unmapped.png` |
| 8 | 设置页与统计 | 知识点页设置入口显示知识点与题库统计（总数、已做、正确率、错题、标星、知识点覆盖） | 通过：题库 208、已做 1、正确率 100%、错题 0、标星 1、覆盖 67/100 | `v1.3.0-settings.png` |
| 9 | 清空数据 | 两次确认后知识点进度与题目进度归零，内置知识库与题库保留 | 通过：两次确认后已做/标星/正确率归零，题库仍为 208、覆盖 67/100 | `v1.3.0-cleared.png` |
| 10 | 更新入口 | 设置页版本卡显示 `1.3.0（9）`；手动检查给出结果；启动检查开关可用 | 通过：版本 `1.3.0（9）`；手动检查提示「已是最新版本」；启动检查开关可切换 | `v1.3.0-update.png` |
| 11 | 作战室移除 | 全应用无计时器、学习遍数、套卷记录或折线图入口 | 通过：仅知识点 / 真题 / 工具箱三 Tab，设置页只有统计、清空与更新 | `v1.3.0-exam-list.png` |

### 结论

- 11 项全部通过；验收包为 debug 签名的 x86_64 release APK，未在真机安装 arm64 包；arm64 包由门禁构建并通过版本、权限、ABI 与签名断言。
- 评审修复后重建 x64 release 包（19,976,973 字节，SHA-256 `dd79cee5…3adf`）复验：三 Tab、2026 筛选、设置页 `1.3.0（9）` 与统计、已做进度保留；SnackBar「查看」跳设置页由 `home_shell_test.dart` 覆盖；其余条目沿用同一功能的修复前验收结果。
- 未验证：TTS 音频听感（模拟器无音频，且本次未改 TTS）；真机系统安装器与专用 release keystore 覆盖安装（本地无 `key.properties`，发布时由 CI 签名）。
- 验收后未保留仓库内 APK、截图或课程源文件；截图在仓库外 `~/.cache/one-page-kp-notes/artifacts/`。

## 选择题技巧与抄材料技巧验收（2026-12-13，v1.4.0，Android 模拟器）

本节对应 `.scratch/exam-techniques/` 的 02–06 号工单；验收在 Android 模拟器执行，截图保存在仓库外 `~/.cache/one-page-kp-notes/artifacts/v1.4.0-*.png`。

### 环境与产物

| 字段 | 值 |
|---|---|
| 设备 | AVD `medium_phone`，Android 16 / SDK 36，x86_64，1080×2400，无窗口模式 |
| 应用 | `com.qxyhappy.one_page_politics` 1.4.0（versionCode 10） |
| 验收包 | `cd app && flutter build apk --release --target-platform android-x64`；20,077,725 字节，SHA-256 `599ac7bb…1e0d` |
| 门禁 | `SKIP_BUILD=1 tools/check.sh` 与完整 `tools/check.sh` 通过；259 项测试、release 构建与 APK 断言通过；通用包 52,879,111 字节，SHA-256 `6c2ec97c…0e5c` |
| 截图 | `~/.cache/one-page-kp-notes/artifacts/v1.4.0-*.png` |

### 检查项与结果

| # | 检查项 | 操作 | 结果 | 证据 |
|---|---|---|---|---|
| 1 | 首页入口卡 | 冷启动，知识点页顶部、索引面板之前显示「抄材料技巧」卡片；点击进入独立页 | 通过：卡片标题、副标题与箭头正确；进入后标题为「抄材料技巧」 | `v1.4.0-entry.png`、`v1.4.0-sample.png` |
| 2 | 真题样例内容 | 确认 2026 考研、第 34 题、马原、材料分析标签；材料 1、两问、来源与「本演示以第（1）问为例」 | 通过：标签、材料、图例、设问与来源均渲染；材料中的数字、出处与「例如」有底色标记 | `v1.4.0-sample.png` |
| 3 | 四不抄、定位、降重 | 滚动到步骤卡，确认四不抄、可抄/需改写目标句与 before/after 降重对照 | 通过：四不抄四条；定位 2 可抄 + 1 需改写；降重两条 before/after | `v1.4.0-sample-steps.png` |
| 4 | 帽子/车轱辘模板 | 预填「资本技术构成 / 资本价值构成」，确认两句生成；点击复制 | 通过：帽子句与关系句正确；复制后出现「已复制」提示 | `v1.4.0-template.png` |
| 5 | 粘贴材料空态 | 切到「粘贴材料」，材料为空时点「分析」 | 通过：按钮为禁用态，不产生结果 | `v1.4.0-paste-empty.png` |
| 6 | 粘贴材料分析 | 输入数字 `50` 后分析 | 通过：摘要「共 1 句 · 可直接抄 0 句 · 需改写 1 句 · 共 2 字」；需改写组显示「具体数字」；可抄句为空时提示先概括再改写 | `v1.4.0-paste-analysis.png` |
| 7 | 工具箱改名与入口 | 工具箱第一个分区文案；「大题与抄材料」顶部按钮进入同一抄材料页 | 通过：分区为「选择题技巧」，无「选择题兵法」；「打开抄材料技巧」进入同一页面 | `v1.4.0-toolbox.png`、`v1.4.0-toolbox-big.png` |
| 8 | 选择题技巧面板 | 真题答题页点 AppBar 灯泡，确认最后一句设问、单选四步、本题墓碑词、阿榜补充 | 通过：2003-05 显示最后一句设问；单选四步；墓碑词「过度具体 · 具体 ×1」；阿榜默认折叠，展开后四块齐全 | `v1.4.0-technique-panel.png`、`v1.4.0-abang.png` |
| 9 | 墓碑词高亮 | 打开「在题目中标出墓碑词」，关闭面板观察题干与选项 | 通过：选项 B 的「具体」出现底色与下划线；题干与选项其余文本与选中底色不变 | `v1.4.0-highlight.png` |
| 10 | 点词详情 | 点击高亮的「具体」 | 通过：打开「墓碑词：具体」，显示类别「过度具体」、处理与边界；同词多类别时全部列出由 Widget 测试覆盖 | `v1.4.0-word-detail.png` |
| 11 | 空状态入口与多选文案 | 知识点为空时入口卡仍显示；多选面板显示「疑罪从无」 | 由 Widget 测试覆盖（模拟器已内置 100 个知识点，未清空数据） | `copy_material_page_test.dart`、`exam_technique_sheet_test.dart` |
| 12 | 原有答题、判分与进度 | 打开题目、选项、提交、解析与进度 | 由 259 项测试与上一轮 v1.3.0 验收覆盖；本轮未改判分逻辑 | `exam_bank_pages_test.dart` 等 |

### 结论

- 模拟器 10 项交互全部通过；空状态入口、多选文案与同词多类别由 Widget 测试覆盖。
- 验收包为 debug 签名的 x86_64 release APK；正式 arm64 包由 Release 工作流用专用 keystore 构建并断言签名。
- 未验证：真机 TTS 音频听感、系统安装器与签名覆盖安装（本轮未改 TTS 与更新逻辑）。

## 折叠头部与入口精简验收（2026-12-14，UI 提交 48ee38da，Android 模拟器）

本节验收知识点页与真题页的折叠头部及抄材料入口调整；验收包为 UI 提交 `48ee38da` 的 debug 构建（`1.4.0+10`），正式发版仅将版本号升至 `1.4.1+11`。截图保存在仓库外 `~/.cache/one-page-kp-notes/artifacts/v1.4.1-*.png`。

### 环境与产物

| 字段 | 值 |
|---|---|
| 设备 | AVD `medium_phone`，Android 16 / SDK 36，x86_64，1080×2400，无窗口模式 |
| 应用 | `com.qxyhappy.one_page_politics` 1.4.0（versionCode 10），debug APK |
| 截图 | `~/.cache/one-page-kp-notes/artifacts/v1.4.1-*.png` |

### 检查项与结果

| # | 检查项 | 操作 | 结果 | 证据 |
|---|---|---|---|---|
| 1 | 知识点页顶部 | 冷启动查看知识点页顶部 | 通过：无「抄材料技巧」入口卡；显示 `100 知识点 · 53 子知识点`；搜索单行；状态/科目两行筛选；首屏可见 7 条知识点 | `v1.4.1-knowledge-top.png` |
| 2 | 知识点页折叠 | 上滑知识点列表 | 通过：统计、搜索、筛选全部移出；AppBar「知识点」常驻；列表铺满屏幕 | `v1.4.1-knowledge-scrolled.png` |
| 3 | 真题页折叠 | 切到真题 Tab 并上滑 | 通过：摘要与六行筛选全部移出；AppBar「真题」常驻 | `v1.4.1-exam-top.png`、`v1.4.1-exam-scrolled.png` |
| 4 | 工具箱入口 | 工具箱 → 大题与抄材料 → 打开抄材料技巧 | 通过：样例页正常打开，返回正常 | `v1.4.1-toolbox-big.png`、`v1.4.1-copy-material.png` |
| 5 | 滚回顶部 | 在知识点页下滑回顶 | 通过：统计、搜索、筛选重新显示 | `v1.4.1-knowledge-top-return.png` |

### 结论

- 5 项全部通过；知识点页与真题页头部随滚动折叠，AppBar 常驻，入口精简符合预期。
- 验收包为 debug 签名的 x86_64 包；正式 arm64 包由 Release 工作流用专用 keystore 构建并断言签名。
- 未验证：真机 TTS 音频听感、系统安装器与签名覆盖安装（本轮未改 TTS 与更新逻辑）。
