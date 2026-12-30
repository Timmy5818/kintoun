<div align="center">

<img src="docs/logo.png" width="128" alt="Kumohane AI">

# Kumohane AI

**一个 Siri AI 风格的窗口，汇集你所有的 AI 工具。**<br>
Claude Code、GitHub Copilot、Google Antigravity、通过 SSH 连接的服务器上的 AI 工具，以及任何兼容 OpenAI 的 API，全部集成在一个 Windows 和 macOS 原生应用中。

<p>
  <a href="https://github.com/Timmy5818/kumohane-ai/releases/latest"><img alt="最新版本" src="https://img.shields.io/github/v/release/Timmy5818/kumohane-ai?label=DOWNLOAD&logo=github&style=for-the-badge"></a>
  <img alt="支持平台" src="https://img.shields.io/badge/Windows%20%7C%20macOS-x64%20%26%20Apple%20silicon-0A84FF?style=for-the-badge">
  <img alt="界面语言" src="https://img.shields.io/badge/UI-21%20languages-BF5AF2?style=for-the-badge">
</p>

<p>
本 README 还提供以下语言版本：
<a href="./README.md">🇺🇸 English</a> ·
<a href="./README.zh-TW.md">🇹🇼 繁體中文</a> ·
<a href="./README.ja-JP.md">🇯🇵 日本語</a> ·
<a href="./README.ko-KR.md">🇰🇷 한국어</a> ·
<a href="./README.es-ES.md">🇪🇸 Español</a> ·
<a href="./README.fr-FR.md">🇫🇷 Français</a> ·
<a href="./README.de-DE.md">🇩🇪 Deutsch</a> ·
<a href="./README.pt-BR.md">🇧🇷 Português</a> ·
<a href="./README.ru-RU.md">🇷🇺 Русский</a>
</p>

<img src="docs/screenshots/cn/chat.png" width="860" alt="Kumohane AI 聊天窗口">

</div>

---

**Kumohane AI**（雲羽，*“云之羽”*）是一款桌面应用，它连接你已经在用的 AI 工具，并把它们放进一个简洁的界面中，**外观和手感参照 Siri AI**：半透明的 Liquid Glass 窗口、随处可唤出的快速提问栏，以及 macOS 原生控件。

它不会取代你的 AI 工具，也不需要注册新账号。它会在本机或**通过 SSH 在远程机器上**运行你已安装的 `claude`、`copilot` 和 `agy` 命令行工具，并显示所有对话，包括你在终端里发起的对话。

* 💬 **所有 AI 集中在一个侧边栏**：Claude Code、GitHub Copilot、Google Antigravity、SSH 服务器、兼容 OpenAI 的 URL
* 🌐 **SSH 远程**：无需打开终端，就能与 VPS 上运行的 Claude Code 聊天
* ⚡ **快速提问**：Siri 风格的悬浮输入栏，可从菜单栏、快捷键或桌面宠物唤出
* 🧠 **桌面 AI 应用该有的都有**：流式回复、Markdown、表格、代码复制、图片和文件、斜杠命令、模型与思考切换、权限卡片
* 🗂️ **对话管理**：按项目分组、置顶、重命名、删除、搜索、在新窗口中打开、在对话内搜索
* 🌿 **Git 面板**：更改、差异对比、提交、分支、拉取和推送
* 🎨 **随心定制**：12 种配色方案、字体与行高、背景图片、完整 Liquid Glass 或磨砂玻璃
* 🐾 **可选的桌面宠物**，会对 AI 正在做的事情作出反应；安装时可以不装
* 🪶 **轻量**：没有内嵌浏览器；使用 Rust 和 Flutter 编写

> [!NOTE]
> Kumohane AI 是一个独立项目，**与 Apple 没有任何关联**；提到“Siri AI”只是为了描述视觉风格。本项目也与 Anthropic、GitHub、Google 或 OpenAI 无关。它们的名称和标志归各自所有者所有。

# 目录 <!-- omit in toc -->

- [下载](#download)
- [聊天窗口](#chat-window)
- [支持的 AI 工具](#supported-ai-tools)
- [SSH 远程：与服务器上的 AI 聊天](#ssh-remote)
- [快速提问](#quick-ask)
- [设置](#settings)
- [桌面宠物（可选）](#desktop-pet)
- [从 筋斗雲 / Kintoun 升级](#upgrading)
- [从源代码构建](#building)
- [常见问题](#faq)
- [许可证](#license)

<a name="download"></a>

# 下载

最新版本：**3.0.2** · [所有版本](https://github.com/Timmy5818/kumohane-ai/releases)

| 你的电脑 | 文件 |
|---|---|
| Windows 10 / 11（64 位） | **[KumohaneAI-3.0.2-Windows-x64-Setup.exe](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Setup.exe)**（安装程序） |
| Windows，使用 MSI 部署 | **[KumohaneAI-3.0.2-Windows-x64.msi](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64.msi)** |
| Windows，免安装 | **[KumohaneAI-3.0.2-Windows-x64-Portable.zip](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Portable.zip)** |
| 搭载 Apple 芯片的 Mac（M1 及更新机型） | **[KumohaneAI-3.0.2-macOS-AppleSilicon.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.pkg)**<br>[KumohaneAI-3.0.2-macOS-AppleSilicon.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.dmg) |
| 搭载 Intel 的 Mac | **[KumohaneAI-3.0.2-macOS-Intel.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.pkg)**<br>[KumohaneAI-3.0.2-macOS-Intel.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.dmg) |

需要 macOS 11 或更高版本。不确定自己的 Mac 是哪种？苹果菜单 → 关于本机 → 查看“芯片”或“处理器”。在 Windows 上 `.exe` 和 `.msi` 二选一即可，不要同时安装：它们会安装到同一位置。

### 选择要安装的内容

安装程序允许你选择 **AI 聊天窗口**、**桌面宠物**，或两者都装。之后可以随时添加或移除其中任意一项。

| 安装程序 | 如何选择 | 之后如何更改 |
|---|---|---|
| `.exe` | 先选语言，再勾选想要的功能 | 再次运行安装程序 |
| `.msi` | “Custom Setup”：把不需要的部分设为“Entire feature will be unavailable”（仅英文界面） | 设置 → 应用 → Kumohane AI → 修改 |
| `.pkg` | 在有图片的那一页勾选想要的功能 | 再次运行 pkg |
| `.dmg` | 全部安装：把 App 拖到“应用程序” | 运行 pkg |

如果只安装聊天窗口，菜单和设置中不会出现任何与宠物相关的内容。设置侧边栏只会保留一个“安装桌面宠物”入口，链接回下载页面。

<details>
<summary><b>批量安装到多台 Windows 电脑</b></summary>

```bat
start /wait KumohaneAI-3.0.2-Windows-x64-Setup.exe /S /PET=0 /UILANG=cn
msiexec /i KumohaneAI-3.0.2-Windows-x64.msi /qn ADDLOCAL=Core,Chat
```

过程中不会弹出窗口。`/PET=0` 不安装桌面宠物，`/CHAT=0` 不安装聊天窗口，`/UILANG=` 指定首次启动时的语言。退出代码 0 表示成功。App 会安装给运行命令的用户。
</details>

### 首次启动时的警告

本应用没有使用付费的开发者证书签名，因此系统会在首次运行时发出警告。

<details>
<summary><b>Windows：“Windows 已保护你的电脑”</b></summary>

点击 **更多信息** → **仍要运行**。它只为当前用户安装，不需要管理员权限。
</details>

<details>
<summary><b>macOS：“无法打开”或“来自身份不明的开发者”</b></summary>

1. 右键点击 pkg → **打开** → 再点一次 **打开**。
2. 仍然被拦截？系统设置 → 隐私与安全性，向下滚动到该安装程序，点击 **仍要打开**。

如果安装后的应用打不开，请在终端中运行：

```bash
xattr -dr com.apple.quarantine "/Applications/Kumohane AI.app"
```
</details>

<details>
<summary><b>验证下载文件</b></summary>

每个版本都附带由云端构建生成的 `SHA256SUMS.txt`。要确认文件确实是在 GitHub 上由这份源代码构建、之后没有被替换，请安装 [GitHub CLI](https://cli.github.com) 并运行：

```bash
gh attestation verify KumohaneAI-3.0.2-Windows-x64-Setup.exe --repo Timmy5818/kumohane-ai
```
</details>

<a name="chat-window"></a>

# 聊天窗口

<img src="docs/screenshots/cn/chat-dark.png" width="860" alt="深色模式下的聊天窗口">

| 打开方式 | 效果 |
|---|---|
| 点击应用图标，或在应用运行时再次打开它 | 打开聊天窗口 |
| 全局快捷键 **⌥Space**（Windows：**Alt+Space**） | 在任意应用中唤出聊天窗口；按键可以修改 |
| 左键点击菜单栏（任务栏）中的 Kumohane AI 图标 | 在屏幕中央打开 **快速提问** |
| 点击桌面宠物 | 在角色上方打开 **快速提问** |

* **输入**：可展开的多行输入框、图片和文件（＋ 按钮、拖放、粘贴）、斜杠命令（用 ↑↓ 选择）、语音输入
* **回复**：流式文本、Markdown、表格、带复制按钮的语法高亮代码、AI 正在使用的工具、停止按钮。每条回复都可以以 Markdown 格式**复制**、**重新生成**或**朗读**，你也可以**编辑**自己的消息后重新发送
* **权限**：当 AI 想要修改文件或运行命令时，会弹出一张卡片让你选择 **允许**、**拒绝** 或 **在此对话中允许**。你也可以改为沿用 Claude Code 自身的权限设置
* **对话**：按项目分组、置顶对话排在最上方、重命名、删除（需确认）、搜索、在新窗口中打开、在对话内搜索。对话打开时定位到最新消息，向上滚动时加载更早的消息
* **状态栏**位于输入框上方：显示已用上下文、项目文件夹、当前模型以及本轮耗时
* **项目文件夹**：新对话会使用上次的文件夹，并记住最近使用的五个
* **Git 面板**：已更改的文件、暂存、差异对比、提交、分支、拉取和推送（仅限本地文件夹）

<img src="docs/screenshots/cn/new-chat.png" width="860" alt="开始新对话：选择 AI 和项目文件夹">

<a name="supported-ai-tools"></a>

# 支持的 AI 工具

在 **设置 → AI 来源** 中添加来源、重命名或更换图标。侧边栏按来源对对话进行分组。正在运行的对话旁会显示加载动画，包括在终端中运行的对话。双击对话可在新窗口中打开。

| 来源 | 你需要 | 以往对话 | 备注 |
|---|---|:---:|---|
| Claude Code | 已安装 `claude` 命令 | ✅ | 可切换模型、思考强度和权限模式 |
| GitHub Copilot | 已安装并登录 Copilot CLI | ✅ | |
| Google Antigravity | 已安装并登录 `agy` | ✅ | |
| **SSH 远程** | 主机名和用户名（使用你的 SSH 配置） | ✅ | 在**远程机器上**运行 Claude Code 等工具（[详情](#ssh-remote)） |
| AI URL | 兼容 OpenAI 的 URL 和 API 密钥 | 在 Kumohane AI 中发起的对话 | 自托管模型（Ollama、LM Studio…）或其他服务 |
| 其他命令 | 任何支持 [ACP](https://agentclientprotocol.com) 的命令行工具 | 取决于工具 | |

* **旧对话也会显示。** 你在终端中进行过的对话都会列出来；打开其中一个即可从上次中断的地方继续。Copilot 和 Antigravity 的对话直接从工具本身读取；如果新对话没有出现，右键点击来源 → **刷新**。
* **重命名保持同步。** 在 Kumohane AI 中重命名对话，会同步重命名 Claude Code（包括 SSH 远程）、Copilot 和 Antigravity 中的对话；在这些工具中使用 `/rename`，几秒内也会同步到这里。
* **删除**时，Antigravity 和 Copilot 的记录会移到回收站 / 废纸篓。
* 可在 设置 → AI 来源 中为每个工具**登录、退出登录和安装**。系统会打开一个真正的终端窗口，让你完成工具自己的登录流程；Kumohane AI 永远看不到你的密码。
* **API 密钥**保存在系统钥匙串（Windows 凭据管理器）中，绝不写入设置文件。

<a name="ssh-remote"></a>

# SSH 远程：与服务器上的 AI 聊天

如果你在 VPS 或开发服务器上运行 Claude Code，就可以直接从桌面与它聊天。不需要缓慢的终端会话，也不需要在服务器上部署网页界面。

<img src="docs/screenshots/cn/settings-ai-sources.png" width="720" alt="包含 SSH 远程的 AI 来源">

**设置方法**

1. 先确认你已经能从终端连接，例如 `ssh dev@my-vps`。推荐使用密钥登录；Kumohane AI 使用你平常的 SSH 配置（`~/.ssh/config`、密钥、agent），绝不会索要或保存密码。
2. 在服务器上安装 AI 工具（例如 `claude`）并登录一次。
3. 在 Kumohane AI 中打开 **设置 → AI 来源 → 添加 → SSH 远程**。输入主机（`user@host`，或 SSH 配置中的 `Host` 别名）。如果需要**跳板机**，也填写该字段。
4. 服务器会出现在侧边栏中，并拥有自己的对话。新建对话时可以选择**服务器上的**项目文件夹。

**你能获得什么**

* AI **在服务器上**运行，并**在服务器上**修改文件，就像你自己 SSH 登录后启动 `claude` 一样。
* 你在该服务器上的以往对话都会列出来，可以重命名并继续。
* 权限卡片、模型切换、附件和快速提问的用法都和本地工具一样。
* 可以从 设置 → AI 来源 发起服务器上工具的登录；它会为你打开一个已建立 SSH 会话的终端。
* 如果连接失败，来源会显示 SSH 错误信息，让你知道该修复什么。

<a name="quick-ask"></a>

# 快速提问

<img src="docs/screenshots/cn/quick-ask.png" width="520" alt="快速提问">

点击菜单栏（任务栏）图标或桌面宠物，就会弹出一个 Siri 风格的半透明输入栏：

* 长问题会自动换行，最多五行，超出后在输入框内滚动
* 输入框下方有一行文字，显示问题会发送给哪个 AI、哪个对话。你可以在设置中把它固定到某个对话，或者每次都用选定的 AI 和项目文件夹新建对话
* 可以附加图片或文件；只有剪贴板中有图片或文件时才会出现“粘贴”
* 收到回答后，面板会移到屏幕中上方。点击展开按钮即可在完整聊天窗口中继续
* 点击外部会关闭它，但 AI 还在思考时不会。如果 AI 需要权限，它会再次弹出

<a name="settings"></a>

# 设置

所有设置都在同一个侧边栏中：顶部是 **通用**，然后是 **聊天** 和 **桌面宠物** 两个部分，最后是 **关于**。

| 通用 | 外观 |
|:---:|:---:|
| <img src="docs/screenshots/cn/settings-general.png" width="420" alt="通用"> | <img src="docs/screenshots/cn/settings-appearance.png" width="420" alt="外观"> |
| 登录时启动、登录时打开聊天、界面大小、玻璃效果、语言、导出和导入所有设置 | 所有窗口共用的 12 种配色方案、聊天宽度、字体、行高、背景图片 |
| **模型与权限** | **快速提问** |
| <img src="docs/screenshots/cn/settings-model.png" width="420" alt="模型与权限"> | <img src="docs/screenshots/cn/settings-quick-ask.png" width="420" alt="快速提问设置"> |
| 默认模型、思考强度、权限模式 | 问题发送到哪里、面板出现的位置、动画 |
| **快捷键与语音** | **聊天备份** |
| <img src="docs/screenshots/cn/settings-shortcuts.png" width="420" alt="快捷键与语音"> | <img src="docs/screenshots/cn/settings-backup.png" width="420" alt="聊天备份"> |
| 打开聊天的快捷键、按 Enter 或 ⌘Enter 发送、语音输入语言 | 导出和导入所有聊天设置，**可选择包含 API 密钥**（请妥善保管该文件） |

**玻璃效果**：*完整 Liquid Glass* 会像 Siri AI 一样折射背后的内容。*磨砂玻璃* 只做模糊处理，占用内存更少；在 macOS 上会切换为系统原生的不透明控件。更改此项时会先询问再重新打开窗口，以免正在生成的回答被中断。

在 macOS 上，开关、菜单和弹出窗口都是系统自带的控件。在 Windows 上则由应用自行绘制相同的布局，标题栏采用新版记事本和文件资源管理器的风格：

<img src="docs/screenshots/cn/windows-settings.png" width="640" alt="Windows 上的设置">

**语言**：English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский, Tiếng Việt, Bahasa Indonesia, Bahasa Melayu, Filipino, ไทย, ខ្មែរ, မြန်မာ, हिन्दी, বাংলা, العربية, اردو.

<a name="desktop-pet"></a>

# 桌面宠物（可选）

> [!TIP]
> 桌面宠物是一个**可选组件**。安装时取消勾选“桌面宠物”，本应用就是一个纯粹的 AI 聊天应用。之后再次运行安装程序即可添加宠物。

一个小角色住在你桌面的角落，会随着你的 AI 改变状态：AI 思考或使用工具时它在工作，完成时它很开心，没人在时它就睡觉。

<div align="center">
<img src="packs/goku/preview/working.webp" width="200" alt="工作中"> <img src="packs/goku/preview/happy.webp" width="200" alt="开心"> <img src="packs/goku/preview/sleeping.webp" width="200" alt="睡觉">
</div>

| 操作 | 结果 |
|---|---|
| 左键点击角色 | 打开快速提问（仅安装宠物时：说一句台词） |
| 拖动 | 移动角色（开启“吸附右侧”时，会回到右边缘） |
| 右键点击，或点击托盘图标 | 打开菜单 |

| 工作中 | 开心 | 睡觉 | 等待中 | 空闲 |
|:---:|:---:|:---:|:---:|:---:|
| <img src="packs/goku/preview/working.webp" width="130"> | <img src="packs/goku/preview/happy.webp" width="130"> | <img src="packs/goku/preview/sleeping.webp" width="130"> | <img src="packs/goku/preview/waiting.webp" width="130"> | <img src="packs/goku/preview/idle.webp" width="130"> |
| AI 正在运行 | 平常，或刚刚完成 | 30 分钟没有 AI 活动，或 15 分钟没有输入 | AI 在等你 | 手动设置 |

以上是默认设置；可以在“何时显示”中修改，或添加你自己的状态。内置角色是 **悟空**（`packs/goku/`）；应用本身并不绑定任何角色。

在 设置 → AI 连接 中**连接你的 AI 工具**。宠物会对 Claude Code、GitHub Copilot 和 Google Antigravity 作出反应，包括 Kumohane AI 窗口中的对话。

| 工具 | 通知添加位置 | 备注 |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | |
| GitHub Copilot | `~/.copilot/hooks/kintoun.json` | Copilot CLI |
| Google Antigravity | `~/.gemini/config/hooks.json` | 应用、IDE 和 CLI；没有“在等你”事件 |

只会记录“思考中”或“完成”这样的一个词。**绝不读取你的对话内容。** 现有设置会被保留，并在任何更改前先备份。关闭此功能会移除通知（删除 macOS 应用前请先关闭；Windows 卸载程序会自动帮你处理）。

**使用自己的角色**：在 设置 → 角色与状态 中替换单个状态，或从文件夹或 ZIP 导入一整套角色。支持透明背景的动态 WebP、APNG、GIF 或静态 PNG；正方形，256–1024 px；1–8 秒。导入窗口中附有用 AI 制作动画的步骤、提示词和示例文件。

### 在聊天窗口里

打开“设置 → 聊天宠物”，角色会坐在聊天窗口的角落，跟着 AI 变化：工作中、等你回复、完成了。它有自己的位置，不会挡住对话和输入框；新对话的界面不会显示。

<div align="center">
<img src="docs/screenshots/cn/chat-pet.png" width="860" alt="聊天窗口角落的角色">
</div>

### 宠物截图

| 角色与状态 | 外观与位置 |
|:---:|:---:|
| <img src="docs/screenshots/cn/pet-characters.png" width="420" alt="角色与状态"> | <img src="docs/screenshots/cn/pet-position.png" width="420" alt="外观与位置"> |
| **何时显示** | **台词** |
| <img src="docs/screenshots/cn/pet-when.png" width="420" alt="何时显示"> | <img src="docs/screenshots/cn/pet-lines.png" width="420" alt="台词"> |
| **AI 联动** | **聊天宠物** |
| <img src="docs/screenshots/cn/settings-ai-connections.png" width="420" alt="AI 联动"> | <img src="docs/screenshots/cn/settings-chat-pet.png" width="420" alt="聊天宠物"> |

| 开心 | 工作中 |
|:---:|:---:|
| <img src="docs/screenshots/cn/pet-happy.png" width="300" alt="开心"> | <img src="docs/screenshots/cn/pet-working.png" width="300" alt="工作中"> |

*气泡里是可以自己编辑的台词（上图是日文加中文）。内置角色的台词是日文，下面加上界面语言的翻译（界面是日文时只有日文）。*

<a name="upgrading"></a>

# 从 筋斗雲 / Kintoun 升级

Kumohane AI 以前名为 **筋斗雲（Kintoun）**。直接在旧版上安装新版即可：

* 旧应用会被自动移除（Windows 会将其卸载；Mac 的 pkg 会删除 `筋斗雲.app`）。
* 你的设置、对话、角色和台词会在首次打开时迁移到新的文件夹。
* “登录时启动”设置会保留。
* 旧的下载链接和旧的仓库地址都会重定向到这里。

<a name="building"></a>

# 从源代码构建

你需要 [Rust](https://rustup.rs) 1.92+ 和 [Flutter](https://docs.flutter.dev/get-started/install) 3.50：

```bash
git clone https://github.com/Timmy5818/kumohane-ai.git
cd kumohane-ai
(cd app && flutter build macos --release)   # on Windows: flutter build windows --release
cargo run --release
```

正式版安装程序由 `.github/workflows/build.yml` 在云端构建：Windows 的 `.exe`（NSIS）、`.msi`（WiX 5）和免安装 zip，以及 Mac 的 `.dmg` 和 `.pkg` 文件。要在自己的 Mac 上制作 pkg：先运行 `tools/setup-mac.sh`（首次），再运行 `tools/package.sh`。

<details>
<summary><b>项目结构</b></summary>

```
src/main.rs             Main process: event loop, menus, hotkeys
src/chat/               Chat host (separate process): AI connections, history, permissions, Git, backup
  claude.rs acp.rs        Claude Code; Copilot, Antigravity and other ACP tools
  remote.rs api.rs        SSH remote; OpenAI-compatible URLs
  auth.rs launch.rs       Sign-in status, install and sign-in; starting AI tools
src/engine.rs           Which state the pet shows (pure rules)
src/sessions.rs         What each AI is doing
src/hooks.rs            Adding and removing notifications in AI tools
src/config.rs           Settings file and installed components
src/library.rs          Characters, import/export, backup
src/settings_window.rs  Settings window data (separate process)
app/lib/                Settings window UI (Flutter)
app/lib/chat/           Chat window and Quick Ask UI
app/macos/ app/windows/ Window frames (native macOS controls; Windows title bar and blur)
src/platform/           Windows- and macOS-specific code
packaging/  tools/      Installers (NSIS, WiX, pkg); logo, icons and packaging
```

标志由 `tools/make_logo.swift` 绘制；`tools/make_icon.py` 再据此生成所有尺寸的图标。如果你用 Claude Code 开发这份代码，它会自动读取[开发者指南](.claude/skills/kintoun-dev/SKILL.md)。
</details>

<a name="faq"></a>

# 常见问题

**聊天提示找不到 Claude Code。** 请在终端中确认 `claude` 可以正常运行，并且你已登录。设置 → AI 来源 中也会显示状态，并提供登录按钮。

**设置和对话保存在哪里？** Windows：`%APPDATA%\KumohaneAI`。macOS：`~/Library/Application Support/KumohaneAI`。各工具自己的历史记录（例如 `~/.claude`）保留在原处；Kumohane AI 只读取它们。

**我想以后再添加桌面宠物。** 再次运行同一版本的安装程序，勾选“桌面宠物”即可（`.msi`：设置 → 应用 → 修改）。你的对话和设置都会保留。

**如何卸载？** Windows：设置 → 应用 → 卸载。macOS：设置 → 关于 → **卸载…**，可以选择是否保留聊天和设置。

**宠物不见了。** 托盘图标 → 回到右下角。如果仍然看不到，请把图层设为“始终置顶”。

<a name="license"></a>

# 许可证

代码（`src/`、`app/`、`tools/`、`packaging/`）和应用图标（`assets/`）采用 **MIT** 许可证：[LICENSE](LICENSE)。

`packs/goku/` 中的角色动画是**非官方、非商业的同人作品**，**不在 MIT 许可证范围内**。龙珠和孙悟空归其权利人所有，本项目与鸟山明、Bird Studio、集英社或东映动画没有任何关联。这些动画由 AI 生成，并与应用分开存放。详见 [NOTICE.md](NOTICE.md)。权利人如有疑虑，请[提交 issue](https://github.com/Timmy5818/kumohane-ai/issues)。

使用的开源软件：[docs/THIRD_PARTY.md](docs/THIRD_PARTY.md)。路线图：[docs/PLAN.md](docs/PLAN.md)。
