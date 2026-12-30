<div align="center">

<img src="docs/logo.png" width="128" alt="Kumohane AI">

# Kumohane AI

**Ein Fenster im Stil von Siri AI für all deine KI-Tools.**<br>
Claude Code, GitHub Copilot, Google Antigravity, KI-Tools auf deinen Servern über SSH und jede OpenAI-kompatible API – in einer nativen App für Windows und macOS.

<p>
  <a href="https://github.com/Timmy5818/kumohane-ai/releases/latest"><img alt="Neueste Version" src="https://img.shields.io/github/v/release/Timmy5818/kumohane-ai?label=DOWNLOAD&logo=github&style=for-the-badge"></a>
  <img alt="Plattformen" src="https://img.shields.io/badge/Windows%20%7C%20macOS-x64%20%26%20Apple%20silicon-0A84FF?style=for-the-badge">
  <img alt="Sprachen" src="https://img.shields.io/badge/UI-21%20languages-BF5AF2?style=for-the-badge">
</p>

<p>
Diese README gibt es auch auf:
<a href="./README.md">🇺🇸 English</a> ·
<a href="./README.zh-TW.md">🇹🇼 繁體中文</a> ·
<a href="./README.zh-CN.md">🇨🇳 简体中文</a> ·
<a href="./README.ja-JP.md">🇯🇵 日本語</a> ·
<a href="./README.ko-KR.md">🇰🇷 한국어</a> ·
<a href="./README.es-ES.md">🇪🇸 Español</a> ·
<a href="./README.fr-FR.md">🇫🇷 Français</a> ·
<a href="./README.pt-BR.md">🇧🇷 Português</a> ·
<a href="./README.ru-RU.md">🇷🇺 Русский</a>
</p>

<img src="docs/screenshots/de/chat.png" width="860" alt="Das Chatfenster von Kumohane AI">

</div>

---

**Kumohane AI** (雲羽, *„Wolkenfeder“*) ist eine Desktop-App, die sich mit den KI-Tools verbindet, die du bereits nutzt, und sie hinter einer einzigen, aufgeräumten Oberfläche **nach dem Vorbild von Siri AI** vereint: ein durchscheinendes Liquid Glass-Fenster, eine Schnellfrage-Leiste, die überall aufpoppt, und native macOS-Bedienelemente.

Sie ersetzt deine KI-Tools nicht und braucht kein neues Konto. Sie startet die Kommandozeilen-Tools `claude`, `copilot` und `agy`, die du bereits hast – auf diesem Computer oder **auf einem entfernten Rechner über SSH** – und zeigt die Unterhaltungen an, auch die, die du in einem Terminal begonnen hast.

* 💬 **Alle deine KIs in einer Seitenleiste**: Claude Code, GitHub Copilot, Google Antigravity, SSH-Server, OpenAI-kompatible URLs
* 🌐 **SSH-Remote**: Chatte mit Claude Code auf deinem VPS, ohne ein Terminal zu öffnen
* ⚡ **Schnellfrage**: eine schwebende Eingabeleiste im Siri-Stil, aufrufbar über die Menüleiste, ein Tastenkürzel oder das Desktop-Haustier
* 🧠 **Alles, was eine Desktop-KI-App kann**: gestreamte Antworten, Markdown, Tabellen, Code kopieren, Bilder und Dateien, Slash-Befehle, Modell- und Denkmodus-Umschaltung, Berechtigungskarten
* 🗂️ **Unterhaltungen verwalten**: nach Projekt gruppiert, anheften, umbenennen, löschen, suchen, in neuem Fenster öffnen, innerhalb eines Chats suchen
* 🌿 **Git-Bereich**: Änderungen, Diffs, Commit, Branches, Pull und Push
* 🎨 **Ganz nach deinem Geschmack**: 12 Farbschemata, Schriftarten und Zeilenabstand, Hintergrundbilder, volles Liquid Glass oder Milchglas
* 🐾 **Optionales Desktop-Haustier**, das darauf reagiert, was deine KI gerade tut; du kannst es bei der Installation weglassen
* 🪶 **Leichtgewichtig**: kein eingebetteter Browser; geschrieben in Rust und Flutter

> [!NOTE]
> Kumohane AI ist ein unabhängiges Projekt. Es steht **in keiner Verbindung zu Apple**; „Siri AI“ wird nur zur Beschreibung des visuellen Stils erwähnt. Es steht auch in keiner Verbindung zu Anthropic, GitHub, Google oder OpenAI. Deren Namen und Logos gehören ihren jeweiligen Inhabern.

# Inhalt <!-- omit in toc -->

- [Download](#download)
- [Chatfenster](#chat-window)
- [Unterstützte KI-Tools](#supported-ai-tools)
- [SSH-Remote: Mit der KI auf deinem Server chatten](#ssh-remote)
- [Schnellfrage](#quick-ask)
- [Einstellungen](#settings)
- [Desktop-Haustier (optional)](#desktop-pet)
- [Upgrade von 筋斗雲 / Kintoun](#upgrading)
- [Aus dem Quellcode bauen](#building)
- [FAQ](#faq)
- [Lizenz](#license)

<a name="download"></a>

# Download

Neueste Version: **3.0.2** · [Alle Versionen](https://github.com/Timmy5818/kumohane-ai/releases)

| Dein Computer | Datei |
|---|---|
| Windows 10 / 11 (64-Bit) | **[KumohaneAI-3.0.2-Windows-x64-Setup.exe](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Setup.exe)** (Installationsprogramm) |
| Windows, Verteilung per MSI | **[KumohaneAI-3.0.2-Windows-x64.msi](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64.msi)** |
| Windows, ohne Installation | **[KumohaneAI-3.0.2-Windows-x64-Portable.zip](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Portable.zip)** |
| Mac mit Apple Silicon (M1 und neuer) | **[KumohaneAI-3.0.2-macOS-AppleSilicon.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.pkg)**<br>[KumohaneAI-3.0.2-macOS-AppleSilicon.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.dmg) |
| Mac mit Intel | **[KumohaneAI-3.0.2-macOS-Intel.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.pkg)**<br>[KumohaneAI-3.0.2-macOS-Intel.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.dmg) |

Erfordert macOS 11 oder neuer. Du weißt nicht, welchen Mac du hast? Apple-Menü → Über diesen Mac → schau bei „Chip“ oder „Prozessor“ nach. Verwende unter Windows entweder die `.exe` oder die `.msi`, nicht beide: Sie installieren an denselben Ort.

### Auswählen, was installiert wird

Im Installationsprogramm kannst du **KI-Chatfenster**, **Desktop-Haustier** oder beides auswählen. Du kannst beides später hinzufügen oder entfernen.

| Installationsprogramm | So wählst du aus | Später ändern |
|---|---|---|
| `.exe` | Sprache wählen, dann ankreuzen, was du möchtest | Installationsprogramm erneut ausführen |
| `.msi` | „Custom Setup“: Setze den Teil, den du nicht möchtest, auf „Entire feature will be unavailable“ (nur Englisch) | Einstellungen → Apps → Kumohane AI → Ändern |
| `.pkg` | Auf der Seite mit den Bildern ankreuzen, was du möchtest | Das pkg erneut ausführen |
| `.dmg` | Installiert alles: App in „Programme“ ziehen | Das pkg ausführen |

Wenn du nur das Chatfenster installierst, taucht in Menüs und Einstellungen nichts zum Haustier auf. Die Seitenleiste der Einstellungen behält nur einen Eintrag „Desktop-Haustier installieren“, der zurück zur Download-Seite führt.

<details>
<summary><b>Auf vielen Windows-Computern installieren</b></summary>

```bat
start /wait KumohaneAI-3.0.2-Windows-x64-Setup.exe /S /PET=0 /UILANG=de
msiexec /i KumohaneAI-3.0.2-Windows-x64.msi /qn ADDLOCAL=Core,Chat
```

Es werden keine Fenster angezeigt. `/PET=0` lässt das Desktop-Haustier weg, `/CHAT=0` das Chatfenster, `/UILANG=` legt die Sprache beim ersten Start fest. Exitcode 0 bedeutet Erfolg. Die App wird für den Benutzer installiert, der den Befehl ausführt.
</details>

### Warnungen beim ersten Start

Die App ist nicht mit einem kostenpflichtigen Entwicklerzertifikat signiert, daher warnt dich das System beim ersten Mal.

<details>
<summary><b>Windows: „Der Computer wurde durch Windows geschützt“</b></summary>

Klicke auf **Weitere Informationen** → **Trotzdem ausführen**. Die Installation erfolgt nur für den aktuellen Benutzer und benötigt keine Administratorrechte.
</details>

<details>
<summary><b>macOS: „kann nicht geöffnet werden“ oder „nicht verifizierter Entwickler“</b></summary>

1. Rechtsklick auf das pkg → **Öffnen** → erneut **Öffnen**.
2. Immer noch blockiert? Systemeinstellungen → Datenschutz & Sicherheit, nach unten zum Installationsprogramm scrollen und auf **Dennoch öffnen** klicken.

Wenn sich die installierte App nicht öffnen lässt, führe dies im Terminal aus:

```bash
xattr -dr com.apple.quarantine "/Applications/Kumohane AI.app"
```
</details>

<details>
<summary><b>Den Download überprüfen</b></summary>

Jede Version enthält `SHA256SUMS.txt`, erstellt vom Cloud-Build. Um zu prüfen, ob eine Datei wirklich auf GitHub aus diesem Quellcode gebaut und nicht nachträglich ausgetauscht wurde, installiere die [GitHub CLI](https://cli.github.com) und führe aus:

```bash
gh attestation verify KumohaneAI-3.0.2-Windows-x64-Setup.exe --repo Timmy5818/kumohane-ai
```
</details>

<a name="chat-window"></a>

# Chatfenster

<img src="docs/screenshots/de/chat-dark.png" width="860" alt="Chatfenster im dunklen Modus">

| Öffnen durch | Was passiert |
|---|---|
| Klick auf das App-Symbol oder erneutes Öffnen der laufenden App | Öffnet das Chatfenster |
| Das globale Tastenkürzel **⌥Space** (Windows: **Alt+Space**) | Holt das Chatfenster aus jeder App hervor; die Tasten lassen sich ändern |
| Linksklick auf das Kumohane AI-Symbol in der Menüleiste (Taskleiste) | Öffnet die **Schnellfrage** in der Bildschirmmitte |
| Klick auf das Desktop-Haustier | Öffnet die **Schnellfrage** über der Figur |

* **Eingabe**: mehrzeilige, erweiterbare Eingabe, Bilder und Dateien (＋-Taste, Drag & Drop, Einfügen), Slash-Befehle (Auswahl mit ↑↓), Spracheingabe
* **Antworten**: gestreamter Text, Markdown, Tabellen, Code mit Syntaxhervorhebung und Kopier-Taste, die Tools, die die KI gerade verwendet, eine Stopp-Taste. Jede Antwort kann als Markdown **kopiert**, **neu generiert** oder **vorgelesen** werden, und du kannst deine eigene Nachricht **bearbeiten** und erneut senden
* **Berechtigungen**: Wenn die KI eine Datei bearbeiten oder einen Befehl ausführen will, fragt dich eine Karte: **Erlauben**, **Ablehnen** oder **Für diesen Chat erlauben**. Du kannst auch den eigenen Berechtigungseinstellungen von Claude Code folgen
* **Unterhaltungen**: nach Projekt gruppiert, angeheftete Chats oben, umbenennen, löschen (mit Bestätigung), suchen, in neuem Fenster öffnen, innerhalb eines Chats suchen. Ein Chat öffnet sich bei der neuesten Nachricht und lädt ältere nach, wenn du nach oben scrollst
* **Statuszeile** über der Eingabe: wie viel Kontext belegt ist, Projektordner, aktuelles Modell und wie lange dieser Durchgang gedauert hat
* **Projektordner**: Ein neuer Chat verwendet den zuletzt genutzten Ordner und merkt sich die fünf neuesten
* **Git-Bereich**: geänderte Dateien, Staging, Diffs, Commit, Branches, Pull und Push (lokale Ordner)

<img src="docs/screenshots/de/new-chat.png" width="860" alt="Neuen Chat starten: KI und Projektordner auswählen">

<a name="supported-ai-tools"></a>

# Unterstützte KI-Tools

Quellen hinzufügen, umbenennen und ihre Symbole ändern kannst du unter **Einstellungen → KI-Quellen**. Die Seitenleiste gruppiert Chats nach Quelle. Neben laufenden Chats erscheint ein Ladekreis, auch bei solchen, die in einem Terminal laufen. Doppelklicke auf einen Chat, um ihn in einem neuen Fenster zu öffnen.

| Quelle | Du brauchst | Frühere Chats | Hinweise |
|---|---|:---:|---|
| Claude Code | Den installierten Befehl `claude` | ✅ | Modell, Denkaufwand und Berechtigungsmodus umschalten |
| GitHub Copilot | Copilot CLI installiert und angemeldet | ✅ | |
| Google Antigravity | `agy` installiert und angemeldet | ✅ | |
| **SSH-Remote** | Einen Hostnamen und Benutzer (nutzt deine SSH-Konfiguration) | ✅ | Führt Claude Code und andere Tools **auf dem entfernten Rechner** aus ([Details](#ssh-remote)) |
| KI-URL | Eine OpenAI-kompatible URL und einen API-Schlüssel | In Kumohane AI begonnene Chats | Selbst gehostete Modelle (Ollama, LM Studio …) oder andere Dienste |
| Anderer Befehl | Ein beliebiges Kommandozeilen-Tool, das [ACP](https://agentclientprotocol.com) spricht | Hängt vom Tool ab | |

* **Auch deine alten Chats erscheinen.** Unterhaltungen, die du in einem Terminal geführt hast, werden aufgelistet; öffne eine und mach dort weiter, wo du aufgehört hast. Chats von Copilot und Antigravity werden direkt aus den Tools gelesen; klicke mit der rechten Maustaste auf eine Quelle → **Aktualisieren**, wenn ein neuer Chat nicht erscheint.
* **Umbenennungen bleiben synchron.** Wenn du einen Chat in Kumohane AI umbenennst, wird er auch in Claude Code (einschließlich SSH-Remotes), Copilot und Antigravity umbenannt, und `/rename` in diesen Tools erscheint hier innerhalb von Sekunden.
* **Löschen** verschiebt Einträge von Antigravity und Copilot in den Papierkorb.
* **Anmelden, abmelden und installieren** kannst du jedes Tool unter Einstellungen → KI-Quellen. Es öffnet sich ein echtes Terminalfenster, sodass du die Anmeldung des Tools selbst durchläufst; Kumohane AI sieht dein Passwort nie.
* **API-Schlüssel** werden im Schlüsselbund des Systems (Windows-Anmeldeinformationsverwaltung) gespeichert, nie in der Einstellungsdatei.

<a name="ssh-remote"></a>

# SSH-Remote: Mit der KI auf deinem Server chatten

Wenn du Claude Code auf einem VPS oder einem Entwicklungsserver nutzt, kannst du von deinem Desktop aus damit chatten. Du brauchst keine langsame Terminalsitzung und keine Web-Oberfläche auf dem Server.

<img src="docs/screenshots/de/settings-ai-sources.png" width="720" alt="KI-Quellen mit einem SSH-Remote">

**Einrichtung**

1. Stelle sicher, dass du dich bereits aus einem Terminal verbinden kannst, z. B. `ssh dev@my-vps`. Eine Anmeldung per Schlüssel wird empfohlen; Kumohane AI nutzt deine normale SSH-Konfiguration (`~/.ssh/config`, Schlüssel, Agent) und fragt nie nach Passwörtern oder speichert sie.
2. Installiere auf dem Server das KI-Tool (zum Beispiel `claude`) und melde dich einmal an.
3. Öffne in Kumohane AI **Einstellungen → KI-Quellen → Hinzufügen → SSH-Remote**. Gib den Host ein (`user@host` oder einen `Host`-Alias aus deiner SSH-Konfiguration). Falls du einen **Jump-Host** brauchst, fülle auch dieses Feld aus.
4. Der Server erscheint in der Seitenleiste mit eigenen Chats. Bei neuen Chats wählst du einen Projektordner **auf dem Server**.

**Was du bekommst**

* Die KI läuft **auf dem Server** und bearbeitet Dateien **dort**, als hättest du dich per SSH angemeldet und `claude` selbst gestartet.
* Deine früheren Chats auf diesem Server werden aufgelistet, und du kannst sie umbenennen und fortsetzen.
* Berechtigungskarten, Modellwechsel, Anhänge und Schnellfrage funktionieren genauso wie bei einem lokalen Tool.
* Die Anmeldung beim Tool auf dem Server lässt sich unter Einstellungen → KI-Quellen starten; dabei öffnet sich für dich ein Terminal mit der SSH-Sitzung.
* Wenn die Verbindung fehlschlägt, zeigt die Quelle den SSH-Fehler an, damit du weißt, was zu beheben ist.

<a name="quick-ask"></a>

# Schnellfrage

<img src="docs/screenshots/de/quick-ask.png" width="520" alt="Schnellfrage">

Klicke auf das Symbol in der Menüleiste (Taskleiste) oder auf das Desktop-Haustier, und eine durchscheinende Eingabeleiste im Siri-Stil erscheint:

* Lange Fragen werden automatisch umbrochen, bis zu fünf Zeilen, danach wird innerhalb des Felds gescrollt
* Eine Zeile unter dem Feld zeigt, an welche KI und welchen Chat die Frage geht. In den Einstellungen kannst du sie an eine Unterhaltung anheften oder jedes Mal einen neuen Chat mit einer gewählten KI und einem Projektordner starten
* Hänge Bilder oder Dateien an; „Einfügen“ erscheint nur, wenn die Zwischenablage ein Bild oder eine Datei enthält
* Sobald die Antwort eintrifft, wandert das Feld in die obere Bildschirmmitte. Klicke auf die Erweitern-Taste, um im vollständigen Chatfenster weiterzumachen
* Ein Klick außerhalb schließt es, außer während die KI noch nachdenkt. Braucht die KI eine Berechtigung, erscheint es wieder

<a name="settings"></a>

# Einstellungen

Alles befindet sich in einer Seitenleiste: oben **Allgemein**, dann die Bereiche **Chat** und **Desktop-Haustier**, dann **Über**.

| Allgemein | Darstellung |
|:---:|:---:|
| <img src="docs/screenshots/de/settings-general.png" width="420" alt="Allgemein"> | <img src="docs/screenshots/de/settings-appearance.png" width="420" alt="Darstellung"> |
| Beim Anmelden starten, Chat beim Anmelden öffnen, Größe der Oberfläche, Glaseffekt, Sprache, alle Einstellungen exportieren und importieren | 12 Farbschemata für alle Fenster, Chatbreite, Schriftarten, Zeilenabstand, Hintergrundbild |
| **Modell & Berechtigungen** | **Schnellfrage** |
| <img src="docs/screenshots/de/settings-model.png" width="420" alt="Modell und Berechtigungen"> | <img src="docs/screenshots/de/settings-quick-ask.png" width="420" alt="Einstellungen der Schnellfrage"> |
| Standardmodell, Denkaufwand, Berechtigungsmodus | Wohin Fragen gehen, wo das Feld erscheint, Animation |
| **Tastenkürzel & Sprache** | **Chat-Sicherung** |
| <img src="docs/screenshots/de/settings-shortcuts.png" width="420" alt="Tastenkürzel und Sprache"> | <img src="docs/screenshots/de/settings-backup.png" width="420" alt="Chat-Sicherung"> |
| Tastenkürzel zum Öffnen des Chats, Senden mit Enter oder ⌘Enter, Sprache der Spracheingabe | Alle Chat-Einstellungen exportieren und importieren, **optional einschließlich API-Schlüsseln** (diese Datei gut aufbewahren) |

**Glaseffekt**: *Volles Liquid Glass* bricht das, was dahinter liegt, wie bei Siri AI. *Milchglas* zeichnet es nur unscharf und braucht weniger Speicher; unter macOS wechselt es zu den nativen, undurchsichtigen Bedienelementen des Systems. Beim Ändern wird nachgefragt, bevor die Fenster neu geöffnet werden, damit eine laufende Antwort nicht abgebrochen wird.

Unter macOS sind Schalter, Menüs und Pop-ups die Bedienelemente des Systems. Unter Windows zeichnet die App dasselbe Layout selbst, mit einer Titelleiste im Stil des neuen Editors und Datei-Explorers:

<img src="docs/screenshots/de/windows-settings.png" width="640" alt="Einstellungen unter Windows">

**Sprachen**: English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский, Tiếng Việt, Bahasa Indonesia, Bahasa Melayu, Filipino, ไทย, ខ្មែរ, မြန်မာ, हिन्दी, বাংলা, العربية, اردو.

<a name="desktop-pet"></a>

# Desktop-Haustier (optional)

> [!TIP]
> Das Desktop-Haustier ist eine **optionale Komponente**. Entferne bei der Installation den Haken bei „Desktop-Haustier“, und die App ist eine reine KI-Chat-App. Du kannst das Haustier später hinzufügen, indem du das Installationsprogramm erneut ausführst.

Eine kleine Figur lebt in der Ecke deines Desktops und ändert ihr Verhalten passend zu deiner KI: Sie arbeitet, während die KI nachdenkt oder Tools nutzt, freut sich, wenn sie fertig ist, und schläft, wenn niemand da ist.

<div align="center">
<img src="packs/goku/preview/working.webp" width="200" alt="Arbeitet"> <img src="packs/goku/preview/happy.webp" width="200" alt="Fröhlich"> <img src="packs/goku/preview/sleeping.webp" width="200" alt="Schläft">
</div>

| Aktion | Ergebnis |
|---|---|
| Linksklick auf die Figur | Öffnet die Schnellfrage (nur Haustier: sagt einen Spruch) |
| Ziehen | Verschiebt sie (mit „Rechts einrasten“ kehrt sie zum rechten Rand zurück) |
| Rechtsklick oder Klick auf das Infobereich-Symbol | Öffnet das Menü |

| Arbeitet | Fröhlich | Schläft | Wartet | Untätig |
|:---:|:---:|:---:|:---:|:---:|
| <img src="packs/goku/preview/working.webp" width="130"> | <img src="packs/goku/preview/happy.webp" width="130"> | <img src="packs/goku/preview/sleeping.webp" width="130"> | <img src="packs/goku/preview/waiting.webp" width="130"> | <img src="packs/goku/preview/idle.webp" width="130"> |
| Die KI läuft | Normal oder gerade fertig | 30 Min. keine KI oder 15 Min. keine Eingabe | Die KI wartet auf dich | Manuell gesetzt |

Das sind die Standardwerte; ändere sie unter „Wann anzeigen“ oder füge eigene Zustände hinzu. Die mitgelieferte Figur ist **Goku** (`packs/goku/`); die App selbst ist an keine Figur gebunden.

**Verbinde deine KI-Tools** unter Einstellungen → KI-Verbindungen. Das Haustier reagiert auf Claude Code, GitHub Copilot und Google Antigravity, einschließlich der Chats im Kumohane AI-Fenster.

| Tool | Wo die Benachrichtigung eingetragen wird | Hinweise |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | |
| GitHub Copilot | `~/.copilot/hooks/kintoun.json` | Copilot CLI |
| Google Antigravity | `~/.gemini/config/hooks.json` | App, IDE und CLI; kein Ereignis „wartet auf dich“ |

Aufgezeichnet wird nur ein einzelnes Wort wie „denkt nach“ oder „fertig“. **Deine Unterhaltungen werden nie gelesen.** Vorhandene Einstellungen bleiben erhalten und werden vor jeder Änderung gesichert. Beim Ausschalten werden die Benachrichtigungen entfernt (schalte es aus, bevor du die macOS-App löschst; das Windows-Deinstallationsprogramm erledigt das für dich).

**Eigene Figur verwenden**: Ersetze einen Zustand oder importiere einen ganzen Satz aus einem Ordner oder einer ZIP-Datei unter Einstellungen → Figur & Zustände. Animiertes WebP, APNG, GIF oder statisches PNG mit transparentem Hintergrund; quadratisch, 256–1024 px; 1–8 s. Das Importfenster enthält Anleitungen, Prompts und Beispieldateien, um Animationen mit KI zu erstellen.

### Im Chatfenster

Schalte Einstellungen → Chat-Haustier ein, dann sitzt die Figur in einer Ecke des Chatfensters und folgt der KI: arbeitet, wartet auf dich, fertig. Sie hat ihren eigenen Platz, verdeckt also nie den Chat oder das Eingabefeld, und wird bei neuen Chats ausgeblendet.

<div align="center">
<img src="docs/screenshots/de/chat-pet.png" width="860" alt="Die Figur in der Ecke des Chatfensters">
</div>

### Screenshots des Haustiers

| Figur & Zustände | Darstellung & Position |
|:---:|:---:|
| <img src="docs/screenshots/de/pet-characters.png" width="420" alt="Figur & Zustände"> | <img src="docs/screenshots/de/pet-position.png" width="420" alt="Darstellung & Position"> |
| **Wann anzeigen** | **Sprüche** |
| <img src="docs/screenshots/de/pet-when.png" width="420" alt="Wann anzeigen"> | <img src="docs/screenshots/de/pet-lines.png" width="420" alt="Sprüche"> |
| **KI-Verbindungen** | **Chat-Haustier** |
| <img src="docs/screenshots/de/settings-ai-connections.png" width="420" alt="KI-Verbindungen"> | <img src="docs/screenshots/de/settings-chat-pet.png" width="420" alt="Chat-Haustier"> |

| Fröhlich | Arbeitet |
|:---:|:---:|
| <img src="docs/screenshots/de/pet-happy.png" width="300" alt="Fröhlich"> | <img src="docs/screenshots/de/pet-working.png" width="300" alt="Arbeitet"> |

*Die Sprechblasen zeigen Sprüche, die du bearbeiten kannst (oben: Japanisch mit einer deutschen Zeile darunter). Die Sprüche der mitgelieferten Figur sind Japanisch mit einer Übersetzung in der Sprache der Oberfläche (nur Japanisch, wenn die Oberfläche Japanisch ist).*

<a name="upgrading"></a>

# Upgrade von 筋斗雲 / Kintoun

Kumohane AI hieß früher **筋斗雲 (Kintoun)**. Installiere die neue Version einfach darüber:

* Die alte App wird automatisch entfernt (Windows deinstalliert sie; das Mac-pkg löscht `筋斗雲.app`).
* Deine Einstellungen, Chats, Figuren und Sprüche werden beim ersten Öffnen in den neuen Ordner übernommen.
* „Beim Anmelden starten“ wird übernommen.
* Alte Download-Links und die alte Repository-URL leiten hierher weiter.

<a name="building"></a>

# Aus dem Quellcode bauen

Du brauchst [Rust](https://rustup.rs) 1.92+ und [Flutter](https://docs.flutter.dev/get-started/install) 3.50:

```bash
git clone https://github.com/Timmy5818/kumohane-ai.git
cd kumohane-ai
(cd app && flutter build macos --release)   # on Windows: flutter build windows --release
cargo run --release
```

Die Installationsprogramme für Releases werden in der Cloud von `.github/workflows/build.yml` gebaut: die Windows-`.exe` (NSIS), die `.msi` (WiX 5) und die portable ZIP-Datei sowie die `.dmg`- und `.pkg`-Dateien für Mac. Um auf deinem eigenen Mac ein pkg zu erstellen: `tools/setup-mac.sh` (beim ersten Mal), dann `tools/package.sh`.

<details>
<summary><b>Projektstruktur</b></summary>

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

Das Logo wird von `tools/make_logo.swift` gezeichnet; `tools/make_icon.py` erzeugt daraus alle Symbolgrößen. Wenn du mit Claude Code am Code arbeitest, liest es den [Entwicklerleitfaden](.claude/skills/kintoun-dev/SKILL.md) automatisch.
</details>

<a name="faq"></a>

# FAQ

**Der Chat meldet, dass Claude Code nicht gefunden wird.** Prüfe in einem Terminal, ob `claude` funktioniert und du angemeldet bist. Unter Einstellungen → KI-Quellen siehst du ebenfalls den Status und findest eine Anmelden-Taste.

**Wo werden Einstellungen und Chats gespeichert?** Windows: `%APPDATA%\KumohaneAI`. macOS: `~/Library/Application Support/KumohaneAI`. Der eigene Verlauf jedes Tools (zum Beispiel `~/.claude`) bleibt, wo er ist; Kumohane AI liest ihn nur.

**Ich möchte das Desktop-Haustier später hinzufügen.** Führe das Installationsprogramm derselben Version erneut aus und setze den Haken bei „Desktop-Haustier“ (`.msi`: Einstellungen → Apps → Ändern). Deine Chats und Einstellungen bleiben erhalten.

**Wie deinstalliere ich die App?** Windows: Einstellungen → Apps → Deinstallieren. macOS: Einstellungen → Info → **Deinstallieren…**. Du entscheidest, ob Chats und Einstellungen bleiben.

**Das Haustier ist verschwunden.** Infobereich-Symbol → Zurück nach unten rechts. Wenn du es immer noch nicht siehst, setze die Ebene auf „Immer im Vordergrund“.

<a name="license"></a>

# Lizenz

Der Code (`src/`, `app/`, `tools/`, `packaging/`) und das App-Symbol (`assets/`) stehen unter der **MIT**-Lizenz: [LICENSE](LICENSE).

Die Figurenanimationen in `packs/goku/` sind ein **inoffizielles, nicht kommerzielles Fan-Werk** und **fallen nicht unter die MIT-Lizenz**. Dragon Ball und Son Goku gehören ihren Rechteinhabern, und dieses Projekt steht in keiner Verbindung zu Akira Toriyama, Bird Studio, Shueisha oder Toei Animation. Die Animationen wurden mit KI erzeugt und werden getrennt von der App gehalten. Siehe [NOTICE.md](NOTICE.md). Rechteinhaber mit Bedenken werden gebeten, [ein Issue zu eröffnen](https://github.com/Timmy5818/kumohane-ai/issues).

Verwendete Open-Source-Software: [docs/THIRD_PARTY.md](docs/THIRD_PARTY.md). Roadmap: [docs/PLAN.md](docs/PLAN.md).
