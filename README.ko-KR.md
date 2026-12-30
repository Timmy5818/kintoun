<div align="center">

<img src="docs/logo.png" width="128" alt="Kumohane AI">

# Kumohane AI

**모든 AI 도구를 Siri AI 스타일의 창 하나로.**<br>
Claude Code, GitHub Copilot, Google Antigravity, SSH로 연결한 서버의 AI 도구, 그리고 OpenAI 호환 API까지 모두 Windows와 macOS용 네이티브 앱 하나에서 사용하세요.

<p>
  <a href="https://github.com/Timmy5818/kumohane-ai/releases/latest"><img alt="최신 릴리스" src="https://img.shields.io/github/v/release/Timmy5818/kumohane-ai?label=DOWNLOAD&logo=github&style=for-the-badge"></a>
  <img alt="플랫폼" src="https://img.shields.io/badge/Windows%20%7C%20macOS-x64%20%26%20Apple%20silicon-0A84FF?style=for-the-badge">
  <img alt="언어" src="https://img.shields.io/badge/UI-21%20languages-BF5AF2?style=for-the-badge">
</p>

<p>
이 README는 다음 언어로도 읽을 수 있습니다:
<a href="./README.md">🇺🇸 English</a> ·
<a href="./README.zh-TW.md">🇹🇼 繁體中文</a> ·
<a href="./README.zh-CN.md">🇨🇳 简体中文</a> ·
<a href="./README.ja-JP.md">🇯🇵 日本語</a> ·
<a href="./README.es-ES.md">🇪🇸 Español</a> ·
<a href="./README.fr-FR.md">🇫🇷 Français</a> ·
<a href="./README.de-DE.md">🇩🇪 Deutsch</a> ·
<a href="./README.pt-BR.md">🇧🇷 Português</a> ·
<a href="./README.ru-RU.md">🇷🇺 Русский</a>
</p>

<img src="docs/screenshots/ko/chat.png" width="860" alt="Kumohane AI 채팅 창">

</div>

---

**Kumohane AI**(雲羽, *"구름 깃털"*)는 이미 사용 중인 AI 도구에 연결해 하나의 깔끔한 인터페이스로 모아 주는 데스크톱 앱입니다. 인터페이스는 **Siri AI의 모양과 느낌을 본떠** 만들었습니다. 반투명한 Liquid Glass 창, 어디서나 열리는 빠른 질문 막대, 그리고 macOS 기본 컨트롤을 갖추고 있습니다.

AI 도구를 대체하지도, 새 계정을 요구하지도 않습니다. 이미 설치된 `claude`, `copilot`, `agy` 명령줄 도구를 이 컴퓨터 또는 **SSH로 연결한 원격 컴퓨터**에서 실행하고, 터미널에서 시작한 대화까지 포함해 모든 대화를 보여 줍니다.

* 💬 **모든 AI를 사이드바 하나에**: Claude Code, GitHub Copilot, Google Antigravity, SSH 서버, OpenAI 호환 URL
* 🌐 **SSH 원격**: 터미널을 열지 않고도 VPS에서 실행 중인 Claude Code와 채팅
* ⚡ **빠른 질문**: 메뉴 막대, 단축키 또는 데스크톱 펫에서 여는 Siri 스타일의 떠 있는 입력 막대
* 🧠 **데스크톱 AI 앱의 모든 기능**: 스트리밍 응답, Markdown, 표, 코드 복사, 이미지와 파일, 슬래시 명령, 모델 및 사고 수준 전환, 권한 카드
* 🗂️ **대화 관리**: 프로젝트별 그룹, 고정, 이름 변경, 삭제, 검색, 새 창에서 열기, 채팅 내 검색
* 🌿 **Git 패널**: 변경 사항, diff, 커밋, 브랜치, pull 및 push
* 🎨 **나만의 스타일로**: 12가지 색 구성표, 글꼴과 줄 간격, 배경 이미지, 완전한 Liquid Glass 또는 반투명 유리
* 🐾 **선택 사항인 데스크톱 펫**: AI가 하는 일에 반응하며, 설치할 때 빼 둘 수 있습니다
* 🪶 **가벼움**: 내장 브라우저 없이 Rust와 Flutter로 제작

> [!NOTE]
> Kumohane AI는 독립 프로젝트입니다. **Apple과 아무런 관련이 없으며**, "Siri AI"는 시각적 스타일을 설명하기 위해서만 언급합니다. Anthropic, GitHub, Google, OpenAI와도 관련이 없습니다. 각 이름과 로고는 해당 소유자의 것입니다.

# 목차 <!-- omit in toc -->

- [다운로드](#download)
- [채팅 창](#chat-window)
- [지원하는 AI 도구](#supported-ai-tools)
- [SSH 원격: 서버의 AI와 채팅하기](#ssh-remote)
- [빠른 질문](#quick-ask)
- [설정](#settings)
- [데스크톱 펫(선택 사항)](#desktop-pet)
- [筋斗雲 / Kintoun에서 업그레이드](#upgrading)
- [소스에서 빌드하기](#building)
- [자주 묻는 질문](#faq)
- [라이선스](#license)

<a name="download"></a>

# 다운로드

최신 버전: **3.0.2** · [모든 릴리스](https://github.com/Timmy5818/kumohane-ai/releases)

| 사용 중인 컴퓨터 | 파일 |
|---|---|
| Windows 10 / 11 (64비트) | **[KumohaneAI-3.0.2-Windows-x64-Setup.exe](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Setup.exe)** (설치 프로그램) |
| Windows, MSI로 배포 | **[KumohaneAI-3.0.2-Windows-x64.msi](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64.msi)** |
| Windows, 설치 없이 사용 | **[KumohaneAI-3.0.2-Windows-x64-Portable.zip](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Portable.zip)** |
| Apple silicon Mac (M1 이상) | **[KumohaneAI-3.0.2-macOS-AppleSilicon.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.pkg)**<br>[KumohaneAI-3.0.2-macOS-AppleSilicon.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.dmg) |
| Intel Mac | **[KumohaneAI-3.0.2-macOS-Intel.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.pkg)**<br>[KumohaneAI-3.0.2-macOS-Intel.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.dmg) |

macOS 11 이상이 필요합니다. 어떤 Mac인지 모르겠다면 Apple 메뉴 → 이 Mac에 관하여 → "칩" 또는 "프로세서"를 확인하세요. Windows에서는 `.exe`와 `.msi` 중 하나만 사용하세요. 둘 다 같은 위치에 설치됩니다.

### 설치할 항목 선택

설치 프로그램에서 **AI 채팅 창**, **데스크톱 펫** 또는 둘 다를 고를 수 있습니다. 나중에 어느 쪽이든 추가하거나 제거할 수 있습니다.

| 설치 프로그램 | 선택 방법 | 나중에 변경하려면 |
|---|---|---|
| `.exe` | 언어를 고른 다음 원하는 기능을 선택 | 설치 프로그램을 다시 실행 |
| `.msi` | "Custom Setup": 원하지 않는 항목을 "Entire feature will be unavailable"로 설정(영어만 지원) | 설정 → 앱 → Kumohane AI → 수정 |
| `.pkg` | 그림이 있는 페이지에서 원하는 기능을 선택 | pkg를 다시 실행 |
| `.dmg` | 모두 설치: 앱을 응용 프로그램으로 드래그 | pkg를 실행 |

채팅 창만 설치하면 메뉴나 설정에 펫 관련 항목이 전혀 나타나지 않습니다. 설정 사이드바에는 다운로드 페이지로 연결되는 "데스크톱 펫 설치" 항목 하나만 남습니다.

<details>
<summary><b>여러 대의 Windows 컴퓨터에 설치하기</b></summary>

```bat
start /wait KumohaneAI-3.0.2-Windows-x64-Setup.exe /S /PET=0 /UILANG=ko
msiexec /i KumohaneAI-3.0.2-Windows-x64.msi /qn ADDLOCAL=Core,Chat
```

창이 표시되지 않습니다. `/PET=0`은 데스크톱 펫을, `/CHAT=0`은 채팅 창을 제외하며, `/UILANG=`은 처음 실행할 때의 언어를 정합니다. 종료 코드 0이면 성공입니다. 명령을 실행한 사용자에게 설치됩니다.
</details>

### 처음 실행할 때 나타나는 경고

이 앱은 유료 개발자 인증서로 서명되지 않았기 때문에 처음 실행할 때 시스템이 경고를 표시합니다.

<details>
<summary><b>Windows: "Windows의 PC 보호"</b></summary>

**추가 정보** → **실행**을 클릭하세요. 현재 사용자에게만 설치되며 관리자 권한이 필요하지 않습니다.
</details>

<details>
<summary><b>macOS: "열 수 없습니다" 또는 "확인되지 않은 개발자"</b></summary>

1. pkg를 오른쪽 클릭 → **열기** → 다시 **열기**를 클릭합니다.
2. 그래도 차단된다면 시스템 설정 → 개인정보 보호 및 보안에서 아래로 스크롤해 설치 프로그램을 찾고 **그래도 열기**를 클릭합니다.

설치한 앱이 열리지 않으면 터미널에서 다음을 실행하세요:

```bash
xattr -dr com.apple.quarantine "/Applications/Kumohane AI.app"
```
</details>

<details>
<summary><b>다운로드 파일 검증</b></summary>

모든 릴리스에는 클라우드 빌드에서 생성한 `SHA256SUMS.txt`가 포함되어 있습니다. 파일이 GitHub에 있는 이 소스 코드로 실제로 빌드되었고 이후에 바뀌지 않았는지 확인하려면 [GitHub CLI](https://cli.github.com)를 설치하고 다음을 실행하세요:

```bash
gh attestation verify KumohaneAI-3.0.2-Windows-x64-Setup.exe --repo Timmy5818/kumohane-ai
```
</details>

<a name="chat-window"></a>

# 채팅 창

<img src="docs/screenshots/ko/chat-dark.png" width="860" alt="다크 모드의 채팅 창">

| 여는 방법 | 결과 |
|---|---|
| 앱 아이콘 클릭, 또는 실행 중에 앱을 다시 열기 | 채팅 창이 열립니다 |
| 전역 단축키 **⌥Space** (Windows: **Alt+Space**) | 어떤 앱에서든 채팅 창을 불러옵니다. 키는 변경할 수 있습니다 |
| 메뉴 막대(작업 표시줄)의 Kumohane AI 아이콘을 왼쪽 클릭 | 화면 가운데에 **빠른 질문**이 열립니다 |
| 데스크톱 펫 클릭 | 캐릭터 위에 **빠른 질문**이 열립니다 |

* **입력**: 펼칠 수 있는 여러 줄 입력, 이미지와 파일(＋ 버튼, 드래그 앤 드롭, 붙여넣기), 슬래시 명령(↑↓로 선택), 음성 입력
* **응답**: 스트리밍 텍스트, Markdown, 표, 복사 버튼이 있는 구문 강조 코드, AI가 사용 중인 도구, 중지 버튼. 모든 응답은 Markdown으로 **복사**, **다시 생성**, **소리 내어 읽기**를 할 수 있으며, 내 메시지를 **편집**해 다시 보낼 수 있습니다
* **권한**: AI가 파일을 편집하거나 명령을 실행하려 할 때 카드가 나타나 **허용**, **거부**, **이 채팅에서 허용** 중에서 고르게 합니다. Claude Code 자체의 권한 설정을 따르도록 할 수도 있습니다
* **대화**: 프로젝트별 그룹, 고정한 채팅은 맨 위, 이름 변경, 삭제(확인 후), 검색, 새 창에서 열기, 채팅 내 검색. 채팅은 최신 메시지 위치에서 열리고, 위로 스크롤하면 이전 메시지를 불러옵니다
* **상태 표시줄**(입력란 위): 사용 중인 컨텍스트 양, 프로젝트 폴더, 현재 모델, 이번 턴에 걸린 시간
* **프로젝트 폴더**: 새 채팅은 마지막으로 쓴 폴더를 사용하고, 최근 다섯 개 폴더를 기억합니다
* **Git 패널**: 변경된 파일, 스테이징, diff, 커밋, 브랜치, pull 및 push(로컬 폴더)

<img src="docs/screenshots/ko/new-chat.png" width="860" alt="새 채팅 시작: AI와 프로젝트 폴더 선택">

<a name="supported-ai-tools"></a>

# 지원하는 AI 도구

**설정 → AI 소스**에서 소스를 추가하고, 이름을 바꾸고, 아이콘을 변경할 수 있습니다. 사이드바는 채팅을 소스별로 묶어 보여 줍니다. 실행 중인 채팅 옆에는 터미널에서 실행 중인 것까지 포함해 로딩 표시가 나타납니다. 채팅을 더블 클릭하면 새 창에서 열립니다.

| 소스 | 필요한 것 | 이전 채팅 | 참고 |
|---|---|:---:|---|
| Claude Code | `claude` 명령 설치 | ✅ | 모델, 사고 수준, 권한 모드 전환 |
| GitHub Copilot | Copilot CLI 설치 및 로그인 | ✅ | |
| Google Antigravity | `agy` 설치 및 로그인 | ✅ | |
| **SSH 원격** | 호스트 이름과 사용자(기존 SSH 설정 사용) | ✅ | Claude Code 등의 도구를 **원격 컴퓨터에서** 실행([자세히](#ssh-remote)) |
| AI URL | OpenAI 호환 URL과 API 키 | Kumohane AI에서 시작한 채팅 | 자체 호스팅 모델(Ollama, LM Studio…) 또는 기타 서비스 |
| 기타 명령 | [ACP](https://agentclientprotocol.com)를 지원하는 모든 명령줄 도구 | 도구에 따라 다름 | |

* **예전 채팅도 표시됩니다.** 터미널에서 나눈 대화가 목록에 나타나며, 열어서 하던 곳부터 이어갈 수 있습니다. Copilot과 Antigravity 채팅은 각 도구에서 직접 읽어 옵니다. 새 채팅이 보이지 않으면 소스를 오른쪽 클릭 → **새로 고침**을 선택하세요.
* **이름 변경이 동기화됩니다.** Kumohane AI에서 채팅 이름을 바꾸면 Claude Code(SSH 원격 포함), Copilot, Antigravity에서도 바뀌며, 해당 도구에서 `/rename`을 쓰면 몇 초 안에 여기에도 반영됩니다.
* **삭제**하면 Antigravity와 Copilot 기록은 휴지통으로 이동합니다.
* 각 도구의 **로그인, 로그아웃, 설치**는 설정 → AI 소스에서 할 수 있습니다. 실제 터미널 창이 열려 도구 자체의 로그인 절차를 거치므로 Kumohane AI는 비밀번호를 절대 볼 수 없습니다.
* **API 키**는 설정 파일이 아닌 시스템 키체인(Windows 자격 증명 관리자)에 저장됩니다.

<a name="ssh-remote"></a>

# SSH 원격: 서버의 AI와 채팅하기

VPS나 개발 서버에서 Claude Code를 실행하고 있다면 데스크톱에서 바로 채팅할 수 있습니다. 느린 터미널 세션이나 서버의 웹 UI가 필요하지 않습니다.

<img src="docs/screenshots/ko/settings-ai-sources.png" width="720" alt="SSH 원격이 추가된 AI 소스">

**설정 방법**

1. 먼저 터미널에서 연결할 수 있는지 확인하세요. 예: `ssh dev@my-vps`. 키 기반 로그인을 권장합니다. Kumohane AI는 평소 쓰는 SSH 설정(`~/.ssh/config`, 키, 에이전트)을 사용하며 비밀번호를 묻거나 저장하지 않습니다.
2. 서버에 AI 도구(예: `claude`)를 설치하고 한 번 로그인합니다.
3. Kumohane AI에서 **설정 → AI 소스 → 추가 → SSH 원격**을 엽니다. 호스트(`user@host` 또는 SSH 설정의 `Host` 별칭)를 입력합니다. **점프 호스트**가 필요하면 해당 필드도 채웁니다.
4. 서버가 자체 채팅 목록과 함께 사이드바에 나타납니다. 새 채팅에서는 **서버에 있는** 프로젝트 폴더를 고를 수 있습니다.

**할 수 있는 것**

* AI는 **서버에서** 실행되고 **서버의** 파일을 편집합니다. 직접 SSH로 접속해 `claude`를 실행한 것과 같습니다.
* 그 서버에서 나눈 예전 채팅이 목록에 나타나며, 이름을 바꾸고 이어서 대화할 수 있습니다.
* 권한 카드, 모델 전환, 첨부 파일, 빠른 질문 모두 로컬 도구와 똑같이 작동합니다.
* 서버에 있는 도구의 로그인은 설정 → AI 소스에서 시작할 수 있으며, SSH 세션이 연결된 터미널이 자동으로 열립니다.
* 연결에 실패하면 소스에 SSH 오류가 표시되어 무엇을 고쳐야 할지 알 수 있습니다.

<a name="quick-ask"></a>

# 빠른 질문

<img src="docs/screenshots/ko/quick-ask.png" width="520" alt="빠른 질문">

메뉴 막대(작업 표시줄) 아이콘이나 데스크톱 펫을 클릭하면 Siri 스타일의 반투명 입력 막대가 나타납니다:

* 긴 질문은 자동으로 줄바꿈되어 최대 다섯 줄까지 늘어나고, 그 이상은 상자 안에서 스크롤됩니다
* 상자 아래 줄에 질문이 어떤 AI의 어떤 채팅으로 가는지 표시됩니다. 설정에서 특정 대화 하나로 고정하거나, 매번 정해 둔 AI와 프로젝트 폴더로 새 채팅을 시작하도록 할 수 있습니다
* 이미지나 파일을 첨부할 수 있습니다. "붙여넣기"는 클립보드에 이미지나 파일이 있을 때만 나타납니다
* 답변이 도착하면 패널이 화면 위쪽 가운데로 이동합니다. 펼치기 버튼을 클릭하면 전체 채팅 창에서 이어갈 수 있습니다
* 바깥을 클릭하면 닫히지만, AI가 아직 생각 중일 때는 닫히지 않습니다. AI가 권한을 요청하면 다시 나타납니다

<a name="settings"></a>

# 설정

모든 설정은 사이드바 하나에 있습니다. 맨 위에 **일반**, 그 아래 **채팅**과 **데스크톱 펫** 섹션, 마지막에 **정보**가 있습니다.

| 일반 | 모양 |
|:---:|:---:|
| <img src="docs/screenshots/ko/settings-general.png" width="420" alt="일반"> | <img src="docs/screenshots/ko/settings-appearance.png" width="420" alt="모양"> |
| 로그인 시 시작, 로그인 시 채팅 열기, 인터페이스 크기, 유리 효과, 언어, 모든 설정 내보내기 및 가져오기 | 모든 창에 공통으로 적용되는 12가지 색 구성표, 채팅 너비, 글꼴, 줄 간격, 배경 이미지 |
| **모델 및 권한** | **빠른 질문** |
| <img src="docs/screenshots/ko/settings-model.png" width="420" alt="모델 및 권한"> | <img src="docs/screenshots/ko/settings-quick-ask.png" width="420" alt="빠른 질문 설정"> |
| 기본 모델, 사고 수준, 권한 모드 | 질문을 보낼 곳, 패널이 나타나는 위치, 애니메이션 |
| **단축키 및 음성** | **채팅 백업** |
| <img src="docs/screenshots/ko/settings-shortcuts.png" width="420" alt="단축키 및 음성"> | <img src="docs/screenshots/ko/settings-backup.png" width="420" alt="채팅 백업"> |
| 채팅을 여는 단축키, Enter 또는 ⌘Enter로 보내기, 음성 입력 언어 | 모든 채팅 설정 내보내기 및 가져오기, **API 키 포함 선택 가능**(그 파일은 안전하게 보관하세요) |

**유리 효과**: *완전한 Liquid Glass*는 Siri AI처럼 뒤에 있는 것을 굴절시킵니다. *반투명 유리*는 흐리게만 처리하며 메모리를 덜 씁니다. macOS에서는 시스템 기본의 불투명한 컨트롤로 바뀝니다. 변경할 때는 창을 다시 열기 전에 확인을 요청하므로 진행 중인 답변이 끊기지 않습니다.

macOS에서는 스위치, 메뉴, 팝업이 시스템 자체 컨트롤입니다. Windows에서는 같은 레이아웃을 앱이 직접 그리며, 새 메모장과 파일 탐색기 스타일의 제목 표시줄을 사용합니다:

<img src="docs/screenshots/ko/windows-settings.png" width="640" alt="Windows의 설정">

**언어**: English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский, Tiếng Việt, Bahasa Indonesia, Bahasa Melayu, Filipino, ไทย, ខ្មែរ, မြန်မာ, हिन्दी, বাংলা, العربية, اردو.

<a name="desktop-pet"></a>

# 데스크톱 펫(선택 사항)

> [!TIP]
> 데스크톱 펫은 **선택 구성 요소**입니다. 설치할 때 "데스크톱 펫"을 선택 해제하면 순수한 AI 채팅 앱이 됩니다. 나중에 설치 프로그램을 다시 실행해 펫을 추가할 수 있습니다.

작은 캐릭터가 데스크톱 구석에 살면서 AI의 상태에 따라 하는 일을 바꿉니다. AI가 생각하거나 도구를 쓰는 동안에는 일하고, 끝나면 기뻐하고, 아무도 없으면 잠을 잡니다.

<div align="center">
<img src="packs/goku/preview/working.webp" width="200" alt="작업 중"> <img src="packs/goku/preview/happy.webp" width="200" alt="기쁨"> <img src="packs/goku/preview/sleeping.webp" width="200" alt="수면 중">
</div>

| 동작 | 결과 |
|---|---|
| 캐릭터를 왼쪽 클릭 | 빠른 질문이 열립니다(펫만 설치한 경우: 대사를 말합니다) |
| 드래그 | 위치를 옮깁니다("오른쪽에 붙이기"를 켜면 오른쪽 가장자리로 돌아갑니다) |
| 오른쪽 클릭 또는 트레이 아이콘 클릭 | 메뉴가 열립니다 |

| 작업 중 | 기쁨 | 수면 중 | 대기 중 | 유휴 |
|:---:|:---:|:---:|:---:|:---:|
| <img src="packs/goku/preview/working.webp" width="130"> | <img src="packs/goku/preview/happy.webp" width="130"> | <img src="packs/goku/preview/sleeping.webp" width="130"> | <img src="packs/goku/preview/waiting.webp" width="130"> | <img src="packs/goku/preview/idle.webp" width="130"> |
| AI가 실행 중 | 평상시, 또는 방금 끝남 | 30분간 AI 없음, 또는 15분간 입력 없음 | AI가 사용자를 기다리는 중 | 직접 설정 |

이는 기본값이며, "표시 조건"에서 바꾸거나 상태를 직접 추가할 수 있습니다. 기본 포함된 캐릭터는 **손오공**(`packs/goku/`)이지만, 앱 자체는 특정 캐릭터에 묶여 있지 않습니다.

설정 → AI 연결에서 **AI 도구를 연결하세요**. 펫은 Kumohane AI 창의 채팅을 포함해 Claude Code, GitHub Copilot, Google Antigravity에 반응합니다.

| 도구 | 알림이 추가되는 위치 | 참고 |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | |
| GitHub Copilot | `~/.copilot/hooks/kintoun.json` | Copilot CLI |
| Google Antigravity | `~/.gemini/config/hooks.json` | 앱, IDE, CLI. "사용자 대기 중" 이벤트 없음 |

"생각 중"이나 "완료" 같은 단어 하나만 기록됩니다. **대화 내용은 절대 읽지 않습니다.** 기존 설정은 그대로 유지되며, 변경하기 전에 백업됩니다. 기능을 끄면 알림이 제거됩니다(macOS 앱을 삭제하기 전에 꺼 주세요. Windows 제거 프로그램은 자동으로 처리합니다).

**나만의 캐릭터 사용하기**: 설정 → 캐릭터 및 상태에서 상태 하나를 교체하거나, 폴더나 ZIP에서 전체 세트를 가져올 수 있습니다. 투명 배경의 애니메이션 WebP, APNG, GIF 또는 정지 PNG, 정사각형, 256–1024 px, 1–8초. 가져오기 창에는 AI로 애니메이션을 만드는 절차, 프롬프트, 샘플 파일이 포함되어 있습니다.

### 채팅 창 안에서

설정 → 채팅 펫을 켜면 캐릭터가 채팅 창 모서리에 앉아 AI에 맞춰 바뀝니다: 작업 중, 답을 기다리는 중, 완료. 자기 자리가 따로 있어서 대화나 입력창을 가리지 않고, 새 채팅 화면에서는 보이지 않습니다.

<div align="center">
<img src="docs/screenshots/ko/chat-pet.png" width="860" alt="채팅 창 모서리의 캐릭터">
</div>

### 펫 스크린샷

| 캐릭터 및 상태 | 모양 및 위치 |
|:---:|:---:|
| <img src="docs/screenshots/ko/pet-characters.png" width="420" alt="캐릭터 및 상태"> | <img src="docs/screenshots/ko/pet-position.png" width="420" alt="모양 및 위치"> |
| **표시 조건** | **대사** |
| <img src="docs/screenshots/ko/pet-when.png" width="420" alt="표시 조건"> | <img src="docs/screenshots/ko/pet-lines.png" width="420" alt="대사"> |
| **AI 연동** | **채팅 펫** |
| <img src="docs/screenshots/ko/settings-ai-connections.png" width="420" alt="AI 연동"> | <img src="docs/screenshots/ko/settings-chat-pet.png" width="420" alt="채팅 펫"> |

| 기쁨 | 작업 중 |
|:---:|:---:|
| <img src="docs/screenshots/ko/pet-happy.png" width="300" alt="기쁨"> | <img src="docs/screenshots/ko/pet-working.png" width="300" alt="작업 중"> |

*말풍선에는 직접 편집할 수 있는 대사가 나옵니다(위 그림은 일본어와 한국어). 기본 캐릭터의 대사는 일본어이고, 아래에 화면 언어 번역이 붙습니다(화면이 일본어면 일본어만).*

<a name="upgrading"></a>

# 筋斗雲 / Kintoun에서 업그레이드

Kumohane AI의 이전 이름은 **筋斗雲 (Kintoun)** 이었습니다. 기존 버전 위에 새 버전을 설치하세요:

* 이전 앱은 자동으로 제거됩니다(Windows는 제거 프로그램을 실행하고, Mac pkg는 `筋斗雲.app`을 삭제합니다).
* 설정, 채팅, 캐릭터, 대사는 처음 실행할 때 새 폴더로 옮겨집니다.
* "로그인 시 시작" 설정도 그대로 이어집니다.
* 예전 다운로드 링크와 예전 저장소 URL은 이곳으로 리디렉션됩니다.

<a name="building"></a>

# 소스에서 빌드하기

[Rust](https://rustup.rs) 1.92 이상과 [Flutter](https://docs.flutter.dev/get-started/install) 3.50이 필요합니다:

```bash
git clone https://github.com/Timmy5818/kumohane-ai.git
cd kumohane-ai
(cd app && flutter build macos --release)   # on Windows: flutter build windows --release
cargo run --release
```

릴리스 설치 프로그램은 `.github/workflows/build.yml`을 통해 클라우드에서 빌드됩니다. Windows용 `.exe`(NSIS), `.msi`(WiX 5), 포터블 zip, 그리고 Mac용 `.dmg`와 `.pkg` 파일입니다. 내 Mac에서 pkg를 만들려면 `tools/setup-mac.sh`(최초 1회)를 실행한 다음 `tools/package.sh`를 실행하세요.

<details>
<summary><b>프로젝트 구조</b></summary>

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

로고는 `tools/make_logo.swift`로 그리며, `tools/make_icon.py`가 이를 바탕으로 모든 크기의 아이콘을 만듭니다. Claude Code로 코드를 작업하면 [개발자 가이드](.claude/skills/kintoun-dev/SKILL.md)를 자동으로 읽습니다.
</details>

<a name="faq"></a>

# 자주 묻는 질문

**채팅에서 Claude Code를 찾을 수 없다고 나옵니다.** 터미널에서 `claude`가 작동하는지, 로그인되어 있는지 확인하세요. 설정 → AI 소스에서도 상태를 볼 수 있고 로그인 버튼이 있습니다.

**설정과 채팅은 어디에 저장되나요?** Windows: `%APPDATA%\KumohaneAI`. macOS: `~/Library/Application Support/KumohaneAI`. 각 도구 자체의 기록(예: `~/.claude`)은 원래 위치에 그대로 있으며, Kumohane AI는 읽기만 합니다.

**데스크톱 펫을 나중에 추가하고 싶어요.** 같은 버전의 설치 프로그램을 다시 실행하고 "데스크톱 펫"을 선택하세요(`.msi`: 설정 → 앱 → 수정). 채팅과 설정은 그대로 유지됩니다.

**어떻게 제거하나요?** Windows: 설정 → 앱 → 제거. macOS: 설정 → 정보 → **제거…**. 채팅과 설정을 남길지 선택할 수 있습니다.

**펫이 사라졌어요.** 트레이 아이콘 → 오른쪽 아래로 되돌리기. 그래도 보이지 않으면 레이어를 "항상 위"로 설정하세요.

<a name="license"></a>

# 라이선스

코드(`src/`, `app/`, `tools/`, `packaging/`)와 앱 아이콘(`assets/`)은 **MIT** 라이선스입니다: [LICENSE](LICENSE).

`packs/goku/`의 캐릭터 애니메이션은 **비공식, 비상업적 팬 창작물**이며 **MIT 라이선스가 적용되지 않습니다**. 드래곤볼과 손오공은 각 권리자의 소유이며, 이 프로젝트는 토리야마 아키라, 버드 스튜디오, 슈에이샤, 토에이 애니메이션과 아무런 관련이 없습니다. 애니메이션은 AI로 생성되었으며 앱과 분리되어 있습니다. [NOTICE.md](NOTICE.md)를 참고하세요. 우려 사항이 있는 권리자께서는 [이슈를 열어](https://github.com/Timmy5818/kumohane-ai/issues) 주세요.

사용한 오픈 소스 소프트웨어: [docs/THIRD_PARTY.md](docs/THIRD_PARTY.md). 로드맵: [docs/PLAN.md](docs/PLAN.md).
