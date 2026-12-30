<div align="center">

<img src="docs/logo.png" width="128" alt="Kumohane AI">

# Kumohane AI

**Una sola ventana al estilo de Siri AI para todas tus herramientas de IA.**<br>
Claude Code, GitHub Copilot, Google Antigravity, herramientas de IA en tus servidores por SSH y cualquier API compatible con OpenAI, en una app nativa para Windows y macOS.

<p>
  <a href="https://github.com/Timmy5818/kumohane-ai/releases/latest"><img alt="Última versión" src="https://img.shields.io/github/v/release/Timmy5818/kumohane-ai?label=DOWNLOAD&logo=github&style=for-the-badge"></a>
  <img alt="Plataformas" src="https://img.shields.io/badge/Windows%20%7C%20macOS-x64%20%26%20Apple%20silicon-0A84FF?style=for-the-badge">
  <img alt="Idiomas" src="https://img.shields.io/badge/UI-21%20languages-BF5AF2?style=for-the-badge">
</p>

<p>
Este README también está disponible en:
<a href="./README.md">🇺🇸 English</a> ·
<a href="./README.zh-TW.md">🇹🇼 繁體中文</a> ·
<a href="./README.zh-CN.md">🇨🇳 简体中文</a> ·
<a href="./README.ja-JP.md">🇯🇵 日本語</a> ·
<a href="./README.ko-KR.md">🇰🇷 한국어</a> ·
<a href="./README.fr-FR.md">🇫🇷 Français</a> ·
<a href="./README.de-DE.md">🇩🇪 Deutsch</a> ·
<a href="./README.pt-BR.md">🇧🇷 Português</a> ·
<a href="./README.ru-RU.md">🇷🇺 Русский</a>
</p>

<img src="docs/screenshots/es/chat.png" width="860" alt="La ventana de chat de Kumohane AI">

</div>

---

**Kumohane AI** (雲羽, *"pluma de nube"*) es una app de escritorio que se conecta a las herramientas de IA que ya usas y las reúne tras una interfaz limpia **inspirada en el aspecto y la sensación de Siri AI**: una ventana translúcida de Liquid Glass, una barra de Pregunta rápida que aparece en cualquier lugar y controles nativos de macOS.

No sustituye a tus herramientas de IA ni necesita una cuenta nueva. Ejecuta las herramientas de línea de comandos `claude`, `copilot` y `agy` que ya tienes, en este ordenador o **en una máquina remota por SSH**, y muestra las conversaciones, incluidas las que empezaste en un terminal.

* 💬 **Todas tus IA en una barra lateral**: Claude Code, GitHub Copilot, Google Antigravity, servidores SSH y URL compatibles con OpenAI
* 🌐 **SSH remoto**: chatea con Claude Code en tu VPS sin abrir un terminal
* ⚡ **Pregunta rápida**: una barra de entrada flotante al estilo de Siri, desde la barra de menús, un atajo de teclado o la mascota de escritorio
* 🧠 **Todo lo que hace una app de IA de escritorio**: respuestas en streaming, Markdown, tablas, copiar código, imágenes y archivos, comandos con barra, cambio de modelo y de nivel de razonamiento, tarjetas de permisos
* 🗂️ **Gestión de conversaciones**: agrupadas por proyecto, fijar, renombrar, eliminar, buscar, abrir en una ventana nueva, buscar dentro de un chat
* 🌿 **Panel de Git**: cambios, diffs, commit, ramas, pull y push
* 🎨 **Hazla tuya**: 12 esquemas de color, fuentes e interlineado, imágenes de fondo, Liquid Glass completo o cristal esmerilado
* 🐾 **Mascota de escritorio opcional** que reacciona a lo que hace tu IA; puedes omitirla al instalar
* 🪶 **Ligera**: sin navegador integrado; escrita en Rust y Flutter

> [!NOTE]
> Kumohane AI es un proyecto independiente. **No está afiliado a Apple**; "Siri AI" se menciona solo para describir el estilo visual. Tampoco está afiliado a Anthropic, GitHub, Google ni OpenAI. Sus nombres y logotipos pertenecen a sus respectivos propietarios.

# Contenido <!-- omit in toc -->

- [Descarga](#download)
- [Ventana de chat](#chat-window)
- [Herramientas de IA compatibles](#supported-ai-tools)
- [SSH remoto: chatea con la IA de tu servidor](#ssh-remote)
- [Pregunta rápida](#quick-ask)
- [Ajustes](#settings)
- [Mascota de escritorio (opcional)](#desktop-pet)
- [Actualizar desde 筋斗雲 / Kintoun](#upgrading)
- [Compilar desde el código fuente](#building)
- [Preguntas frecuentes](#faq)
- [Licencia](#license)

<a name="download"></a>

# Descarga

Última versión: **3.0.2** · [Todas las versiones](https://github.com/Timmy5818/kumohane-ai/releases)

| Tu ordenador | Archivo |
|---|---|
| Windows 10 / 11 (64 bits) | **[KumohaneAI-3.0.2-Windows-x64-Setup.exe](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Setup.exe)** (instalador) |
| Windows, implementación con MSI | **[KumohaneAI-3.0.2-Windows-x64.msi](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64.msi)** |
| Windows, sin instalación | **[KumohaneAI-3.0.2-Windows-x64-Portable.zip](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Portable.zip)** |
| Mac con Apple silicon (M1 o posterior) | **[KumohaneAI-3.0.2-macOS-AppleSilicon.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.pkg)**<br>[KumohaneAI-3.0.2-macOS-AppleSilicon.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.dmg) |
| Mac con Intel | **[KumohaneAI-3.0.2-macOS-Intel.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.pkg)**<br>[KumohaneAI-3.0.2-macOS-Intel.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.dmg) |

Requiere macOS 11 o posterior. ¿No sabes qué Mac tienes? Menú Apple → Acerca de este Mac → mira "Chip" o "Procesador". En Windows usa el `.exe` o el `.msi`, no ambos: se instalan en el mismo lugar.

### Elige qué instalar

El instalador te deja elegir **Ventana de chat de IA**, **Mascota de escritorio** o ambas. Puedes añadir o quitar cualquiera de ellas más adelante.

| Instalador | Cómo elegir | Para cambiarlo después |
|---|---|---|
| `.exe` | Elige un idioma y marca lo que quieras | Vuelve a ejecutar el instalador |
| `.msi` | "Custom Setup": marca la parte que no quieras como "Entire feature will be unavailable" (solo en inglés) | Configuración → Aplicaciones → Kumohane AI → Modificar |
| `.pkg` | Marca lo que quieras en la página con imágenes | Vuelve a ejecutar el pkg |
| `.dmg` | Instala todo: arrastra la app a Aplicaciones | Ejecuta el pkg |

Si instalas solo la ventana de chat, no aparece nada de la mascota en los menús ni en los ajustes. La barra lateral de ajustes conserva una única entrada "Instalar mascota de escritorio" que enlaza a la página de descarga.

<details>
<summary><b>Instalar en muchos equipos con Windows</b></summary>

```bat
start /wait KumohaneAI-3.0.2-Windows-x64-Setup.exe /S /PET=0 /UILANG=es
msiexec /i KumohaneAI-3.0.2-Windows-x64.msi /qn ADDLOCAL=Core,Chat
```

No se muestra ninguna ventana. `/PET=0` omite la mascota de escritorio, `/CHAT=0` omite la ventana de chat y `/UILANG=` fija el idioma del primer inicio. El código de salida 0 significa que ha funcionado. La app se instala para el usuario que ejecuta el comando.
</details>

### Avisos en el primer inicio

La app no está firmada con un certificado de desarrollador de pago, así que el sistema muestra un aviso la primera vez.

<details>
<summary><b>Windows: "Windows protegió su PC"</b></summary>

Haz clic en **Más información** → **Ejecutar de todas formas**. Se instala solo para el usuario actual y no necesita permisos de administrador.
</details>

<details>
<summary><b>macOS: "no se puede abrir" o "desarrollador no identificado"</b></summary>

1. Haz clic derecho en el pkg → **Abrir** → **Abrir** otra vez.
2. ¿Sigue bloqueado? Ajustes del Sistema → Privacidad y seguridad, desplázate hacia abajo hasta el instalador y haz clic en **Abrir igualmente**.

Si la app instalada no se abre, ejecuta esto en Terminal:

```bash
xattr -dr com.apple.quarantine "/Applications/Kumohane AI.app"
```
</details>

<details>
<summary><b>Verificar la descarga</b></summary>

Cada versión incluye `SHA256SUMS.txt`, generado por la compilación en la nube. Para comprobar que un archivo se compiló realmente a partir de este código fuente en GitHub y no se sustituyó después, instala [GitHub CLI](https://cli.github.com) y ejecuta:

```bash
gh attestation verify KumohaneAI-3.0.2-Windows-x64-Setup.exe --repo Timmy5818/kumohane-ai
```
</details>

<a name="chat-window"></a>

# Ventana de chat

<img src="docs/screenshots/es/chat-dark.png" width="860" alt="Ventana de chat en modo oscuro">

| Ábrela | Qué ocurre |
|---|---|
| Haciendo clic en el icono de la app, o abriendo la app de nuevo mientras se ejecuta | Se abre la ventana de chat |
| Con el atajo global **⌥Space** (Windows: **Alt+Space**) | Muestra la ventana de chat desde cualquier app; puedes cambiar las teclas |
| Haciendo clic izquierdo en el icono de Kumohane AI de la barra de menús (barra de tareas) | Abre **Pregunta rápida** en el centro de la pantalla |
| Haciendo clic en la mascota de escritorio | Abre **Pregunta rápida** encima del personaje |

* **Escritura**: entrada de varias líneas que se puede ampliar, imágenes y archivos (botón ＋, arrastrar y soltar, pegar), comandos con barra (elige con ↑↓), entrada por voz
* **Respuestas**: texto en streaming, Markdown, tablas, código con resaltado de sintaxis y botón de copiar, las herramientas que usa la IA, un botón de detener. Cada respuesta se puede **copiar** como Markdown, **regenerar** o **leer en voz alta**, y puedes **editar** tu propio mensaje y reenviarlo
* **Permisos**: cuando la IA quiere editar un archivo o ejecutar un comando, una tarjeta te pide **Permitir**, **Denegar** o **Permitir en este chat**. También puedes seguir los ajustes de permisos del propio Claude Code
* **Conversaciones**: agrupadas por proyecto, chats fijados arriba, renombrar, eliminar (con confirmación), buscar, abrir en una ventana nueva, buscar dentro de un chat. Un chat se abre en el mensaje más reciente y carga los anteriores al desplazarte hacia arriba
* **Línea de estado** sobre la entrada: cuánto contexto se ha usado, carpeta del proyecto, modelo actual y cuánto ha tardado este turno
* **Carpetas de proyecto**: un chat nuevo usa la última carpeta y recuerda las cinco más recientes
* **Panel de Git**: archivos modificados, staging, diffs, commit, ramas, pull y push (carpetas locales)

<img src="docs/screenshots/es/new-chat.png" width="860" alt="Iniciar un chat nuevo: elige una IA y una carpeta de proyecto">

<a name="supported-ai-tools"></a>

# Herramientas de IA compatibles

Añade fuentes, renómbralas y cambia sus iconos en **Ajustes → Fuentes de IA**. La barra lateral agrupa los chats por fuente. Junto a los chats en ejecución aparece un indicador de carga, incluidos los que se ejecutan en un terminal. Haz doble clic en un chat para abrirlo en una ventana nueva.

| Fuente | Necesitas | Chats anteriores | Notas |
|---|---|:---:|---|
| Claude Code | El comando `claude` instalado | ✅ | Cambia el modelo, el nivel de razonamiento y el modo de permisos |
| GitHub Copilot | Copilot CLI instalado y con sesión iniciada | ✅ | |
| Google Antigravity | `agy` instalado y con sesión iniciada | ✅ | |
| **SSH remoto** | Un nombre de host y un usuario (usa tu configuración de SSH) | ✅ | Ejecuta Claude Code y otras herramientas **en la máquina remota** ([detalles](#ssh-remote)) |
| URL de IA | Una URL compatible con OpenAI y una clave de API | Chats iniciados en Kumohane AI | Modelos autoalojados (Ollama, LM Studio…) u otros servicios |
| Otro comando | Cualquier herramienta de línea de comandos que hable [ACP](https://agentclientprotocol.com) | Depende de la herramienta | |

* **Tus chats antiguos también aparecen.** Las conversaciones que tuviste en un terminal aparecen en la lista; abre una y sigue donde lo dejaste. Los chats de Copilot y Antigravity se leen de las propias herramientas; haz clic derecho en una fuente → **Actualizar** si no aparece uno nuevo.
* **Los cambios de nombre se sincronizan.** Renombrar un chat en Kumohane AI lo renombra en Claude Code (incluidos los SSH remotos), Copilot y Antigravity, y `/rename` en esas herramientas se refleja aquí en segundos.
* **Eliminar** mueve los registros de Antigravity y Copilot a la Papelera de reciclaje / Papelera.
* **Inicia sesión, cierra sesión e instala** cada herramienta desde Ajustes → Fuentes de IA. Se abre una ventana de Terminal real para que pases por el inicio de sesión de la propia herramienta; Kumohane AI nunca ve tu contraseña.
* Las **claves de API** se guardan en el llavero del sistema (Administrador de credenciales de Windows), nunca en el archivo de ajustes.

<a name="ssh-remote"></a>

# SSH remoto: chatea con la IA de tu servidor

Si usas Claude Code en un VPS o en un servidor de desarrollo, puedes chatear con él desde tu escritorio. No necesitas una sesión de terminal lenta ni una interfaz web en el servidor.

<img src="docs/screenshots/es/settings-ai-sources.png" width="720" alt="Fuentes de IA con un SSH remoto">

**Configuración**

1. Asegúrate de que ya puedes conectarte desde un terminal, p. ej. `ssh dev@my-vps`. Se recomienda el inicio de sesión con clave; Kumohane AI usa tu configuración normal de SSH (`~/.ssh/config`, claves, agente) y nunca pide ni guarda contraseñas.
2. En el servidor, instala la herramienta de IA (por ejemplo `claude`) e inicia sesión una vez.
3. En Kumohane AI, abre **Ajustes → Fuentes de IA → Añadir → SSH remoto**. Introduce el host (`user@host`, o un alias `Host` de tu configuración de SSH). Si necesitas un **host de salto**, rellena también ese campo.
4. El servidor aparece en la barra lateral con sus propios chats. En los chats nuevos puedes elegir una carpeta de proyecto **en el servidor**.

**Qué obtienes**

* La IA se ejecuta **en el servidor** y edita los archivos **allí**, como si hubieras entrado por SSH y lanzado `claude` tú mismo.
* Tus chats anteriores en ese servidor aparecen en la lista, y puedes renombrarlos y continuarlos.
* Las tarjetas de permisos, el cambio de modelo, los adjuntos y Pregunta rápida funcionan igual que con una herramienta local.
* El inicio de sesión en la herramienta del servidor se puede lanzar desde Ajustes → Fuentes de IA; te abre un Terminal con la sesión SSH.
* Si la conexión falla, la fuente muestra el error de SSH para que sepas qué corregir.

<a name="quick-ask"></a>

# Pregunta rápida

<img src="docs/screenshots/es/quick-ask.png" width="520" alt="Pregunta rápida">

Haz clic en el icono de la barra de menús (barra de tareas) o en la mascota de escritorio y aparecerá una barra de entrada translúcida al estilo de Siri:

* Las preguntas largas se ajustan automáticamente hasta cinco líneas y después se desplazan dentro del cuadro
* Una línea bajo el cuadro indica a qué IA y a qué chat va la pregunta. En los ajustes puedes fijarla a una conversación o iniciar un chat nuevo cada vez con una IA y una carpeta de proyecto elegidas
* Adjunta imágenes o archivos; "Pegar" solo aparece cuando el portapapeles contiene una imagen o un archivo
* Cuando llega la respuesta, el panel se mueve a la parte superior central de la pantalla. Haz clic en el botón de ampliar para continuar en la ventana de chat completa
* Hacer clic fuera lo cierra, salvo mientras la IA sigue pensando. Si la IA necesita permiso, vuelve a aparecer

<a name="settings"></a>

# Ajustes

Todo está en una sola barra lateral: **General** arriba, después las secciones **Chat** y **Mascota de escritorio**, y luego **Acerca de**.

| General | Apariencia |
|:---:|:---:|
| <img src="docs/screenshots/es/settings-general.png" width="420" alt="General"> | <img src="docs/screenshots/es/settings-appearance.png" width="420" alt="Apariencia"> |
| Abrir al iniciar sesión, abrir el chat al iniciar sesión, tamaño de la interfaz, efecto de cristal, idioma, exportar e importar todos los ajustes | 12 esquemas de color compartidos por todas las ventanas, ancho del chat, fuentes, interlineado, imagen de fondo |
| **Modelo y permisos** | **Pregunta rápida** |
| <img src="docs/screenshots/es/settings-model.png" width="420" alt="Modelo y permisos"> | <img src="docs/screenshots/es/settings-quick-ask.png" width="420" alt="Ajustes de Pregunta rápida"> |
| Modelo predeterminado, nivel de razonamiento, modo de permisos | Adónde van las preguntas, dónde aparece el panel, animación |
| **Atajos y voz** | **Copia de seguridad de chats** |
| <img src="docs/screenshots/es/settings-shortcuts.png" width="420" alt="Atajos y voz"> | <img src="docs/screenshots/es/settings-backup.png" width="420" alt="Copia de seguridad de chats"> |
| Atajo para abrir el chat, enviar con Enter o ⌘Enter, idioma de la entrada por voz | Exportar e importar todos los ajustes de chat, **con la opción de incluir las claves de API** (guarda ese archivo en un lugar seguro) |

**Efecto de cristal**: *Liquid Glass completo* refracta lo que hay detrás, como Siri AI. *Cristal esmerilado* solo lo desenfoca y usa menos memoria; en macOS pasa a los controles nativos y opacos del sistema. Al cambiarlo, se te pregunta antes de volver a abrir las ventanas, para no cortar una respuesta en curso.

En macOS, los interruptores, menús y ventanas emergentes son los controles del propio sistema. En Windows, la app dibuja el mismo diseño, con una barra de título al estilo del nuevo Bloc de notas y del Explorador de archivos:

<img src="docs/screenshots/es/windows-settings.png" width="640" alt="Ajustes en Windows">

**Idiomas**: English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский, Tiếng Việt, Bahasa Indonesia, Bahasa Melayu, Filipino, ไทย, ខ្មែរ, မြန်မာ, हिन्दी, বাংলা, العربية, اردو.

<a name="desktop-pet"></a>

# Mascota de escritorio (opcional)

> [!TIP]
> La mascota de escritorio es un **componente opcional**. Desmarca "Mascota de escritorio" al instalar y la app será solo un chat de IA. Puedes añadir la mascota más adelante volviendo a ejecutar el instalador.

Un pequeño personaje vive en una esquina de tu escritorio y cambia lo que hace según tu IA: trabaja mientras la IA piensa o usa herramientas, se alegra cuando termina y se duerme cuando no hay nadie.

<div align="center">
<img src="packs/goku/preview/working.webp" width="200" alt="Trabajando"> <img src="packs/goku/preview/happy.webp" width="200" alt="Contento"> <img src="packs/goku/preview/sleeping.webp" width="200" alt="Dormido">
</div>

| Acción | Resultado |
|---|---|
| Clic izquierdo en el personaje | Abre Pregunta rápida (solo mascota: dice una frase) |
| Arrastrar | Lo mueve (con "ajustar a la derecha" activado, vuelve al borde derecho) |
| Clic derecho, o clic en el icono de la bandeja | Abre el menú |

| Trabajando | Contento | Dormido | Esperando | En reposo |
|:---:|:---:|:---:|:---:|:---:|
| <img src="packs/goku/preview/working.webp" width="130"> | <img src="packs/goku/preview/happy.webp" width="130"> | <img src="packs/goku/preview/sleeping.webp" width="130"> | <img src="packs/goku/preview/waiting.webp" width="130"> | <img src="packs/goku/preview/idle.webp" width="130"> |
| La IA está en ejecución | Normal, o acaba de terminar | Sin IA durante 30 min, o sin actividad durante 15 min | La IA te está esperando | Se activa a mano |

Estos son los valores predeterminados; cámbialos en "Cuándo mostrar" o añade tus propios estados. El personaje incluido es **Goku** (`packs/goku/`); la app en sí no está ligada a ningún personaje.

**Conecta tus herramientas de IA** en Ajustes → Conexiones de IA. La mascota reacciona a Claude Code, GitHub Copilot y Google Antigravity, incluidos los chats de la ventana de Kumohane AI.

| Herramienta | Dónde se añade la notificación | Notas |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | |
| GitHub Copilot | `~/.copilot/hooks/kintoun.json` | Copilot CLI |
| Google Antigravity | `~/.gemini/config/hooks.json` | App, IDE y CLI; sin evento de "esperándote" |

Solo se registra una palabra, como "pensando" o "listo". **Tus conversaciones nunca se leen.** Los ajustes existentes se conservan y se guarda una copia de seguridad antes de cualquier cambio. Al desactivarlo se eliminan las notificaciones (desactívalo antes de borrar la app de macOS; el desinstalador de Windows lo hace por ti).

**Usa tu propio personaje**: sustituye un estado o importa un conjunto completo desde una carpeta o un ZIP en Ajustes → Personaje y estados. WebP animado, APNG, GIF o PNG estático con fondo transparente; cuadrado, de 256–1024 px; de 1–8 s. La ventana de importación incluye pasos, prompts y archivos de ejemplo para crear animaciones con IA.

### En la ventana del chat

Activa Ajustes → Mascota del chat y el personaje se sienta en una esquina de la ventana del chat y sigue a la IA: trabajando, esperándote, terminado. Tiene su propio sitio, así que nunca tapa el chat ni el cuadro de texto, y se oculta en los chats nuevos.

<div align="center">
<img src="docs/screenshots/es/chat-pet.png" width="860" alt="El personaje en una esquina de la ventana del chat">
</div>

### Capturas de la mascota

| Personaje y estados | Apariencia y posición |
|:---:|:---:|
| <img src="docs/screenshots/es/pet-characters.png" width="420" alt="Personaje y estados"> | <img src="docs/screenshots/es/pet-position.png" width="420" alt="Apariencia y posición"> |
| **Cuándo mostrar** | **Frases** |
| <img src="docs/screenshots/es/pet-when.png" width="420" alt="Cuándo mostrar"> | <img src="docs/screenshots/es/pet-lines.png" width="420" alt="Frases"> |
| **Conexiones con IA** | **Mascota del chat** |
| <img src="docs/screenshots/es/settings-ai-connections.png" width="420" alt="Conexiones con IA"> | <img src="docs/screenshots/es/settings-chat-pet.png" width="420" alt="Mascota del chat"> |

| Contento | Trabajando |
|:---:|:---:|
| <img src="docs/screenshots/es/pet-happy.png" width="300" alt="Contento"> | <img src="docs/screenshots/es/pet-working.png" width="300" alt="Trabajando"> |

*Los bocadillos muestran frases que puedes editar (arriba: japonés con una línea en español debajo). Las frases del personaje incluido están en japonés con una traducción al idioma de la interfaz (solo japonés si la interfaz está en japonés).*

<a name="upgrading"></a>

# Actualizar desde 筋斗雲 / Kintoun

Kumohane AI antes se llamaba **筋斗雲 (Kintoun)**. Instala la nueva versión encima:

* La app antigua se elimina automáticamente (Windows la desinstala; el pkg de Mac borra `筋斗雲.app`).
* Tus ajustes, chats, personajes y frases se trasladan a la nueva carpeta la primera vez que la abres.
* "Abrir al iniciar sesión" se mantiene.
* Los enlaces de descarga antiguos y la URL del repositorio antiguo redirigen aquí.

<a name="building"></a>

# Compilar desde el código fuente

Necesitas [Rust](https://rustup.rs) 1.92+ y [Flutter](https://docs.flutter.dev/get-started/install) 3.50:

```bash
git clone https://github.com/Timmy5818/kumohane-ai.git
cd kumohane-ai
(cd app && flutter build macos --release)   # on Windows: flutter build windows --release
cargo run --release
```

Los instaladores de cada versión se compilan en la nube con `.github/workflows/build.yml`: el `.exe` (NSIS), el `.msi` (WiX 5) y el zip portátil de Windows, y los archivos `.dmg` y `.pkg` de Mac. Para crear un pkg en tu propio Mac: `tools/setup-mac.sh` (la primera vez) y luego `tools/package.sh`.

<details>
<summary><b>Estructura del proyecto</b></summary>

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

El logotipo se dibuja con `tools/make_logo.swift`; `tools/make_icon.py` genera a partir de él todos los tamaños de icono. Si trabajas en el código con Claude Code, este lee automáticamente la [guía para desarrolladores](.claude/skills/kintoun-dev/SKILL.md).
</details>

<a name="faq"></a>

# Preguntas frecuentes

**El chat dice que no encuentra Claude Code.** Comprueba en un terminal que `claude` funciona y que has iniciado sesión. Ajustes → Fuentes de IA también muestra el estado y tiene un botón para iniciar sesión.

**¿Dónde se guardan los ajustes y los chats?** Windows: `%APPDATA%\KumohaneAI`. macOS: `~/Library/Application Support/KumohaneAI`. El historial propio de cada herramienta (por ejemplo `~/.claude`) se queda donde está; Kumohane AI solo lo lee.

**Quiero añadir la mascota de escritorio más adelante.** Vuelve a ejecutar el instalador de la misma versión y marca "Mascota de escritorio" (`.msi`: Configuración → Aplicaciones → Modificar). Tus chats y ajustes se mantienen.

**¿Cómo la desinstalo?** Windows: Configuración → Aplicaciones → Desinstalar. macOS: Ajustes → Acerca de → **Desinstalar…**. Tú eliges si conservar tus chats y ajustes.

**La mascota ha desaparecido.** Icono de la bandeja → Volver abajo a la derecha. Si sigues sin verla, pon la capa en "Siempre visible".

<a name="license"></a>

# Licencia

El código (`src/`, `app/`, `tools/`, `packaging/`) y el icono de la app (`assets/`) están bajo **MIT**: [LICENSE](LICENSE).

Las animaciones del personaje en `packs/goku/` son una **obra de fans no oficial y sin ánimo de lucro** y **no están cubiertas por la licencia MIT**. Dragon Ball y Son Goku pertenecen a sus titulares de derechos, y este proyecto no tiene ninguna relación con Akira Toriyama, Bird Studio, Shueisha ni Toei Animation. Las animaciones se generaron con IA y se mantienen separadas de la app. Consulta [NOTICE.md](NOTICE.md). Si eres titular de derechos y tienes alguna inquietud, [abre una incidencia](https://github.com/Timmy5818/kumohane-ai/issues).

Software de código abierto utilizado: [docs/THIRD_PARTY.md](docs/THIRD_PARTY.md). Hoja de ruta: [docs/PLAN.md](docs/PLAN.md).
