# MuseCue 桌面端（macOS / Windows）、全端导演模式与 MCP 接入开发计划

> **文档状态**：待评审（Approved 后按 Phase 1 → Phase 4 推进）  
> **适用范围**：`MuseCuePrompt` 仓库（Android / iOS / macOS / Windows / 局域网导演遥控 / 本地 MCP Server）  
> **面向读者**：项目作者与后续接手的任何开发者 / AI Agent  
> **最后更新**：2026-12-29

---

## 1. 文档定位与总体目标

MuseCue（妙思提词）当前已在 Android 端跑通核心能力（纯离线语音跟随、声音分贝触发、自动匀速滚动、语音口令、局域网网页遥控/传稿、自定义快捷键、精简 Markdown 与配置预设）。本计划的目标是在**不推倒重写、不破坏移动端体验**的前提下，将 MuseCue 演进为一个由**同一套纯 Dart 无头核心**驱动的多端提词系统：

1. **移动端（Android / iOS）**：保持现有功能与交互体验为**一等公民**，同步受益于核心解耦、多镜像下载与统一 Facade。
2. **桌面端（macOS / Windows）**：新增独立半透明背景、三种窗口模式（标准 / 自由悬浮 / 顶部吸附，每模式独立记忆位置与参数）、macOS 刘海屏自适应、录屏/共享屏幕隐身、鼠标点击穿透、全局快捷键、悬停显控、高精度桌面语音模型与麦克风设备切换。
3. **导演模式（局域网网页遥控 Web Remote）**：**全端通用**（移动端与 PC 端均完整支持），他人可用任意手机/平板/电脑浏览器连接提词机进行遥控和传稿。
4. **本地 MCP Server（首期直接接入）**：让 AI 客户端（Claude Desktop / Cursor / Antigravity 等）可直接读取稿件库、创建/更新/加载稿件、控制播放与滚动速度，以及切换桌面窗口模式与透明度。

### 改造工作量与复用评估

基于现有代码审计，**约 80%–85% 的核心业务逻辑可直接跨平台复用**：

- **工程骨架就绪**：仓库已包含 `macos/`、`windows/` 原生工程与 `msix_config`。
- **核心依赖全平台兼容**：`drift` / `drift_flutter`、`flutter_riverpod`、`go_router`、`sherpa_onnx`、`record`、`wakelock_plus`、`file_picker`、`shared_preferences`、`archive`、`lpinyin` 均原生支持 macOS / Windows。
- **现有核心几乎零 UI 耦合**：`sherpa_onnx_engine.dart`、`matching/`（对齐/切句/口令检测）、`web_remote_server.dart`、`script_service.dart` 均未引入 Flutter Widget 依赖（仅 `model_manager_service.dart` 使用了 `flutter/foundation.dart` 的 `compute`，替换为 `Isolate.run` 即可 100% 纯 Dart）。

---

## 2. 工程红线与防踩坑规范（Red Lines）

> **⚠️ 强制约束**：以下 10 条红线对所有开发者与后续接手的 AI Agent 具有最高优先级。任何 PR / 提交若违反以下任意一条，必须立即修正，不得合入。

| 编号 | 红线规则 | 禁止做法（Anti-Pattern） | 正确做法（Required Practice） |
| :--- | :--- | :--- | :--- |
| **RL-01** | **双端一等公民，严禁顾 PC 丢移动端** | 为了适配桌面端直接删除/破坏 Android/iOS 的方向锁定、全屏浸入、触控交互或打包流程；在通用组件中硬编码悬停、拖拽窗口或 `Platform.isMacOS` 假设。 | 任何改动必须同时评估对 Android / iOS 的影响；桌面专属交互仅放在 `lib/ui/desktop/` 与 `lib/platform/`；每个 Phase 完成必须执行移动端静态分析与构建回归。 |
| **RL-02** | **核心层绝对无头化（零 Flutter / UI 依赖）** | 在 `packages/musecue_core/` 或核心业务服务中 `import 'package:flutter/...'`、`package:material_ui/...`、`dart:ui`、`window_manager` 或 `BuildContext`。 | 核心层只允许纯 Dart 依赖（`dart:io`、`dart:isolate`、`dart:async`、`drift`、`sherpa_onnx`、`archive` 等）；颜色以 `int argb` 存储；后台解压/计算使用 `Isolate.run` 而非 `compute`。 |
| **RL-03** | **MCP 一等公民，严禁业务绕过 Facade** | 把稿件保存、切换稿件、播放/暂停、调速、跳段、切换窗口模式等核心业务逻辑直接写死在 UI Widget 的 `onPressed` 或局部 `State` 里。 | 所有业务动作必须收敛至 `MuseCueCoreFacade` 统一门面（含事件流广播）。UI、局域网导演模式（Web Remote）与 MCP Server 只是 Facade 的不同调用入口，共享**唯一状态源**。 |
| **RL-04** | **通用代码严禁复制分叉** | 复制一份 `DesktopPrompterScreen.dart` 与移动端 `PrompterScreen.dart` 并行维护两套滚动、语音跟随、口令检测和章节渲染逻辑。 | 提词画布（`ScrollableText`、`VoiceFollowHud`、阅读指示框、倒计时、章节横幅、核心控制流）全部放在 `lib/ui/shared/` 共用；仅最外层窗口外壳（Chrome / 拖拽条 / 悬停栏）按端区分。 |
| **RL-05** | **桌面窗口状态按模式独立持久化 + 越界防丢** | 所有模式共用一份窗口宽高/坐标导致切换模式互相覆盖；或在启动恢复时盲目使用上次保存的坐标，导致拔掉外接显示器后窗口飞出屏幕找不回来。 | `normal`、`floating`、`topDocked` 三种模式必须拥有**完全独立的 Profile**（坐标、宽高、显示器 ID、透明度、点击穿透、录屏隐身、刘海策略）。恢复前必须校验目标矩形与当前活跃显示器集合相交，否则安全回退到主屏居中/顶部。 |
| **RL-06** | **导演模式（局域网网页遥控）全端通用** | 误以为“网页遥控只有手机才需要”而在桌面端隐藏/裁剪该功能；或在文案中写死“同步到手机 / 电脑浏览器连接手机”。 | Android / iOS / macOS / Windows 全部保留并打通局域网导演遥控；将硬编码文案改为平台自适应表述（如“提词机 / 当前设备 / 遥控端”）；同时确保 macOS `Release.entitlements` 包含 `com.apple.security.network.server`。 |
| **RL-07** | **平台权限与系统调用必须守卫且双份同步** | 只改 `DebugProfile.entitlements` 不改 `Release.entitlements` 导致打包后无法联网或麦克风无权限；漏加 `NSMicrophoneUsageDescription` 导致 macOS 闪退；在桌面端直接调用移动端 `SystemChrome.setPreferredOrientations` 或 `in_app_purchase`。 | 同步维护 macOS 的 `DebugProfile.entitlements` 与 `Release.entitlements`（`network.client`、`network.server`、`device.audio-input`）；补齐 `Info.plist` 麦克风说明；`SystemChrome` 方向/系统栏与 `in_app_purchase` 必须用平台能力抽象层（`PlatformCapabilities`）守卫。 |
| **RL-08** | **真透明渲染必须原生 + Flutter 双端打通** | 仅把 Flutter `Container` 设为半透明颜色，却未关闭原生窗口与 `Scaffold` 的不透明底色（结果黑底/白底）；或直接用 `Opacity` 包裹整个提词页（导致文字也跟着透明看不清）。 | 原生窗口设置透明（macOS `isOpaque = false` + `.clear`；Windows 透明窗体），桌面提词页 `Scaffold.backgroundColor = Colors.transparent`，**仅对背景层应用 `alpha`**，文字、阅读框与控制元素始终保持清晰对比度。 |
| **RL-09** | **隐私安全与本地离线底线** | 把离线 ASR 模型替换为必须联网的云端识别；或让 MCP Server 默认绑定 `0.0.0.0` 无鉴权暴露在局域网/公网。 | 语音识别坚持 100% 本机离线零上传；MCP Server **默认仅监听 `127.0.0.1`（本机回环）或使用 `stdio` 传输**，默认关闭局域网访问；并可配置可选本地访问开关与 Token 校验。 |
| **RL-10** | **资源释放与下载原子性** | 退出提词页忘记释放麦克风与 `SherpaOnnxEngine` Isolate；模型下载直接覆盖目标目录，遇到断流/镜像返回 HTML 错误页导致模型损坏不可用。 | 退出提词页统一走会话销毁钩子释放麦克风与 Isolate；下载先写入 `.download.tmp`，校验 HTTP 状态码、`Content-Type` 与归档完整性（及解压后的 `encoder/decoder/joiner/tokens`）后再原子切换并清理临时文件。 |

---

## 3. 全端通用 vs 平台差异功能矩阵

明确区分**全端通用能力**与**端侧差异适配**，避免实现时边界模糊：

| 功能模块 | 层级归属 | Android / iOS | macOS | Windows |
| :--- | :--- | :---: | :---: | :---: |
| 稿件库 CRUD / 搜索 / 自动保存 / `.txt` `.md` 导入 | `Core` | ✅ 通用 | ✅ 通用 | ✅ 通用 |
| 精简 Markdown 与章节悬浮提示 | `Core` + `Shared UI` | ✅ 通用 | ✅ 通用 | ✅ 通用 |
| 三种滚动模式（纯离线语音跟随 / 分贝触发 / 自动匀速） | `Core` + `Shared UI` | ✅ 通用 | ✅ 通用 | ✅ 通用 |
| 语音口令免手控上/下滚（同音容错 + 自定义口令） | `Core` + `Shared UI` | ✅ 通用 | ✅ 通用 | ✅ 通用 |
| **导演模式（局域网网页遥控 & 远程传稿）** | `Core` + `WebRemote` | ✅ 通用 | ✅ 通用 | ✅ 通用 |
| 离线模型管理、多镜像自动回退下载、本地包导入 | `Core` + `Shared UI` | ✅ 通用（默认推荐轻量档） | ✅ 通用（推荐高精度档） | ✅ 通用（推荐高精度档） |
| 外设快捷键绑定（键盘 / 蓝牙翻页器 / 手柄） | `Core` + `Shared UI` | ✅ 通用 | ✅ 通用 | ✅ 通用 |
| 配置预设与跨设备导入导出 | `Core` + `Shared UI` | ✅ 通用 | ✅ 通用 | ✅ 通用 |
| 麦克风输入源选择（打通 `voiceActivationDevice`） | `Platform` + `Shared UI` | ✅ 支持 | ✅ 支持（USB/声卡/耳机） | ✅ 支持（USB/声卡/耳机） |
| 屏幕方向锁定 / `leanBack` 浸入模式 | `Mobile Only` | ✅ 启用 | ➖ 跳过 | ➖ 跳过 |
| 内购 / Freemium 商店通道 | `Mobile Only` | ✅ 启用 | ➖ 隔离 | ➖ 隔离 |
| **三种窗口模式（标准 / 自由悬浮 / 顶部吸附）** | `Desktop Shell` | ➖ 不适用 | ✅ 每模式独立记忆 | ✅ 每模式独立记忆 |
| **macOS 刘海屏自适应（Notch-Aware 顶部吸附）** | `macOS Only` | ➖ 不适用 | ✅ 检测并贴合/环绕刘海 | ➖ 隐藏该选项 |
| **背景独立半透明（文字保持高清晰度）** | `Desktop Shell` | ➖ 不适用 | ✅ 支持 | ✅ 支持 |
| **录屏 / 共享屏幕隐身（Capture Exclusion）** | `Desktop Native` | ➖ 不适用 | ✅ `sharingType = .none` | ✅ `WDA_EXCLUDEFROMCAPTURE` |
| **鼠标点击穿透（Click-Through）** | `Desktop Native` | ➖ 不适用 | ✅ `ignoresMouseEvents` | ✅ `WS_EX_TRANSPARENT` |
| **全局快捷键（无焦点播放/穿透/显隐）** | `Desktop Platform` | ➖ 不适用 | ✅ 支持（提示辅助功能权限） | ✅ 支持 |
| **悬停显控（Hover-to-Reveal Chrome）** | `Desktop Shell` | ➖ 不适用 | ✅ 支持 | ✅ 支持 |
| **多显示器识别与越界安全回退** | `Desktop Platform` | ➖ 不适用 | ✅ 支持 | ✅ 支持 |
| **本地 MCP Server（`127.0.0.1` HTTP + `stdio` 桥接）** | `Core` + `MCP Adapter` | ➖ 可选/默认关闭 | ✅ 首期接入 | ✅ 首期接入 |
| 系统托盘快捷菜单（Tray Icon） | `Desktop Platform`（后续增强） | ➖ 不适用 | ⏳ 可选增强 | ⏳ 可选增强 |

---

## 4. 整体分层架构与目录结构

### 4.1 四层单向依赖架构图

依赖方向严格**自外向内**，内层严禁反向依赖外层：

```mermaid
flowchart TB
    subgraph Adapters["入口与呈现层（多端并行，共享同一核心）"]
        MobileUI["移动端 UI Shell\n(Android / iOS)"]
        DesktopUI["桌面端 UI Shell\n(macOS / Windows)"]
        WebRemote["局域网导演遥控\n(Web Remote · 全端通用)"]
        MCP["本地 MCP Server\n(127.0.0.1 HTTP + stdio 桥接)"]
    end

    subgraph Platform["平台能力适配层 (Platform Adapters)"]
        Caps["PlatformCapabilities\n(平台特性开关)"]
        WinCtrl["DesktopWindowService\n(透明/置顶/吸附/刘海/防录屏/穿透)"]
        Hotkeys["GlobalHotkeyService"]
        AudioIn["AudioInputAdapter (record)"]
    end

    subgraph Core["无头核心业务层 (packages/musecue_core · 100% 纯 Dart)"]
        Facade["MuseCueCoreFacade\n(唯一统一业务门面 & 状态事件流)"]
        Scripts["ScriptRepository & UseCases\n(稿件 CRUD / 章节解析 / 导入导出)"]
        Prompter["PrompterSessionEngine\n(播放状态 / 进度 / 速度 / CommandBus)"]
        Voice["VoiceFollowCore\n(SherpaOnnxEngine / Matcher / 口令)"]
        Models["ModelManagerService\n(多镜像容灾下载 / 校验 / DeviceProfiler)"]
        Settings["CoreSettingsStore\n(纯 Dart 配置与预设模型)"]
    end

    MobileUI --> Facade
    MobileUI --> Caps
    DesktopUI --> Facade
    DesktopUI --> Platform
    WebRemote --> Facade
    MCP --> Facade
    MCP -. "可选窗口控制" .-> WinCtrl

    Facade --> Scripts
    Facade --> Prompter
    Facade --> Voice
    Facade --> Models
    Facade --> Settings
    Voice --> AudioIn
```

### 4.2 目标目录结构（推荐方案：本地纯 Dart 包编译期硬隔离）

> 推荐拆出 `packages/musecue_core/` 作为本地纯 Dart 包（其 `pubspec.yaml` **不包含 `flutter` 依赖**），从编译期彻底杜绝核心层误引入 UI 代码。未来独立 CLI 或 MCP 进程也可直接 `path: ./packages/musecue_core` 复用。

```text
MuseCuePrompt/
├── packages/
│   └── musecue_core/                 # [NEW] 纯 Dart 无头核心包（零 Flutter 依赖）
│       ├── pubspec.yaml
│       ├── lib/
│       │   ├── musecue_core.dart     # 对外统一导出
│       │   ├── facade/
│       │   │   └── musecue_core_facade.dart
│       │   ├── scripts/              # 稿件 CRUD、Markdown 章节解析、导入导出
│       │   ├── prompter/             # PrompterSessionEngine、CommandAction、滚动模式
│       │   ├── voice_follow/         # SherpaOnnxEngine、ScriptMatcher、VoiceCommandDetector
│       │   ├── models_hub/           # AsrModelInfo、ModelMirrorSource、ModelManagerService、DeviceProfiler
│       │   └── settings/             # 纯 Dart 配置结构（颜色用 int ARGB）与预设模型
│       └── test/                     # 核心层纯 Dart 单元测试
├── lib/
│   ├── core_bridge/                  # [NEW] 将 musecue_core 桥接到 Riverpod Providers
│   ├── platform/                     # [NEW] 平台能力抽象与原生通道封装
│   │   ├── platform_capabilities.dart
│   │   ├── desktop_window_service.dart
│   │   ├── desktop_window_preferences.dart
│   │   └── global_hotkey_service.dart
│   ├── features/
│   │   ├── web_remote/               # 现有局域网导演遥控（改为调用 Facade，文案全端化）
│   │   └── mcp/                      # [NEW] 内置本地 MCP Server（127.0.0.1 Streamable HTTP）
│   └── ui/
│       ├── shared/                   # 跨端共享组件（ScrollableText、VoiceFollowHud、章节栏等）
│       ├── mobile/                   # 移动端专属外壳与交互
│       └── desktop/                  # 桌面端外壳（悬浮框、顶部吸附条、悬停显控、桌面设置项）
├── bin/
│   └── musecue_mcp_bridge.dart       # [NEW] 轻量 stdio MCP 桥接入口（供 AI 客户端配置）
├── macos/Runner/                     # 补齐 Entitlements、Info.plist 与原生透明/刘海/防录屏通道
├── windows/runner/                   # 同步补齐 Win32 透明/置顶/吸附/防录屏/穿透通道
└── docs/
    └── DESKTOP_AND_MCP_PLAN.md       # 本文档
```

### 4.3 `MuseCueCoreFacade` 核心接口分组

所有 UI 按钮、Web Remote 指令、MCP Tool 最终都只调用 `MuseCueCoreFacade`：

- **稿件管理**：`listScripts()`、`getScript(id)`、`createScript(title, text)`、`updateScript(id, title, text)`、`deleteScript(id)`、`importScriptFile(path)`
- **提词会话**：`loadScript(id)`、`play()`、`pause()`、`togglePlayPause()`、`jumpRelative(delta)`、`jumpTo(offset)`、`jumpToStart()`、`jumpToEnd()`、`setScrollSpeed(speed)`、`setFontSize(size)`、`setScrollMode(mode)`
- **状态订阅**：`Stream<PrompterSnapshot> get prompterSnapshots`、`Stream<ScriptSummary> get scriptChanges`、`Stream<CoreCommandEvent> get commands`
- **模型管理**：`getModelCatalog()`、`detectDeviceProfile()`、`downloadModel(id, onProgress)`、`importModelArchive(path)`、`deleteModel(id)`、`selectModel(id)`
- **配置与预设**：`getSettings()`、`updateSettings(patch)`、`listPresets()`、`applyPreset(id)`

---

## 5. 桌面窗口状态机、独立持久化与原生通道设计

### 5.1 三种窗口模式与独立持久化 Schema

每种模式必须保存**完全独立**的窗口与视觉配置，切换模式时互不覆盖，重启应用自动还原上次模式及其完整配置。

```json
{
  "schemaVersion": 1,
  "lastMode": "topDocked",
  "globalHotkeyEnabled": true,
  "hotkeys": {
    "togglePlayPause": "CommandOrControl+Shift+Space",
    "toggleClickThrough": "CommandOrControl+Shift+P",
    "toggleVisibility": "CommandOrControl+Shift+H",
    "cycleWindowMode": "CommandOrControl+Shift+M"
  },
  "profiles": {
    "normal": {
      "x": 120,
      "y": 80,
      "width": 1180,
      "height": 780,
      "displayId": "primary",
      "isMaximized": false,
      "backgroundOpacity": 1.0,
      "alwaysOnTop": false,
      "excludeFromCapture": false,
      "clickThrough": false
    },
    "floating": {
      "x": 420,
      "y": 140,
      "width": 640,
      "height": 280,
      "displayId": "primary",
      "backgroundOpacity": 0.72,
      "alwaysOnTop": true,
      "excludeFromCapture": true,
      "clickThrough": false,
      "autoHideChrome": true
    },
    "topDocked": {
      "width": 680,
      "height": 210,
      "displayId": "primary",
      "horizontalOffset": 0,
      "notchAlignment": "belowNotch",
      "backgroundOpacity": 0.78,
      "alwaysOnTop": true,
      "excludeFromCapture": true,
      "clickThrough": false,
      "autoHideChrome": true
    }
  }
}
```

**窗口持久化与恢复防丢规则（Mandatory）**：
1. 拖拽或缩放结束后使用 `400ms` 防抖写入本地 JSON 配置，避免高频磁盘 IO。
2. 仅在对应模式下更新 `profiles[currentMode]`，严禁将 `topDocked` 的尺寸写入 `floating` 或 `normal`。
3. `displayId` 与目标矩形恢复前执行 **可见区域相交校验（Intersection Check）**：
   - 若目标显示器已断开或有效可见交集小于窗口面积的 `30%`，自动回退到当前主屏的安全区域（`normal`/`floating` 居中，`topDocked` 顶部居中）。
4. `topDocked` 模式下：Y 坐标由原生层按显示器顶边与刘海策略自动锁定；用户横向调整宽度时保持相对中心锚点（支持微调 `horizontalOffset`）；允许调节高度以控制显示行数。

### 5.2 原生 MethodChannel 契约（`com.turnmuse.musecue/desktop_window`）

常规尺寸/位置/置顶可由 `window_manager` 辅助处理，涉及平台深水区的能力通过统一 MethodChannel 实现：

| Method | 参数 | 返回值 | 说明 |
| :--- | :--- | :--- | :--- |
| `setTransparentBackground` | `{ enabled: bool }` | `bool` | 启用/关闭原生窗口透明表面 |
| `setExcludeFromCapture` | `{ enabled: bool }` | `bool` | 开启/关闭录屏与共享屏幕隐身 |
| `setClickThrough` | `{ enabled: bool }` | `bool` | 开启/关闭鼠标点击穿透 |
| `getDisplaysInfo` | 无 | `List<DisplayInfo>` | 返回所有显示器 ID、物理/逻辑矩形、`hasNotch`、`safeTopInset` |
| `dockToTop` | `{ displayId, width, height, notchAlignment, horizontalOffset }` | `Rect` | 原生精确吸附到目标显示器顶部（含 macOS 刘海处理） |
| `checkAccessibilityPermission` | 无 | `bool` | macOS 检查辅助功能权限状态（全局热键用） |

### 5.3 macOS Swift 原生实现要点

- **透明窗口**（`MainFlutterWindow.swift`）：
  ```swift
  window.isOpaque = false
  window.backgroundColor = .clear
  window.hasShadow = false
  flutterViewController.view.wantsLayer = true
  flutterViewController.view.layer?.backgroundColor = NSColor.clear.cgColor
  ```
- **录屏/共享屏幕隐身**：`window.sharingType = enabled ? .none : .readOnly`
- **鼠标点击穿透**：`window.ignoresMouseEvents = enabled`（结合全局热键一键解除穿透，防止用户“点不到窗口关不掉穿透”）
- **刘海屏检测（macOS 12+）**：
  - 使用 `screen.safeAreaInsets.top`、`screen.auxiliaryTopLeftArea`、`screen.auxiliaryTopRightArea` 判定当前显示器是否带刘海及刘海矩形宽度/高度。
  - 支持两种 `notchAlignment`：
    - `belowNotch`：紧贴刘海下沿居中（最通用、不遮挡系统状态栏）。
    - `aroundNotch`：窗口顶边贴合屏幕物理最顶边，中间避让刘海高度并紧贴摄像头下沿。
- **权限清单（必须同时改 `DebugProfile.entitlements` 和 `Release.entitlements`）**：
  - `com.apple.security.network.client` = `true`（下载模型 / 远程镜像表）
  - `com.apple.security.network.server` = `true`（局域网导演遥控 / 本地 `127.0.0.1` MCP 服务）
  - `com.apple.security.device.audio-input` = `true`（麦克风采集）
- **`Info.plist` 必补**：`NSMicrophoneUsageDescription`（中文/英文权限说明，缺失会在请求麦克风时直接闪退）。

### 5.4 Windows C++ 原生实现要点

- **透明窗口**：`flutter_window.cpp` 中配置透明/无边框窗口样式（`WS_POPUP` / DWM 透明扩展）。
- **录屏/共享屏幕隐身**：`SetWindowDisplayAffinity(hwnd, enabled ? WDA_EXCLUDEFROMCAPTURE : WDA_NONE)`（Windows 10 2004+ 支持）。
- **鼠标点击穿透**：动态切换扩展窗口样式 `WS_EX_LAYERED | WS_EX_TRANSPARENT`。
- **顶部吸附**：通过 `MonitorFromWindow` / `GetMonitorInfo` 获取工作区与显示器顶边矩形，将窗口水平居中并锁定在顶边 `top`（不显示任何 macOS 刘海专属选项）。

---

## 6. PC 端高精度模型与国内多镜像容灾下载设计

### 6.1 `ModelMirrorSource` 与多镜像自动回退链

将现有 `AsrModelInfo.downloadUrl` 升级为有序多源列表 `List<ModelMirrorSource> downloadSources`（保留 `downloadUrl` 兼容字段或提供 getter 读取首源）：

```dart
class ModelMirrorSource {
  final String name;       // e.g. '国内镜像 1 (HF Mirror)'
  final String url;
  final bool isOfficial;
  const ModelMirrorSource({
    required this.name,
    required this.url,
    this.isOfficial = false,
  });
}
```

**默认回退顺序**：
1. **国内镜像 1**：`hf-mirror.com` 对应 `sherpa-onnx` 模型仓库直链
2. **国内镜像 2**：公益 GitHub Release 加速代理镜像 A
3. **国内镜像 3**：公益 GitHub Release 加速代理镜像 B（可配置自建 OSS / CDN）
4. **官方兜底**：GitHub Releases 官方直连（依赖用户网络/VPN）

**容灾下载状态机要求**：
- 单源连接超时 `10s`、首字节超时 `15s`；失败自动关闭连接、删除 `.download.tmp`、无缝切换下一源。
- **防误页校验**：校验 HTTP 状态码为 `200`，拦截 `Content-Type` 为 `text/html` 的代理拦截页或错误页；下载完成后校验归档可正常解包且包含 `encoder*.onnx`、`decoder*.onnx`、`joiner*.onnx`、`tokens.txt`。
- **远程镜像热更新（可选无感增强）**：打开模型管理页时静默尝试拉取轻量 `mirrors.json`（超时 `4s`），失败直接回退内置源列表，无需发版即可替换失效镜像。
- **UI 透明提示**：进度条实时显示当前源名称（例如：`正在通过「国内镜像 1」下载 42.3 / 115.0 MB`），切换时提示原因（如超时已自动切换备用镜像）；全部在线源失败时列出各源失败摘要，并突出**「本地导入模型包」**按钮作为离线兜底。

### 6.2 桌面高精度模型与硬件探测补全

1. **新增桌面高精度档位 `AsrModelTier.desktopPro`**：
   - 推荐接入更大参数的流式双语模型（如 `sherpa-onnx-streaming-paraformer-bilingual-zh-en` 或新版高精度 Zipformer 中文/双语模型）。
   - `desktopRecommended: true`：桌面端默认推荐高精度/均衡双语档，移动端仍默认推荐轻量档并折叠超大模型（提示“建议电脑端使用”）。
2. **`SherpaOnnxEngine` 多架构支持**：
   - 当前仅支持 `OnlineTransducerModelConfig`；扩展支持 `OnlineParaformerModelConfig`（根据目录自动探测包含 `encoder/decoder/joiner` 还是 Paraformer 的 `encoder/decoder`）。
   - `numThreads` 默认策略：移动端 `2`，桌面端 `4`（允许高级设置中手动调整）。
3. **补全 `DeviceProfiler` 真实内存读取**：
   - 当前仅解析 `/proc/meminfo`（Android/Linux），macOS 和 Windows 会错误回退到 `6.0 GB`。
   - 补齐：
     - **macOS**：`Process.run('sysctl', ['-n', 'hw.memsize'])` 字节转 GB。
     - **Windows**：通过 PowerShell / `wmic` 或 Win32 `GlobalMemoryStatusEx` 读取真实物理内存。

---

## 7. 本地 MCP Server 架构与规范（首期直接接入）

### 7.1 双传输形态（兼顾实时窗口控制与 AI 客户端通用性）

为了让 AI 工具（Claude Desktop / Cursor / Antigravity 等）**零门槛连上正在运行的 MuseCue**：

1. **App 内置本地 MCP 服务（Streamable HTTP）**
   - 默认监听 `http://127.0.0.1:8766/mcp`（**严禁默认监听 `0.0.0.0`**）。
   - 设置页提供开关、端口号配置、一键复制 MCP 配置 JSON 片段，以及最近调用日志（便于测试排查）。
   - 直接持有运行中的 `MuseCueCoreFacade` 与 `DesktopWindowService` 引用，AI 的每次操作都会**实时反映到当前打开的提词器窗口和数据库中**。
2. **轻量 `stdio` 桥接入口（`bin/musecue_mcp_bridge.dart`）**
   - 供仅支持 `stdio` 协议的 AI 客户端配置。
   - 优先转发请求至本机运行中的 `http://127.0.0.1:8766/mcp`；若 App 未运行，返回清晰提示（或后续扩展直连核心数据库读写稿件）。

### 7.2 MCP Resources 清单

| URI | 描述 | 返回格式 |
| :--- | :--- | :--- |
| `musecue://scripts` | 稿件库列表（id、标题、摘要、更新时间） | JSON Array |
| `musecue://scripts/{id}` | 指定稿件完整正文与元数据 | JSON Object |
| `musecue://prompter/state` | 当前提词器状态（稿件、播放状态、速度、字号、进度、滚动模式、当前章节） | JSON Object |
| `musecue://window/state` | 当前桌面窗口模式、透明度、穿透状态、防录屏状态（非桌面端返回 `{ supported: false }`） | JSON Object |

### 7.3 MCP Tools 清单

| Tool 名称 | 参数 | 作用 |
| :--- | :--- | :--- |
| `list_scripts` | `{ query?: string }` | 按关键词检索或列出全部稿件 |
| `get_script` | `{ scriptId: number }` | 读取稿件正文与详情 |
| `create_script` | `{ title: string, text: string, loadImmediately?: boolean }` | 新建稿件，可选立即加载到提词器 |
| `update_script` | `{ scriptId: number, title?: string, text?: string }` | 更新稿件标题/正文 |
| `delete_script` | `{ scriptId: number }` | 删除指定稿件 |
| `load_script` | `{ scriptId: number }` | 切换到指定稿件准备提词 |
| `prompter_control` | `{ action: "play" \| "pause" \| "toggle" \| "jumpStart" \| "jumpEnd" \| "scrollUp" \| "scrollDown" \| "pageUp" \| "pageDown" }` | 实时控制提词器播放与滚动 |
| `scroll_prompter` | `{ progress?: number (0~1), offset?: number (px), delta?: number (px) }` | 精确控制滚动程度（百分比进度、绝对像素或相对偏移） |
| `set_prompter_settings` | `{ scrollSpeed?: number, fontSize?: number, sideMargin?: number, scrollMode?: string }` | 调整提词参数 |
| `set_window_mode` | `{ mode: "normal" \| "floating" \| "topDocked" }` | 切换桌面窗口模式（移动端返回不支持） |
| `set_window_options` | `{ backgroundOpacity?: number, excludeFromCapture?: bool, clickThrough?: bool, notchAlignment?: "belowNotch" \| "aroundNotch" }` | 调整桌面窗口透明/防录屏/穿透/刘海策略 |

---

## 8. 分阶段实施计划与验收清单

### Phase 1：无头核心剥离 + 平台红线修复 + 导演模式全端化
**目标**：建立编译期硬隔离的 `packages/musecue_core`，修掉现有 macOS 阻塞坑点，确保移动端与 macOS 双端基线同时跑通。

- [ ] 创建 `packages/musecue_core` 纯 Dart 包，迁入稿件、提词会话、语音跟随（将 `compute` 替换为 `Isolate.run`）、模型管理、配置模型与 `MuseCueCoreFacade`。
- [ ] 建立 `lib/core_bridge/` 将 Facade 桥接到现有 Riverpod Providers；确保 UI 与 `WebRemoteNotifier` 全部改为经由 Facade 调用。
- [ ] **导演模式全端化**：检查并优化 `web_remote_screen.dart` 与 HTML 中的“手机/电脑”硬编码文案，确保 PC 与移动端都完整可用。
- [ ] **修复平台红线**：
  - 补齐 `macos/Runner/DebugProfile.entitlements` 与 `Release.entitlements` 的 `network.client`、`network.server`、`device.audio-input`。
  - 补齐 `macos/Runner/Info.plist` 的 `NSMicrophoneUsageDescription`。
  - 用 `PlatformCapabilities` 守卫 `SystemChrome.setPreferredOrientations`、`SystemUiMode.leanBack` 与 `in_app_purchase`。
  - 补全 `DeviceProfiler` 的 macOS / Windows 真实内存读取。
- **验收**：`packages/musecue_core` 通过 `dart analyze` 与 `dart test`；主工程 `flutter analyze` 通过；`flutter build macos --debug` 成功运行且能录音/加载模型；Android 端回归检查无报错。

### Phase 2：桌面窗口能力、独立持久化与口播悬浮体验
**目标**：完整落地 PC 端三种窗口模式、每模式独立记忆、macOS 刘海吸附与高价值录屏刚需。

- [ ] 引入 `window_manager` 与全局快捷键依赖（如 `hotkey_manager`），编写 `lib/platform/desktop_window_service.dart` 与 `desktop_window_preferences.dart`（含显示器越界防丢逻辑）。
- [ ] 实现 macOS Swift 原生通道（透明、`sharingType = .none`、`ignoresMouseEvents`、刘海检测与吸附、辅助功能权限检查）。
- [ ] 同步编写 Windows C++ 原生通道（透明、`WDA_EXCLUDEFROMCAPTURE`、`WS_EX_TRANSPARENT`、显示器顶边居中吸附）。
- [ ] 实现 `lib/ui/desktop/` 外壳：悬浮无边框背景独立透明容器、悬停显控控制条、模式切换器、桌面窗口设置面板（严格复用 `lib/ui/shared/` 提词核心视图，严禁复制分叉）。
- **验收**：macOS 上验证三种模式切换、各自独立记忆宽高/位置/透明度、拔屏/坐标越界回退、OBS/系统录屏隐身、点击穿透 + 热键解除穿透、刘海屏上下贴合、悬停显控。

### Phase 3：PC 高精度模型、多镜像容灾下载与麦克风切换
**目标**：解决国内下载困难，提升 PC 端识别精度与外置麦克风可用性。

- [ ] 升级 `AsrModelInfo` 为多镜像源 `downloadSources`，重构 `ModelManagerService` 支持超时熔断、自动回退、HTML 错误页拦截、完整性校验与可选 `mirrors.json` 热更新。
- [ ] 新增 `AsrModelTier.desktopPro` 高精度模型条目，并在 `SherpaOnnxEngine` 中增加 `OnlineParaformerModelConfig` 兼容与桌面端默认 4 线程推理。
- [ ] 打通 `record` 插件的 `listInputDevices()`，在设置与提词侧栏提供麦克风设备选择并传给 `VoiceFollowSessionNotifier`（PC 与移动端通用）。
- **验收**：模拟首源超时/返回 404/返回 HTML 均能自动无缝切换到下一镜像并成功安装；PC 端可正常切换 USB 麦克风并实时进行离线语音跟随。

### Phase 4：内置本地 MCP Server 与 AI 客户端联调
**目标**：让用户能直接通过 AI 客户端测试读写稿件与操控提词器。

- [ ] 实现 `lib/features/mcp/` 本地 Streamable HTTP MCP Server（默认仅绑定 `127.0.0.1:8766`），全量对接 `MuseCueCoreFacade` 与 `DesktopWindowService`。
- [ ] 实现 `bin/musecue_mcp_bridge.dart` `stdio` 桥接入口。
- [ ] 在设置页增加「AI / MCP 控制」卡片（开关、端口、状态指示、一键复制客户端配置 JSON、近期调用日志）。
- [ ] 编写 MCP 协议层与 Facade 工具调用单元测试。
- **验收**：在 Antigravity / Claude Desktop / Cursor 中连接 MuseCue MCP Server，实测完成「AI 写稿 → `create_script(loadImmediately: true)` → `set_window_mode("topDocked")` → `set_window_options(backgroundOpacity: 0.7)` → `prompter_control("play")`」端到端闭环。

---

## 9. 全局验证命令与手动回归清单

### 自动化验证命令（每个 Phase 结束前必跑）

```bash
# 1. 纯 Dart 无头核心校验与测试（确保零 Flutter 依赖）
cd packages/musecue_core && dart analyze && dart test

# 2. 主工程静态检查与单元测试
cd ../.. && flutter analyze && flutter test

# 3. 桌面端构建验证（macOS）
flutter build macos --debug

# 4. 移动端回归验证（严禁顾 PC 丢移动端）
flutter build apk --debug --target-platform android-arm64
```

### 关键手动回归清单

- **移动端回归**：Android 真机打开稿件、切换三种滚动模式、语音口令回滚、局域网导演遥控正常连接、退出提词页麦克风指示灯熄灭。
- **导演模式全端回归**：分别用 macOS 和 Android 开启导演模式，手机/电脑浏览器均能正常控制并同步稿件，文案无端侧误导。
- **桌面窗口记忆回归**：分别调整 `normal`、`floating`、`topDocked` 的尺寸、位置、透明度后重启应用，三者参数均保持独立且准确还原。
- **录屏隐身与穿透回归**：macOS 启动 QuickTime/OBS 全屏录屏，开启隐身后录制画面无提词窗；开启点击穿透后可直接点击底层窗口，按全局热键可立即恢复操控。
- **MCP 实机联调**：确认未开启局域网暴露，仅 `127.0.0.1` 可访问；AI 推送稿件并控制滚动时，桌面 UI 与数据库实时同步。

---

## 10. 已知待确认细节（可边推进边定）

1. **自建镜像源**：Phase 3 默认先内置「`hf-mirror.com` + 公益 GitHub 加速代理 + 官方直连兜底」及远程 `mirrors.json` 热更新能力；若后续准备自建国内 OSS/CDN，直接追加进清单即可。
2. **Windows 真机编译验收**：当前开发环境为 macOS，Phase 2 会同步写完 `windows/runner/` 原生通道代码，完成后需在 Windows 机器上执行 `flutter build windows` 并实测 `WDA_EXCLUDEFROMCAPTURE` 与穿透效果。
3. **默认全局快捷键冲突**：默认推荐 `Cmd/Ctrl + Shift + Space / P / H / M`，若与常用软件冲突，可在桌面设置中自定义修改。
