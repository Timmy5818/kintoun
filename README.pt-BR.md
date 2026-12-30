<div align="center">

<img src="docs/logo.png" width="128" alt="Kumohane AI">

# Kumohane AI

**Uma janela no estilo da Siri AI para todas as suas ferramentas de IA.**<br>
Claude Code, GitHub Copilot, Google Antigravity, ferramentas de IA nos seus servidores via SSH e qualquer API compatível com OpenAI, em um app nativo para Windows e macOS.

<p>
  <a href="https://github.com/Timmy5818/kumohane-ai/releases/latest"><img alt="Versão mais recente" src="https://img.shields.io/github/v/release/Timmy5818/kumohane-ai?label=DOWNLOAD&logo=github&style=for-the-badge"></a>
  <img alt="Plataformas" src="https://img.shields.io/badge/Windows%20%7C%20macOS-x64%20%26%20Apple%20silicon-0A84FF?style=for-the-badge">
  <img alt="Idiomas" src="https://img.shields.io/badge/UI-21%20languages-BF5AF2?style=for-the-badge">
</p>

<p>
Este README também está disponível em:
<a href="./README.md">🇺🇸 English</a> ·
<a href="./README.zh-TW.md">🇹🇼 繁體中文</a> ·
<a href="./README.zh-CN.md">🇨🇳 简体中文</a> ·
<a href="./README.ja-JP.md">🇯🇵 日本語</a> ·
<a href="./README.ko-KR.md">🇰🇷 한국어</a> ·
<a href="./README.es-ES.md">🇪🇸 Español</a> ·
<a href="./README.fr-FR.md">🇫🇷 Français</a> ·
<a href="./README.de-DE.md">🇩🇪 Deutsch</a> ·
<a href="./README.ru-RU.md">🇷🇺 Русский</a>
</p>

<img src="docs/screenshots/pt/chat.png" width="860" alt="A janela de chat do Kumohane AI">

</div>

---

**Kumohane AI** (雲羽, *"pena de nuvem"*) é um app de desktop que se conecta às ferramentas de IA que você já usa e as reúne em uma única interface limpa, **inspirada na aparência e no jeito da Siri AI**: uma janela translúcida de Liquid Glass, uma barra de Pergunta Rápida que aparece em qualquer lugar e controles nativos do macOS.

Ele não substitui suas ferramentas de IA nem exige uma conta nova. Ele executa as ferramentas de linha de comando `claude`, `copilot` e `agy` que você já tem, neste computador ou **em uma máquina remota via SSH**, e mostra as conversas, inclusive as que você começou em um terminal.

* 💬 **Todas as suas IAs em uma só barra lateral**: Claude Code, GitHub Copilot, Google Antigravity, servidores SSH, URLs compatíveis com OpenAI
* 🌐 **SSH remoto**: converse com o Claude Code rodando no seu VPS sem abrir um terminal
* ⚡ **Pergunta Rápida**: uma barra de entrada flutuante no estilo da Siri, aberta pela barra de menus, por um atalho de teclado ou pelo pet de desktop
* 🧠 **Tudo o que um app de IA para desktop faz**: respostas em streaming, Markdown, tabelas, copiar código, imagens e arquivos, comandos de barra, troca de modelo e de raciocínio, cartões de permissão
* 🗂️ **Gerenciamento de conversas**: agrupadas por projeto, fixar, renomear, excluir, pesquisar, abrir em nova janela, pesquisar dentro de um chat
* 🌿 **Painel do Git**: alterações, diffs, commit, branches, pull e push
* 🎨 **Do seu jeito**: 12 esquemas de cores, fontes e altura de linha, imagens de fundo, Liquid Glass completo ou vidro fosco
* 🐾 **Pet de desktop opcional** que reage ao que sua IA está fazendo; você pode deixá-lo de fora na instalação
* 🪶 **Leve**: sem navegador embutido; escrito em Rust e Flutter

> [!NOTE]
> O Kumohane AI é um projeto independente. Ele **não tem vínculo com a Apple**; "Siri AI" é mencionado apenas para descrever o estilo visual. Também não tem vínculo com Anthropic, GitHub, Google ou OpenAI. Os nomes e logotipos pertencem aos seus respectivos donos.

# Conteúdo <!-- omit in toc -->

- [Download](#download)
- [Janela de chat](#chat-window)
- [Ferramentas de IA compatíveis](#supported-ai-tools)
- [SSH remoto: converse com a IA no seu servidor](#ssh-remote)
- [Pergunta Rápida](#quick-ask)
- [Configurações](#settings)
- [Pet de desktop (opcional)](#desktop-pet)
- [Atualizando do 筋斗雲 / Kintoun](#upgrading)
- [Compilando a partir do código-fonte](#building)
- [Perguntas frequentes](#faq)
- [Licença](#license)

<a name="download"></a>

# Download

Versão mais recente: **3.0.2** · [Todas as versões](https://github.com/Timmy5818/kumohane-ai/releases)

| Seu computador | Arquivo |
|---|---|
| Windows 10 / 11 (64 bits) | **[KumohaneAI-3.0.2-Windows-x64-Setup.exe](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Setup.exe)** (instalador) |
| Windows, implantação via MSI | **[KumohaneAI-3.0.2-Windows-x64.msi](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64.msi)** |
| Windows, sem instalação | **[KumohaneAI-3.0.2-Windows-x64-Portable.zip](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Portable.zip)** |
| Mac com Apple Silicon (M1 ou posterior) | **[KumohaneAI-3.0.2-macOS-AppleSilicon.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.pkg)**<br>[KumohaneAI-3.0.2-macOS-AppleSilicon.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.dmg) |
| Mac com Intel | **[KumohaneAI-3.0.2-macOS-Intel.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.pkg)**<br>[KumohaneAI-3.0.2-macOS-Intel.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.dmg) |

Requer macOS 11 ou posterior. Não sabe qual Mac você tem? Menu Apple → Sobre Este Mac → veja "Chip" ou "Processador". No Windows, use o `.exe` ou o `.msi`, não os dois: eles instalam no mesmo lugar.

### Escolha o que instalar

O instalador permite escolher **Janela de chat de IA**, **Pet de desktop** ou ambos. Você pode adicionar ou remover qualquer um deles depois.

| Instalador | Como escolher | Para mudar depois |
|---|---|---|
| `.exe` | Escolha um idioma e marque o que você quer | Execute o instalador de novo |
| `.msi` | "Custom Setup": defina a parte que você não quer como "Entire feature will be unavailable" (somente em inglês) | Configurações → Aplicativos → Kumohane AI → Modificar |
| `.pkg` | Marque o que você quer na página com imagens | Execute o pkg de novo |
| `.dmg` | Instala tudo: arraste o app para Aplicativos | Execute o pkg |

Se você instalar só a janela de chat, nada relacionado ao pet aparece nos menus ou nas configurações. A barra lateral das configurações mantém apenas um item "Instalar pet de desktop", que leva de volta à página de download.

<details>
<summary><b>Instalar em muitos computadores Windows</b></summary>

```bat
start /wait KumohaneAI-3.0.2-Windows-x64-Setup.exe /S /PET=0 /UILANG=pt
msiexec /i KumohaneAI-3.0.2-Windows-x64.msi /qn ADDLOCAL=Core,Chat
```

Nenhuma janela é exibida. `/PET=0` deixa de fora o pet de desktop, `/CHAT=0` a janela de chat e `/UILANG=` define o idioma da primeira execução. O código de saída 0 significa que deu certo. O app é instalado para o usuário que executa o comando.
</details>

### Avisos na primeira execução

O app não é assinado com um certificado de desenvolvedor pago, então o sistema exibe um aviso na primeira vez.

<details>
<summary><b>Windows: "O Windows protegeu o computador"</b></summary>

Clique em **Mais informações** → **Executar assim mesmo**. A instalação é feita só para o usuário atual e não precisa de direitos de administrador.
</details>

<details>
<summary><b>macOS: "não pode ser aberto" ou "desenvolvedor não identificado"</b></summary>

1. Clique com o botão direito no pkg → **Abrir** → **Abrir** de novo.
2. Ainda bloqueado? Ajustes do Sistema → Privacidade e Segurança, role para baixo até o instalador e clique em **Abrir Mesmo Assim**.

Se o app instalado não abrir, execute isto no Terminal:

```bash
xattr -dr com.apple.quarantine "/Applications/Kumohane AI.app"
```
</details>

<details>
<summary><b>Verifique o download</b></summary>

Cada versão inclui `SHA256SUMS.txt`, gerado pela compilação na nuvem. Para conferir se um arquivo foi mesmo compilado a partir deste código-fonte no GitHub e não foi trocado depois, instale o [GitHub CLI](https://cli.github.com) e execute:

```bash
gh attestation verify KumohaneAI-3.0.2-Windows-x64-Setup.exe --repo Timmy5818/kumohane-ai
```
</details>

<a name="chat-window"></a>

# Janela de chat

<img src="docs/screenshots/pt/chat-dark.png" width="860" alt="Janela de chat no modo escuro">

| Abra por | O que acontece |
|---|---|
| Clicando no ícone do app, ou abrindo o app de novo enquanto ele está em execução | Abre a janela de chat |
| O atalho global **⌥Space** (Windows: **Alt+Space**) | Traz a janela de chat a partir de qualquer app; você pode mudar as teclas |
| Clicando com o botão esquerdo no ícone do Kumohane AI na barra de menus (barra de tarefas) | Abre a **Pergunta Rápida** no meio da tela |
| Clicando no pet de desktop | Abre a **Pergunta Rápida** acima do personagem |

* **Digitação**: entrada de várias linhas que pode ser expandida, imagens e arquivos (botão ＋, arrastar e soltar, colar), comandos de barra (escolha com ↑↓), entrada por voz
* **Respostas**: texto em streaming, Markdown, tabelas, código com realce de sintaxe e botão de copiar, as ferramentas que a IA está usando, um botão de parar. Toda resposta pode ser **copiada** como Markdown, **gerada de novo** ou **lida em voz alta**, e você pode **editar** sua própria mensagem e reenviá-la
* **Permissões**: quando a IA quer editar um arquivo ou executar um comando, um cartão pede que você escolha **Permitir**, **Negar** ou **Permitir neste chat**. Você também pode seguir as próprias configurações de permissão do Claude Code
* **Conversas**: agrupadas por projeto, chats fixados no topo, renomear, excluir (com confirmação), pesquisar, abrir em nova janela, pesquisar dentro de um chat. Um chat abre na mensagem mais recente e carrega as mais antigas conforme você rola para cima
* **Linha de status** acima da entrada: quanto do contexto está em uso, pasta do projeto, modelo atual e quanto tempo esta rodada levou
* **Pastas de projeto**: um novo chat usa a última pasta e lembra as cinco mais recentes
* **Painel do Git**: arquivos alterados, staging, diffs, commit, branches, pull e push (pastas locais)

<img src="docs/screenshots/pt/new-chat.png" width="860" alt="Iniciando um novo chat: escolha uma IA e uma pasta de projeto">

<a name="supported-ai-tools"></a>

# Ferramentas de IA compatíveis

Adicione fontes, renomeie-as e troque seus ícones em **Configurações → Fontes de IA**. A barra lateral agrupa os chats por fonte. Um indicador giratório aparece ao lado dos chats em execução, inclusive os que estão rodando em um terminal. Clique duas vezes em um chat para abri-lo em uma nova janela.

| Fonte | Você precisa de | Chats anteriores | Observações |
|---|---|:---:|---|
| Claude Code | O comando `claude` instalado | ✅ | Troque o modelo, o nível de raciocínio e o modo de permissão |
| GitHub Copilot | Copilot CLI instalado e com login feito | ✅ | |
| Google Antigravity | `agy` instalado e com login feito | ✅ | |
| **SSH remoto** | Um nome de host e um usuário (usa sua configuração de SSH) | ✅ | Executa o Claude Code e outras ferramentas **na máquina remota** ([detalhes](#ssh-remote)) |
| URL de IA | Uma URL compatível com OpenAI e uma chave de API | Chats iniciados no Kumohane AI | Modelos auto-hospedados (Ollama, LM Studio…) ou outros serviços |
| Outro comando | Qualquer ferramenta de linha de comando que fale [ACP](https://agentclientprotocol.com) | Depende da ferramenta | |

* **Seus chats antigos também aparecem.** As conversas que você teve em um terminal são listadas; abra uma e continue de onde parou. Os chats do Copilot e do Antigravity são lidos das próprias ferramentas; clique com o botão direito em uma fonte → **Atualizar** se um chat novo não aparecer.
* **Os nomes ficam sincronizados.** Renomear um chat no Kumohane AI também o renomeia no Claude Code (inclusive em SSH remotos), no Copilot e no Antigravity, e um `/rename` nessas ferramentas aparece aqui em poucos segundos.
* **Excluir** move os registros do Antigravity e do Copilot para a Lixeira.
* **Faça login, logout e instale** cada ferramenta em Configurações → Fontes de IA. Uma janela de Terminal de verdade é aberta para você passar pelo login da própria ferramenta; o Kumohane AI nunca vê sua senha.
* **Chaves de API** ficam guardadas no chaveiro do sistema (Gerenciador de Credenciais do Windows), nunca no arquivo de configurações.

<a name="ssh-remote"></a>

# SSH remoto: converse com a IA no seu servidor

Se você usa o Claude Code em um VPS ou em um servidor de desenvolvimento, pode conversar com ele a partir do seu desktop. Você não precisa de uma sessão de terminal lenta nem de uma interface web no servidor.

<img src="docs/screenshots/pt/settings-ai-sources.png" width="720" alt="Fontes de IA com um SSH remoto">

**Configuração**

1. Confirme que você já consegue se conectar por um terminal, por exemplo `ssh dev@my-vps`. O login por chave é recomendado; o Kumohane AI usa sua configuração normal de SSH (`~/.ssh/config`, chaves, agente) e nunca pede nem guarda senhas.
2. No servidor, instale a ferramenta de IA (por exemplo `claude`) e faça login uma vez.
3. No Kumohane AI, abra **Configurações → Fontes de IA → Adicionar → SSH remoto**. Digite o host (`user@host`, ou um alias `Host` da sua configuração de SSH). Se você precisar de um **host de salto** (jump host), preencha esse campo também.
4. O servidor aparece na barra lateral com seus próprios chats. Em novos chats, você escolhe uma pasta de projeto **no servidor**.

**O que você ganha**

* A IA roda **no servidor** e edita arquivos **lá**, como se você tivesse entrado via SSH e iniciado o `claude` você mesmo.
* Seus chats anteriores nesse servidor são listados, e você pode renomeá-los e continuá-los.
* Cartões de permissão, troca de modelo, anexos e a Pergunta Rápida funcionam do mesmo jeito que com uma ferramenta local.
* O login na ferramenta do servidor pode ser iniciado em Configurações → Fontes de IA; ele abre um Terminal com a sessão SSH para você.
* Se a conexão falhar, a fonte mostra o erro do SSH para você saber o que corrigir.

<a name="quick-ask"></a>

# Pergunta Rápida

<img src="docs/screenshots/pt/quick-ask.png" width="520" alt="Pergunta Rápida">

Clique no ícone da barra de menus (barra de tarefas) ou no pet de desktop e uma barra de entrada translúcida no estilo da Siri aparece:

* Perguntas longas quebram a linha automaticamente, até cinco linhas, e depois rolam dentro da caixa
* Uma linha abaixo da caixa mostra para qual IA e qual chat a pergunta vai. Nas configurações, você pode fixá-la em uma conversa ou iniciar um novo chat a cada vez com uma IA e uma pasta de projeto escolhidas
* Anexe imagens ou arquivos; "Colar" só aparece quando a área de transferência tem uma imagem ou um arquivo
* Quando a resposta chega, o painel se move para a parte superior central da tela. Clique no botão de expandir para continuar na janela de chat completa
* Clicar fora fecha o painel, exceto enquanto a IA ainda está pensando. Se a IA precisar de permissão, ele aparece de novo

<a name="settings"></a>

# Configurações

Tudo fica em uma só barra lateral: **Geral** no topo, depois as seções **Chat** e **Pet de desktop**, e por fim **Sobre**.

| Geral | Aparência |
|:---:|:---:|
| <img src="docs/screenshots/pt/settings-general.png" width="420" alt="Geral"> | <img src="docs/screenshots/pt/settings-appearance.png" width="420" alt="Aparência"> |
| Iniciar com o sistema, abrir o chat ao iniciar, tamanho da interface, efeito de vidro, idioma, exportar e importar todas as configurações | 12 esquemas de cores compartilhados por todas as janelas, largura do chat, fontes, altura de linha, imagem de fundo |
| **Modelo e permissões** | **Pergunta Rápida** |
| <img src="docs/screenshots/pt/settings-model.png" width="420" alt="Modelo e permissões"> | <img src="docs/screenshots/pt/settings-quick-ask.png" width="420" alt="Configurações da Pergunta Rápida"> |
| Modelo padrão, nível de raciocínio, modo de permissão | Para onde vão as perguntas, onde o painel aparece, animação |
| **Atalhos e voz** | **Backup de chats** |
| <img src="docs/screenshots/pt/settings-shortcuts.png" width="420" alt="Atalhos e voz"> | <img src="docs/screenshots/pt/settings-backup.png" width="420" alt="Backup de chats"> |
| Atalho para abrir o chat, Enter ou ⌘Enter para enviar, idioma da entrada por voz | Exportar e importar todas as configurações de chat, **opcionalmente incluindo as chaves de API** (guarde esse arquivo em local seguro) |

**Efeito de vidro**: o *Liquid Glass completo* refrata o que está atrás dele, como na Siri AI. O *vidro fosco* apenas desfoca e usa menos memória; no macOS, ele passa a usar os controles nativos e opacos do sistema. Ao mudar essa opção, o app pergunta antes de reabrir as janelas, para que uma resposta em andamento não seja interrompida.

No macOS, interruptores, menus e pop-ups são os controles do próprio sistema. No Windows, o mesmo layout é desenhado pelo app, com uma barra de título no estilo do novo Bloco de Notas e do Explorador de Arquivos:

<img src="docs/screenshots/pt/windows-settings.png" width="640" alt="Configurações no Windows">

**Idiomas**: English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский, Tiếng Việt, Bahasa Indonesia, Bahasa Melayu, Filipino, ไทย, ខ្មែរ, မြန်မာ, हिन्दी, বাংলা, العربية, اردو.

<a name="desktop-pet"></a>

# Pet de desktop (opcional)

> [!TIP]
> O pet de desktop é um **componente opcional**. Desmarque "Pet de desktop" na instalação e o app será apenas um app de chat de IA. Você pode adicionar o pet depois executando o instalador de novo.

Um pequeno personagem vive no canto da sua área de trabalho e muda o que está fazendo de acordo com a sua IA: trabalhando enquanto a IA pensa ou usa ferramentas, feliz quando ela termina, dormindo quando não há ninguém por perto.

<div align="center">
<img src="packs/goku/preview/working.webp" width="200" alt="Trabalhando"> <img src="packs/goku/preview/happy.webp" width="200" alt="Feliz"> <img src="packs/goku/preview/sleeping.webp" width="200" alt="Dormindo">
</div>

| Ação | Resultado |
|---|---|
| Clicar com o botão esquerdo no personagem | Abre a Pergunta Rápida (só pet: diz uma fala) |
| Arrastar | Move o personagem (com "encaixar à direita" ativado, ele volta para a borda direita) |
| Clicar com o botão direito, ou clicar no ícone da bandeja | Abre o menu |

| Trabalhando | Feliz | Dormindo | Esperando | Ocioso |
|:---:|:---:|:---:|:---:|:---:|
| <img src="packs/goku/preview/working.webp" width="130"> | <img src="packs/goku/preview/happy.webp" width="130"> | <img src="packs/goku/preview/sleeping.webp" width="130"> | <img src="packs/goku/preview/waiting.webp" width="130"> | <img src="packs/goku/preview/idle.webp" width="130"> |
| A IA está em execução | Normal, ou acabou de terminar | Nenhuma IA por 30 min, ou nenhuma entrada por 15 min | A IA está esperando por você | Definido manualmente |

Esses são os padrões; mude-os em "Quando mostrar" ou adicione seus próprios estados. O personagem incluído é o **Goku** (`packs/goku/`); o app em si não está preso a nenhum personagem.

**Conecte suas ferramentas de IA** em Configurações → Conexões de IA. O pet reage ao Claude Code, ao GitHub Copilot e ao Google Antigravity, inclusive aos chats na janela do Kumohane AI.

| Ferramenta | Onde a notificação é adicionada | Observações |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | |
| GitHub Copilot | `~/.copilot/hooks/kintoun.json` | Copilot CLI |
| Google Antigravity | `~/.gemini/config/hooks.json` | App, IDE e CLI; sem evento de "esperando por você" |

Apenas uma única palavra, como "pensando" ou "pronto", é registrada. **Suas conversas nunca são lidas.** As configurações existentes são mantidas e recebem backup antes de qualquer alteração. Desativar remove as notificações (desative antes de apagar o app do macOS; o desinstalador do Windows faz isso por você).

**Use seu próprio personagem**: substitua um estado ou importe um conjunto inteiro de uma pasta ou de um ZIP em Configurações → Personagem e estados. WebP animado, APNG, GIF ou PNG estático com fundo transparente; quadrado, 256–1024 px; 1–8 s. A janela de importação traz passos, prompts e arquivos de exemplo para criar animações com IA.

### Na janela do chat

Ative Ajustes → Pet do chat e o personagem fica num canto da janela do chat, acompanhando a IA: trabalhando, esperando você, pronto. Ele tem o próprio espaço, então nunca cobre a conversa nem a caixa de texto, e some nas conversas novas.

<div align="center">
<img src="docs/screenshots/pt/chat-pet.png" width="860" alt="O personagem no canto da janela do chat">
</div>

### Capturas de tela do pet

| Personagem e estados | Aparência e posição |
|:---:|:---:|
| <img src="docs/screenshots/pt/pet-characters.png" width="420" alt="Personagem e estados"> | <img src="docs/screenshots/pt/pet-position.png" width="420" alt="Aparência e posição"> |
| **Quando mostrar** | **Falas** |
| <img src="docs/screenshots/pt/pet-when.png" width="420" alt="Quando mostrar"> | <img src="docs/screenshots/pt/pet-lines.png" width="420" alt="Falas"> |
| **Conexões de IA** | **Pet do chat** |
| <img src="docs/screenshots/pt/settings-ai-connections.png" width="420" alt="Conexões de IA"> | <img src="docs/screenshots/pt/settings-chat-pet.png" width="420" alt="Pet do chat"> |

| Feliz | Trabalhando |
|:---:|:---:|
| <img src="docs/screenshots/pt/pet-happy.png" width="300" alt="Feliz"> | <img src="docs/screenshots/pt/pet-working.png" width="300" alt="Trabalhando"> |

*Os balões mostram falas que você pode editar (acima: japonês com uma linha em português embaixo). As falas do personagem incluído são em japonês, com tradução no idioma da interface (só japonês quando a interface está em japonês).*

<a name="upgrading"></a>

# Atualizando do 筋斗雲 / Kintoun

O Kumohane AI se chamava **筋斗雲 (Kintoun)**. Instale a nova versão por cima:

* O app antigo é removido automaticamente (o Windows o desinstala; o pkg do Mac apaga o `筋斗雲.app`).
* Suas configurações, chats, personagens e falas são movidos para a nova pasta na primeira vez que você abrir o app.
* A opção "Iniciar com o sistema" é mantida.
* Os links de download antigos e a URL antiga do repositório redirecionam para cá.

<a name="building"></a>

# Compilando a partir do código-fonte

Você precisa do [Rust](https://rustup.rs) 1.92+ e do [Flutter](https://docs.flutter.dev/get-started/install) 3.50:

```bash
git clone https://github.com/Timmy5818/kumohane-ai.git
cd kumohane-ai
(cd app && flutter build macos --release)   # on Windows: flutter build windows --release
cargo run --release
```

Os instaladores de cada versão são compilados na nuvem por `.github/workflows/build.yml`: o `.exe` do Windows (NSIS), o `.msi` (WiX 5) e o zip portátil, além dos arquivos `.dmg` e `.pkg` do Mac. Para gerar um pkg no seu próprio Mac: `tools/setup-mac.sh` (na primeira vez), depois `tools/package.sh`.

<details>
<summary><b>Estrutura do projeto</b></summary>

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

O logotipo é desenhado por `tools/make_logo.swift`; `tools/make_icon.py` gera todos os tamanhos de ícone a partir dele. Se você trabalhar no código com o Claude Code, ele lê o [guia do desenvolvedor](.claude/skills/kintoun-dev/SKILL.md) automaticamente.
</details>

<a name="faq"></a>

# Perguntas frequentes

**O chat diz que o Claude Code não foi encontrado.** Verifique em um terminal se o `claude` funciona e se você fez login. Configurações → Fontes de IA também mostra o status e tem um botão de Fazer login.

**Onde ficam guardados as configurações e os chats?** Windows: `%APPDATA%\KumohaneAI`. macOS: `~/Library/Application Support/KumohaneAI`. O histórico próprio de cada ferramenta (por exemplo `~/.claude`) fica onde está; o Kumohane AI apenas o lê.

**Quero adicionar o pet de desktop depois.** Execute de novo o instalador da mesma versão e marque "Pet de desktop" (`.msi`: Configurações → Aplicativos → Modificar). Seus chats e configurações são mantidos.

**Como desinstalo?** Windows: Configurações → Aplicativos → Desinstalar. macOS: Configurações → Sobre → **Desinstalar…**. Você escolhe se quer manter os chats e as configurações.

**O pet sumiu.** Ícone da bandeja → Voltar para o canto inferior direito. Se ainda não conseguir vê-lo, defina a camada como "Sempre no topo".

<a name="license"></a>

# Licença

O código (`src/`, `app/`, `tools/`, `packaging/`) e o ícone do app (`assets/`) estão sob a licença **MIT**: [LICENSE](LICENSE).

As animações de personagem em `packs/goku/` são uma **obra de fã não oficial e não comercial** e **não estão cobertas pela licença MIT**. Dragon Ball e Son Goku pertencem aos seus detentores de direitos, e este projeto não tem nenhuma ligação com Akira Toriyama, Bird Studio, Shueisha ou Toei Animation. As animações foram geradas com IA e são mantidas separadas do app. Veja [NOTICE.md](NOTICE.md). Detentores de direitos com alguma preocupação, por favor [abram uma issue](https://github.com/Timmy5818/kumohane-ai/issues).

Software de código aberto utilizado: [docs/THIRD_PARTY.md](docs/THIRD_PARTY.md). Roteiro: [docs/PLAN.md](docs/PLAN.md).
