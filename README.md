<div align="center">

<img src="docs/logo.png" width="128" alt="Kumohane AI">

# Kumohane AI

**One Siri AI–style window for all your AI tools.**<br>
Claude Code, GitHub Copilot, Google Antigravity, AI tools on your servers over SSH, and any OpenAI-compatible API, in a native app for Windows and macOS.

<p>
  <a href="https://github.com/Timmy5818/kumohane-ai/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/Timmy5818/kumohane-ai?label=DOWNLOAD&logo=github&style=for-the-badge"></a>
  <img alt="Platforms" src="https://img.shields.io/badge/Windows%20%7C%20macOS-x64%20%26%20Apple%20silicon-0A84FF?style=for-the-badge">
  <img alt="Languages" src="https://img.shields.io/badge/UI-21%20languages-BF5AF2?style=for-the-badge">
</p>

<p>
This README is also available in:
<a href="./README.zh-TW.md">🇹🇼 繁體中文</a> ·
<a href="./README.zh-CN.md">🇨🇳 简体中文</a> ·
<a href="./README.ja-JP.md">🇯🇵 日本語</a> ·
<a href="./README.ko-KR.md">🇰🇷 한국어</a> ·
<a href="./README.es-ES.md">🇪🇸 Español</a> ·
<a href="./README.fr-FR.md">🇫🇷 Français</a> ·
<a href="./README.de-DE.md">🇩🇪 Deutsch</a> ·
<a href="./README.pt-BR.md">🇧🇷 Português</a> ·
<a href="./README.ru-RU.md">🇷🇺 Русский</a>
</p>

<img src="docs/screenshots/chat.png" width="860" alt="The Kumohane AI chat window">

</div>

---

**Kumohane AI** (雲羽, *"cloud feather"*) is a desktop app that connects to the AI tools you already use and puts them behind one clean interface **modelled on the look and feel of Siri AI**: a translucent Liquid Glass window, a Quick Ask bar that pops up anywhere, and native macOS controls.

It doesn't replace your AI tools or need a new account. It runs the `claude`, `copilot` and `agy` command-line tools you already have, on this computer or **on a remote machine over SSH**, and shows the conversations, including the ones you started in a terminal.

* 💬 **All your AIs in one sidebar**: Claude Code, GitHub Copilot, Google Antigravity, SSH servers, OpenAI-compatible URLs
* 🌐 **SSH remote**: chat with Claude Code running on your VPS without opening a terminal
* ⚡ **Quick Ask**: a Siri-style floating input bar from the menu bar, a hotkey or the desktop pet
* 🧠 **Everything a desktop AI app does**: streaming replies, Markdown, tables, code copy, images and files, slash commands, model and thinking switches, permission cards
* 🗂️ **Conversation management**: grouped by project, pin, rename, delete, search, open in a new window, search inside a chat
* 🌿 **Git panel**: changes, diffs, commit, branches, pull and push
* 🎨 **Make it yours**: 12 color schemes, fonts and line height, background images, full Liquid Glass or frosted glass
* 🐾 **Optional desktop pet** that reacts to what your AI is doing; you can leave it out at install time
* 🪶 **Light**: no embedded browser; written in Rust and Flutter

> [!NOTE]
> Kumohane AI is an independent project. It is **not affiliated with Apple**; "Siri AI" is mentioned only to describe the visual style. It is also not affiliated with Anthropic, GitHub, Google or OpenAI. Their names and logos belong to their owners.

# Contents <!-- omit in toc -->

- [Download](#download)
- [Chat window](#chat-window)
- [Supported AI tools](#supported-ai-tools)
- [SSH remote: chat with AI on your server](#ssh-remote)
- [Quick Ask](#quick-ask)
- [Settings](#settings)
- [Desktop pet (optional)](#desktop-pet)
- [Upgrading from 筋斗雲 / Kintoun](#upgrading)
- [Building from source](#building)
- [FAQ](#faq)
- [License](#license)

<a name="download"></a>

# Download

Latest version: **3.0.2** · [All releases](https://github.com/Timmy5818/kumohane-ai/releases)

| Your computer | File |
|---|---|
| Windows 10 / 11 (64-bit) | **[KumohaneAI-3.0.2-Windows-x64-Setup.exe](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Setup.exe)** (installer) |
| Windows, deployed with MSI | **[KumohaneAI-3.0.2-Windows-x64.msi](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64.msi)** |
| Windows, no install | **[KumohaneAI-3.0.2-Windows-x64-Portable.zip](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Portable.zip)** |
| Mac with Apple silicon (M1 and later) | **[KumohaneAI-3.0.2-macOS-AppleSilicon.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.pkg)**<br>[KumohaneAI-3.0.2-macOS-AppleSilicon.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.dmg) |
| Mac with Intel | **[KumohaneAI-3.0.2-macOS-Intel.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.pkg)**<br>[KumohaneAI-3.0.2-macOS-Intel.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.dmg) |

Requires macOS 11 or later. Not sure which Mac you have? Apple menu → About This Mac → look at "Chip" or "Processor". Use either the `.exe` or the `.msi` on Windows, not both: they install to the same place.

### Choose what to install

The installer lets you pick **AI chat window**, **Desktop pet**, or both. You can add or remove either one later.

| Installer | How to choose | To change later |
|---|---|---|
| `.exe` | Pick a language, then tick what you want | Run the installer again |
| `.msi` | "Custom Setup": set the part you don't want to "Entire feature will be unavailable" (English only) | Settings → Apps → Kumohane AI → Modify |
| `.pkg` | Tick what you want on the page with pictures | Run the pkg again |
| `.dmg` | Installs everything: drag the app to Applications | Run the pkg |

If you install only the chat window, nothing about the pet appears in menus or settings. The settings sidebar keeps one "Install desktop pet" entry that links back to the download page.

<details>
<summary><b>Install on many Windows computers</b></summary>

```bat
start /wait KumohaneAI-3.0.2-Windows-x64-Setup.exe /S /PET=0 /UILANG=en
msiexec /i KumohaneAI-3.0.2-Windows-x64.msi /qn ADDLOCAL=Core,Chat
```

No windows are shown. `/PET=0` skips the desktop pet, `/CHAT=0` skips the chat window, `/UILANG=` sets the language used on first launch. Exit code 0 means it worked. The app installs for the user who runs the command.
</details>

### First launch warnings

The app isn't signed with a paid developer certificate, so the system warns you the first time.

<details>
<summary><b>Windows: "Windows protected your PC"</b></summary>

Click **More info** → **Run anyway**. It installs for the current user only and doesn't need administrator rights.
</details>

<details>
<summary><b>macOS: "can't be opened" or "unidentified developer"</b></summary>

1. Right-click the pkg → **Open** → **Open** again.
2. Still blocked? System Settings → Privacy & Security, scroll down to the installer and click **Open Anyway**.

If the installed app won't open, run this in Terminal:

```bash
xattr -dr com.apple.quarantine "/Applications/Kumohane AI.app"
```
</details>

<details>
<summary><b>Verify the download</b></summary>

Every release includes `SHA256SUMS.txt`, created by the cloud build. To check that a file was really built from this source code on GitHub and not swapped afterwards, install the [GitHub CLI](https://cli.github.com) and run:

```bash
gh attestation verify KumohaneAI-3.0.2-Windows-x64-Setup.exe --repo Timmy5818/kumohane-ai
```
</details>

<a name="chat-window"></a>

# Chat window

<img src="docs/screenshots/chat-dark.png" width="860" alt="Chat window in dark mode">

| Open it by | What happens |
|---|---|
| Clicking the app icon, or opening the app again while it's running | Opens the chat window |
| The global shortcut **⌥Space** (Windows: **Alt+Space**) | Brings up the chat window from any app; you can change the keys |
| Left-clicking the Kumohane AI icon in the menu bar (taskbar) | Opens **Quick Ask** in the middle of the screen |
| Clicking the desktop pet | Opens **Quick Ask** above the character |

* **Typing**: multi-line input that can be expanded, images and files (＋ button, drag and drop, paste), slash commands (pick with ↑↓), voice input
* **Replies**: streaming text, Markdown, tables, syntax-highlighted code with a copy button, the tools the AI is using, a stop button. Every reply can be **copied** as Markdown, **regenerated** or **read aloud**, and you can **edit** your own message and resend it
* **Permissions**: when the AI wants to edit a file or run a command, a card asks you to **Allow**, **Deny** or **Allow for this chat**. You can also follow Claude Code's own permission settings
* **Conversations**: grouped by project, pinned chats on top, rename, delete (with a confirmation), search, open in a new window, search inside a chat. A chat opens at the latest message and loads older ones as you scroll up
* **Status line** above the input: how much context is used, project folder, current model and how long this turn took
* **Project folders**: a new chat uses the last folder and remembers the five most recent
* **Git panel**: changed files, staging, diffs, commit, branches, pull and push (local folders)

<img src="docs/screenshots/new-chat.png" width="860" alt="Starting a new chat: choose an AI and a project folder">

<a name="supported-ai-tools"></a>

# Supported AI tools

Add sources, rename them and change their icons in **Settings → AI sources**. The sidebar groups chats by source. A spinner shows next to chats that are running, including ones running in a terminal. Double-click a chat to open it in a new window.

| Source | You need | Earlier chats | Notes |
|---|---|:---:|---|
| Claude Code | The `claude` command installed | ✅ | Switch model, thinking effort and permission mode |
| GitHub Copilot | Copilot CLI installed and signed in | ✅ | |
| Google Antigravity | `agy` installed and signed in | ✅ | |
| **SSH remote** | A host name and user (uses your SSH setup) | ✅ | Runs Claude Code and other tools **on the remote machine** ([details](#ssh-remote)) |
| AI URL | An OpenAI-compatible URL and API key | Chats started in Kumohane AI | Self-hosted models (Ollama, LM Studio…) or other services |
| Other command | Any command-line tool that speaks [ACP](https://agentclientprotocol.com) | Depends on the tool | |

* **Your old chats show up too.** Conversations you had in a terminal are listed; open one and continue where you left off. Copilot and Antigravity chats are read from the tools themselves; right-click a source → **Refresh** if a new one doesn't appear.
* **Renames stay in sync.** Renaming a chat in Kumohane AI renames it in Claude Code (including SSH remotes), Copilot and Antigravity, and `/rename` in those tools shows up here within seconds.
* **Deleting** moves Antigravity and Copilot records to the Recycle Bin / Trash.
* **Sign in, sign out and install** each tool from Settings → AI sources. A real Terminal window opens so you go through the tool's own sign-in; Kumohane AI never sees your password.
* **API keys** are kept in the system keychain (Windows Credential Manager), never in the settings file.

<a name="ssh-remote"></a>

# SSH remote: chat with AI on your server

If you run Claude Code on a VPS or a dev server, you can chat with it from your desktop. You don't need a slow terminal session or a web UI on the server.

<img src="docs/screenshots/settings-ai-sources.png" width="720" alt="AI sources with an SSH remote">

**Set it up**

1. Make sure you can already connect from a terminal, e.g. `ssh dev@my-vps`. Key-based login is recommended; Kumohane AI uses your normal SSH setup (`~/.ssh/config`, keys, agent) and never asks for or stores passwords.
2. On the server, install the AI tool (for example `claude`) and sign in once.
3. In Kumohane AI, open **Settings → AI sources → Add → SSH remote**. Enter the host (`user@host`, or a `Host` alias from your SSH config). If you need a **jump host**, fill in that field too.
4. The server appears in the sidebar with its own chats. New chats let you pick a project folder **on the server**.

**What you get**

* The AI runs **on the server** and edits files **there**, as if you had SSH'd in and started `claude` yourself.
* Your earlier chats on that server are listed, and you can rename and continue them.
* Permission cards, model switching, attachments and Quick Ask all work the same as with a local tool.
* Signing in to the tool on the server can be started from Settings → AI sources; it opens a Terminal with the SSH session for you.
* If the connection fails, the source shows the SSH error so you know what to fix.

<a name="quick-ask"></a>

# Quick Ask

<img src="docs/screenshots/quick-ask.png" width="520" alt="Quick Ask">

Click the menu bar (taskbar) icon or the desktop pet and a Siri-style translucent input bar pops up:

* Long questions wrap automatically, up to five lines, then scroll inside the box
* A line under the box shows which AI and which chat the question goes to. In settings you can pin it to one conversation, or start a new chat each time with a chosen AI and project folder
* Attach images or files; "Paste" appears only when the clipboard has an image or a file
* When the answer arrives, the panel moves to the upper middle of the screen. Click the expand button to continue in the full chat window
* Clicking outside closes it, except while the AI is still thinking. If the AI needs permission, it pops back up

<a name="settings"></a>

# Settings

Everything lives in one sidebar: **General** at the top, then the **Chat** and **Desktop pet** sections, then **About**.

| General | Appearance |
|:---:|:---:|
| <img src="docs/screenshots/settings-general.png" width="420" alt="General"> | <img src="docs/screenshots/settings-appearance.png" width="420" alt="Appearance"> |
| Start at login, open chat at login, interface size, glass effect, language, export and import all settings | 12 color schemes shared by every window, chat width, fonts, line height, background image |
| **Model & permissions** | **Quick Ask** |
| <img src="docs/screenshots/settings-model.png" width="420" alt="Model and permissions"> | <img src="docs/screenshots/settings-quick-ask.png" width="420" alt="Quick Ask settings"> |
| Default model, thinking effort, permission mode | Where questions go, where the panel appears, animation |
| **Shortcuts & voice** | **Chat backup** |
| <img src="docs/screenshots/settings-shortcuts.png" width="420" alt="Shortcuts and voice"> | <img src="docs/screenshots/settings-backup.png" width="420" alt="Chat backup"> |
| Hotkey to open chat, Enter or ⌘Enter to send, voice input language | Export and import all chat settings, **optionally including API keys** (keep that file safe) |

**Glass effect**: *Full Liquid Glass* refracts what's behind it, like Siri AI. *Frosted glass* only blurs it and uses less memory; on macOS it switches to the system's native, opaque controls. Changing it asks before reopening the windows, so a running answer isn't cut off.

On macOS, switches, menus and pop-ups are the system's own controls. On Windows the same layout is drawn by the app, with a title bar in the style of the new Notepad and File Explorer:

<img src="docs/screenshots/windows-settings.png" width="640" alt="Settings on Windows">

**Languages**: English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский, Tiếng Việt, Bahasa Indonesia, Bahasa Melayu, Filipino, ไทย, ខ្មែរ, မြန်မာ, हिन्दी, বাংলা, العربية, اردو.

<a name="desktop-pet"></a>

# Desktop pet (optional)

> [!TIP]
> The desktop pet is an **optional component**. Untick "Desktop pet" when installing and the app is a pure AI chat app. You can add the pet later by running the installer again.

A small character lives in the corner of your desktop and changes what it's doing with your AI: working while the AI is thinking or using tools, happy when it's done, asleep when nobody's around.

<div align="center">
<img src="packs/goku/preview/working.webp" width="200" alt="Working"> <img src="packs/goku/preview/happy.webp" width="200" alt="Happy"> <img src="packs/goku/preview/sleeping.webp" width="200" alt="Asleep">
</div>

| Action | Result |
|---|---|
| Left-click the character | Opens Quick Ask (pet only: says a line) |
| Drag | Moves it (with "snap right" on, it returns to the right edge) |
| Right-click, or click the tray icon | Opens the menu |

| Working | Happy | Asleep | Waiting | Idle |
|:---:|:---:|:---:|:---:|:---:|
| <img src="packs/goku/preview/working.webp" width="130"> | <img src="packs/goku/preview/happy.webp" width="130"> | <img src="packs/goku/preview/sleeping.webp" width="130"> | <img src="packs/goku/preview/waiting.webp" width="130"> | <img src="packs/goku/preview/idle.webp" width="130"> |
| The AI is running | Normal, or just finished | No AI for 30 min, or no input for 15 min | The AI is waiting for you | Set by hand |

These are defaults; change them under "When to show", or add your own states. The bundled character is **Goku** (`packs/goku/`); the app itself isn't tied to any character.

**Connect your AI tools** in Settings → AI connections. The pet reacts to Claude Code, GitHub Copilot and Google Antigravity, including chats in the Kumohane AI window.

| Tool | Where the notification is added | Notes |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | |
| GitHub Copilot | `~/.copilot/hooks/kintoun.json` | Copilot CLI |
| Google Antigravity | `~/.gemini/config/hooks.json` | App, IDE and CLI; no "waiting for you" event |

Only a single word such as "thinking" or "done" is recorded. **Your conversations are never read.** Existing settings are kept and backed up before any change. Turning it off removes the notifications (turn it off before deleting the macOS app; the Windows uninstaller does it for you).

**Use your own character**: replace one state, or import a whole set from a folder or ZIP in Settings → Character & states. Animated WebP, APNG, GIF or still PNG with a transparent background; square, 256–1024 px; 1–8 s. The import window includes steps, prompts and sample files for making animations with AI.

### In the chat window

Turn on Settings → Chat pet and the character sits in a corner of the chat window and follows the AI: working, waiting for you, done. It keeps its own spot, so it never covers the chat or the input box, and it's hidden on new chats.

<div align="center">
<img src="docs/screenshots/chat-pet.png" width="860" alt="The character in the corner of the chat window">
</div>

### Screenshots of the pet

| Character & states | Appearance & position |
|:---:|:---:|
| <img src="docs/screenshots/pet-characters.png" width="420" alt="Character & states"> | <img src="docs/screenshots/pet-position.png" width="420" alt="Appearance & position"> |
| **When to show** | **Lines** |
| <img src="docs/screenshots/pet-when.png" width="420" alt="When to show"> | <img src="docs/screenshots/pet-lines.png" width="420" alt="Lines"> |
| **AI connections** | **Chat pet** |
| <img src="docs/screenshots/settings-ai-connections.png" width="420" alt="AI connections"> | <img src="docs/screenshots/settings-chat-pet.png" width="420" alt="Chat pet"> |

| Happy | Working |
|:---:|:---:|
| <img src="docs/screenshots/pet-happy.png" width="300" alt="Happy"> | <img src="docs/screenshots/pet-working.png" width="300" alt="Working"> |

*Speech bubbles show lines you can edit (above: Japanese with an English line under it). The bundled character's lines are Japanese with a translation in your interface language (Japanese only when the interface is Japanese).*

<a name="upgrading"></a>

# Upgrading from 筋斗雲 / Kintoun

Kumohane AI used to be called **筋斗雲 (Kintoun)**. Install the new version over it:

* The old app is removed automatically (Windows uninstalls it; the Mac pkg deletes `筋斗雲.app`).
* Your settings, chats, characters and lines move to the new folder the first time you open it.
* "Start at login" is carried over.
* Old download links and the old repository URL redirect here.

<a name="building"></a>

# Building from source

You need [Rust](https://rustup.rs) 1.92+ and [Flutter](https://docs.flutter.dev/get-started/install) 3.50:

```bash
git clone https://github.com/Timmy5818/kumohane-ai.git
cd kumohane-ai
(cd app && flutter build macos --release)   # on Windows: flutter build windows --release
cargo run --release
```

Release installers are built in the cloud by `.github/workflows/build.yml`: the Windows `.exe` (NSIS), `.msi` (WiX 5) and portable zip, and the Mac `.dmg` and `.pkg` files. To make a pkg on your own Mac: `tools/setup-mac.sh` (first time), then `tools/package.sh`.

<details>
<summary><b>Project layout</b></summary>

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

The logo is drawn by `tools/make_logo.swift`; `tools/make_icon.py` makes every icon size from it. If you work on the code with Claude Code, it reads the [developer guide](.claude/skills/kintoun-dev/SKILL.md) automatically.
</details>

<a name="faq"></a>

# FAQ

**The chat says Claude Code isn't found.** Check in a terminal that `claude` works and you're signed in. Settings → AI sources also shows the status and has a Sign in button.

**Where are settings and chats stored?** Windows: `%APPDATA%\KumohaneAI`. macOS: `~/Library/Application Support/KumohaneAI`. Each tool's own history (for example `~/.claude`) stays where it is; Kumohane AI only reads it.

**I want to add the desktop pet later.** Run the same version's installer again and tick "Desktop pet" (`.msi`: Settings → Apps → Modify). Your chats and settings stay.

**How do I uninstall?** Windows: Settings → Apps → Uninstall. macOS: Settings → About → **Uninstall…**. You choose whether to keep your chats and settings.

**The pet disappeared.** Tray icon → Back to bottom right. If you still can't see it, set the layer to "Always on top".

<a name="license"></a>

# License

The code (`src/`, `app/`, `tools/`, `packaging/`) and the app icon (`assets/`) are **MIT**: [LICENSE](LICENSE).

The character animations in `packs/goku/` are an **unofficial, non-commercial fan work** and are **not covered by the MIT license**. Dragon Ball and Son Goku belong to their rights holders, and this project has no connection with Akira Toriyama, Bird Studio, Shueisha or Toei Animation. The animations were generated with AI and are kept separate from the app. See [NOTICE.md](NOTICE.md). Rights holders with concerns, please [open an issue](https://github.com/Timmy5818/kumohane-ai/issues).

Open-source software used: [docs/THIRD_PARTY.md](docs/THIRD_PARTY.md). Roadmap: [docs/PLAN.md](docs/PLAN.md).
