# 灵羽 (LingYu)

跨平台 AI 聊天助手，一套 Flutter 代码同时运行在 Windows 桌面端与 Android / iOS 移动端。

灵羽以 **DeepSeek-V4-Flash** 为默认模型，通过 DeepSeek 的 Anthropic 兼容端点接入，支持流式输出、Markdown 渲染、快捷指令、AI 主动弹窗、聚焦模糊等能力，并采用 Material Design 3（Material You / 莫奈取色）设计语言。

## 功能特性

### 通用能力

- **流式对话**：SSE 流式接收 AI 回复，逐字渲染。
- **双协议自动切换**：Base URL 含 `/anthropic` 时自动使用 Anthropic Messages 格式，否则使用 OpenAI Chat Completions 格式。
- **Markdown 渲染**：表格、列表、代码块高亮（`flutter_markdown` + `highlight`）。
- **消息模板**：内置 `lingyu-message.md` 系统提示词模板，自动填充"用户发送的信息 / 用户使用的功能"。
- **快捷指令**：润色、总结、翻译、续写，一键唤起；输入框为空时自动读取剪贴板。
- **AI 主动弹窗**：AI 可在回复中通过 `<Dialog options='[...]'/>` / `<Dialog agree .../>` 指令主动弹出选项或确认对话框，选择结果回传继续对话。
- **思考过程**：支持显示 AI 的 `<Thinking>` 思考块，可在设置中关闭。
- **精准复制**：AI 通过 `<Start>` / `<End>` 指定要复制的文本区间，复制确认时只复制指定内容，标签在应用内隐藏。
- **历史记录**：本地持久化（Hive），支持一键清除（工具栏按钮或输入 `/clear`）。
- **Material Design 3**：`ColorScheme.fromSeed` + `tonalSpot` 莫奈取色，组件级主题统一走语义色。
- **深浅主题**：跟随系统 / 浅色 / 深色三档切换，即点即生效。
- **自定义字体**：内置思源黑体（Noto Sans SC），可在设置中切换。

### 桌面端（Windows）

- **全局快捷键**：`Ctrl + Shift + Space`（macOS 为 `Cmd + Shift + Space`）唤起 / 隐藏。
- **悬浮小窗**：无边框、置顶、右下角弹出、失焦自动隐藏。
- **聚焦模糊模式**：快捷键打开时窗口铺满整个屏幕（含任务栏），背景为模糊的屏幕画面 + 暗色遮罩，中央是清晰的聊天面板；点击空白处、再次按快捷键或切换应用即可退出。可在设置中关闭。
- **沉浸动画**：打开时面板由大变小淡入，退出时由小变大淡出。
- **面板内设置**：沉浸模式下设置页与聊天面板同尺寸切换，不再全屏覆盖。
- **单实例保护**：同一时间只允许一个实例运行，避免 Hive 存储锁冲突。

### 移动端（Android / iOS）

- **语音输入**：基于 `speech_to_text`，中文优先，识别结果自动回填输入框。
- **全屏聊天界面**：与桌面端共享同一套 UI 与业务逻辑。

## 技术栈

| 模块 | 技术 |
| --- | --- |
| 框架 | Flutter 3.22+ |
| 状态管理 | Riverpod（`flutter_riverpod`） |
| 本地存储 | Hive（`hive_flutter`） |
| 网络请求 | `dio` + `sse` |
| 桌面快捷键 | `hotkey_manager` |
| 桌面窗口 | `bitsdojo_window` |
| 屏幕捕获 | `win32` + `ffi` |
| 语音识别 | `speech_to_text`（移动端） |
| Markdown | `flutter_markdown` + `highlight` |
| 工具 | `intl` |

## 快速开始

### 环境要求

- Flutter SDK 3.22+（本项目开发环境为 `D:\Flutter\flutter-sdk`，master 3.47.0）
- Windows 桌面端：Visual Studio 2022（含 C++ 桌面开发工作负载）
- 移动端：Android Studio / Xcode（按需）

### 安装与运行

```bash
flutter pub get
```

Windows 桌面端：

```bash
flutter run -d windows
```

Android / iOS：

```bash
flutter run -d android
flutter run -d ios
```

> 国内网络环境下拉取依赖时，可先设置镜像：
>
> ```powershell
> $env:PUB_HOSTED_URL='https://mirrors.bfsu.edu.cn/dart-pub'
> $env:FLUTTER_STORAGE_BASE_URL='https://mirrors.bfsu.edu.cn/flutter'
> ```

## 使用说明

### 模型配置

在"设置"页中配置：

- **API Key**：DeepSeek API 密钥（仅保存在本地 Hive 中）。
- **模型标识符**：用户自定义，默认 `deepseek-v4-flash`。
- **Base URL**：默认 `https://api.deepseek.com/anthropic`（DeepSeek Anthropic 兼容端点）。

### 设置项一览

- 主题模式：跟随系统 / 浅色 / 深色
- 启用思考：显示 / 隐藏 AI 思考过程
- 自定义字体：内置字体 / 系统默认字体
- 聚焦模糊：开启 / 关闭沉浸式模糊背景（仅桌面端）

### 对话协议（进阶）

`lingyu-message.md` 定义了 AI 回复时的机器可读指令：

- `<Thinking>...</Thinking>`：思考过程，仅在启用思考时显示。
- `<Start>` / `<End>`：指定复制区间，应用内隐藏标签。
- `<Dialog options='[...]'/>`：触发选项弹窗。
- `<Dialog agree message="..."/>`：触发同意 / 不同意确认弹窗。

## 目录结构

```
lib/
├── main.dart                      # 入口：按平台启动桌面或移动端
├── core/
│   ├── providers/                 # Riverpod 全局状态（聊天 / 设置）
│   ├── services/                  # API、存储、语音、屏幕捕获、指令解析
│   └── models/                    # 消息、设置实体
├── ui/
│   ├── chat/                      # 聊天主界面（双端共用）与消息组件
│   ├── settings/                  # 设置页
│   └── desktop/                   # 桌面浮动窗口（悬浮小窗 + 聚焦模糊）
└── utils/                         # 平台工具、主题常量
```

## 测试

```bash
flutter test
```

当前共 31 个测试用例，覆盖消息 / 设置模型、解析器、对话框组件、设置页冒烟、全链路交互等。

## 常见问题

### Windows 构建报 C4819 / C2059（中文注释导致）

`windows/runner/*.cpp` 只能写 ASCII 注释，中文在 GBK 代码页下会触发编码告警并导致编译失败。

### 启动报 `PathAccessException: lock failed`

多为多个灵羽实例同时运行导致 Hive 锁冲突。程序已内置单实例保护，正常情况下不会出现；若仍遇到，请先关闭所有 `lingyu.exe` 进程再启动。

### `flutter run -d windows` 报 `Error waiting for a debug connection`

程序内置了单实例保护：如果后台已有灵羽实例在运行，`flutter run` 新启动的调试实例会直接退出，导致 Flutter 工具等不到调试连接。运行 `flutter run` 前，请先关闭所有正在运行的 `lingyu.exe`（任务管理器或 `Stop-Process -Name lingyu`）。

## 说明

本项目的设计与实现由 Codex Agent（DeepSeek-V4-Flash 模型驱动）在用户指导下逐步完成。
