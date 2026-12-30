<div align="center">

<img src="docs/logo.png" width="128" alt="Kumohane AI">

# Kumohane AI

**Une seule fenêtre façon Siri AI pour tous vos outils d'IA.**<br>
Claude Code, GitHub Copilot, Google Antigravity, les outils d'IA de vos serveurs via SSH et toute API compatible OpenAI, dans une app native pour Windows et macOS.

<p>
  <a href="https://github.com/Timmy5818/kumohane-ai/releases/latest"><img alt="Dernière version" src="https://img.shields.io/github/v/release/Timmy5818/kumohane-ai?label=DOWNLOAD&logo=github&style=for-the-badge"></a>
  <img alt="Plateformes" src="https://img.shields.io/badge/Windows%20%7C%20macOS-x64%20%26%20Apple%20silicon-0A84FF?style=for-the-badge">
  <img alt="Langues" src="https://img.shields.io/badge/UI-21%20languages-BF5AF2?style=for-the-badge">
</p>

<p>
Ce README est aussi disponible en :
<a href="./README.md">🇺🇸 English</a> ·
<a href="./README.zh-TW.md">🇹🇼 繁體中文</a> ·
<a href="./README.zh-CN.md">🇨🇳 简体中文</a> ·
<a href="./README.ja-JP.md">🇯🇵 日本語</a> ·
<a href="./README.ko-KR.md">🇰🇷 한국어</a> ·
<a href="./README.es-ES.md">🇪🇸 Español</a> ·
<a href="./README.de-DE.md">🇩🇪 Deutsch</a> ·
<a href="./README.pt-BR.md">🇧🇷 Português</a> ·
<a href="./README.ru-RU.md">🇷🇺 Русский</a>
</p>

<img src="docs/screenshots/fr/chat.png" width="860" alt="La fenêtre de discussion de Kumohane AI">

</div>

---

**Kumohane AI** (雲羽, *« plume de nuage »*) est une app de bureau qui se connecte aux outils d'IA que vous utilisez déjà et les réunit derrière une interface épurée **inspirée de l'apparence et du ressenti de Siri AI** : une fenêtre translucide en Liquid Glass, une barre Question rapide qui s'ouvre n'importe où et des commandes macOS natives.

Elle ne remplace pas vos outils d'IA et ne demande pas de nouveau compte. Elle exécute les outils en ligne de commande `claude`, `copilot` et `agy` que vous avez déjà, sur cet ordinateur ou **sur une machine distante via SSH**, et affiche les conversations, y compris celles que vous avez commencées dans un terminal.

* 💬 **Toutes vos IA dans une seule barre latérale** : Claude Code, GitHub Copilot, Google Antigravity, serveurs SSH, URL compatibles OpenAI
* 🌐 **SSH distant** : discutez avec Claude Code sur votre VPS sans ouvrir de terminal
* ⚡ **Question rapide** : une barre de saisie flottante façon Siri, depuis la barre des menus, un raccourci clavier ou le compagnon de bureau
* 🧠 **Tout ce que fait une app d'IA de bureau** : réponses en streaming, Markdown, tableaux, copie de code, images et fichiers, commandes slash, choix du modèle et du niveau de réflexion, cartes d'autorisation
* 🗂️ **Gestion des conversations** : regroupées par projet, épingler, renommer, supprimer, rechercher, ouvrir dans une nouvelle fenêtre, rechercher dans une discussion
* 🌿 **Panneau Git** : modifications, diffs, commit, branches, pull et push
* 🎨 **Personnalisez-la** : 12 jeux de couleurs, polices et interligne, images d'arrière-plan, Liquid Glass complet ou verre dépoli
* 🐾 **Compagnon de bureau facultatif** qui réagit à ce que fait votre IA ; vous pouvez l'écarter à l'installation
* 🪶 **Légère** : pas de navigateur intégré ; écrite en Rust et Flutter

> [!NOTE]
> Kumohane AI est un projet indépendant. Il **n'est pas affilié à Apple** ; « Siri AI » n'est mentionné que pour décrire le style visuel. Il n'est pas non plus affilié à Anthropic, GitHub, Google ni OpenAI. Leurs noms et logos appartiennent à leurs propriétaires.

# Sommaire <!-- omit in toc -->

- [Téléchargement](#download)
- [Fenêtre de discussion](#chat-window)
- [Outils d'IA pris en charge](#supported-ai-tools)
- [SSH distant : discutez avec l'IA de votre serveur](#ssh-remote)
- [Question rapide](#quick-ask)
- [Réglages](#settings)
- [Compagnon de bureau (facultatif)](#desktop-pet)
- [Mise à niveau depuis 筋斗雲 / Kintoun](#upgrading)
- [Compiler depuis les sources](#building)
- [FAQ](#faq)
- [Licence](#license)

<a name="download"></a>

# Téléchargement

Dernière version : **3.0.2** · [Toutes les versions](https://github.com/Timmy5818/kumohane-ai/releases)

| Votre ordinateur | Fichier |
|---|---|
| Windows 10 / 11 (64 bits) | **[KumohaneAI-3.0.2-Windows-x64-Setup.exe](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Setup.exe)** (programme d'installation) |
| Windows, déploiement par MSI | **[KumohaneAI-3.0.2-Windows-x64.msi](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64.msi)** |
| Windows, sans installation | **[KumohaneAI-3.0.2-Windows-x64-Portable.zip](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-Windows-x64-Portable.zip)** |
| Mac avec puce Apple silicon (M1 ou ultérieur) | **[KumohaneAI-3.0.2-macOS-AppleSilicon.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.pkg)**<br>[KumohaneAI-3.0.2-macOS-AppleSilicon.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-AppleSilicon.dmg) |
| Mac Intel | **[KumohaneAI-3.0.2-macOS-Intel.pkg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.pkg)**<br>[KumohaneAI-3.0.2-macOS-Intel.dmg](https://github.com/Timmy5818/kumohane-ai/releases/download/v3.0.2/KumohaneAI-3.0.2-macOS-Intel.dmg) |

Nécessite macOS 11 ou ultérieur. Vous ne savez pas quel Mac vous avez ? Menu Apple → À propos de ce Mac → regardez « Puce » ou « Processeur ». Sous Windows, utilisez soit le `.exe`, soit le `.msi`, pas les deux : ils s'installent au même endroit.

### Choisir ce qu'il faut installer

Le programme d'installation vous laisse choisir **Fenêtre de discussion IA**, **Compagnon de bureau** ou les deux. Vous pourrez ajouter ou retirer l'un ou l'autre plus tard.

| Programme d'installation | Comment choisir | Pour modifier plus tard |
|---|---|---|
| `.exe` | Choisissez une langue, puis cochez ce que vous voulez | Relancez le programme d'installation |
| `.msi` | « Custom Setup » : réglez la partie dont vous ne voulez pas sur « Entire feature will be unavailable » (en anglais uniquement) | Paramètres → Applications → Kumohane AI → Modifier |
| `.pkg` | Cochez ce que vous voulez sur la page illustrée | Relancez le pkg |
| `.dmg` | Installe tout : faites glisser l'app dans Applications | Lancez le pkg |

Si vous n'installez que la fenêtre de discussion, rien concernant le compagnon n'apparaît dans les menus ni dans les réglages. La barre latérale des réglages garde une seule entrée « Installer le compagnon de bureau » qui renvoie vers la page de téléchargement.

<details>
<summary><b>Installer sur de nombreux ordinateurs Windows</b></summary>

```bat
start /wait KumohaneAI-3.0.2-Windows-x64-Setup.exe /S /PET=0 /UILANG=fr
msiexec /i KumohaneAI-3.0.2-Windows-x64.msi /qn ADDLOCAL=Core,Chat
```

Aucune fenêtre ne s'affiche. `/PET=0` exclut le compagnon de bureau, `/CHAT=0` la fenêtre de discussion, et `/UILANG=` fixe la langue du premier lancement. Le code de sortie 0 signifie que tout s'est bien passé. L'app est installée pour l'utilisateur qui exécute la commande.
</details>

### Avertissements au premier lancement

L'app n'est pas signée avec un certificat de développeur payant, le système affiche donc un avertissement la première fois.

<details>
<summary><b>Windows : « Windows a protégé votre ordinateur »</b></summary>

Cliquez sur **Informations complémentaires** → **Exécuter quand même**. L'installation concerne uniquement l'utilisateur actuel et ne nécessite pas de droits d'administrateur.
</details>

<details>
<summary><b>macOS : « impossible d'ouvrir » ou « développeur non identifié »</b></summary>

1. Clic droit sur le pkg → **Ouvrir** → de nouveau **Ouvrir**.
2. Toujours bloqué ? Réglages Système → Confidentialité et sécurité, faites défiler jusqu'au programme d'installation et cliquez sur **Ouvrir quand même**.

Si l'app installée ne s'ouvre pas, exécutez ceci dans Terminal :

```bash
xattr -dr com.apple.quarantine "/Applications/Kumohane AI.app"
```
</details>

<details>
<summary><b>Vérifier le téléchargement</b></summary>

Chaque version inclut `SHA256SUMS.txt`, généré par la compilation dans le cloud. Pour vérifier qu'un fichier a bien été compilé à partir de ce code source sur GitHub et n'a pas été remplacé ensuite, installez [GitHub CLI](https://cli.github.com) et exécutez :

```bash
gh attestation verify KumohaneAI-3.0.2-Windows-x64-Setup.exe --repo Timmy5818/kumohane-ai
```
</details>

<a name="chat-window"></a>

# Fenêtre de discussion

<img src="docs/screenshots/fr/chat-dark.png" width="860" alt="Fenêtre de discussion en mode sombre">

| Pour l'ouvrir | Ce qui se passe |
|---|---|
| Cliquez sur l'icône de l'app, ou rouvrez l'app pendant qu'elle tourne | Ouvre la fenêtre de discussion |
| Le raccourci global **⌥Space** (Windows : **Alt+Space**) | Affiche la fenêtre de discussion depuis n'importe quelle app ; les touches sont modifiables |
| Clic gauche sur l'icône Kumohane AI dans la barre des menus (barre des tâches) | Ouvre **Question rapide** au centre de l'écran |
| Cliquez sur le compagnon de bureau | Ouvre **Question rapide** au-dessus du personnage |

* **Saisie** : saisie multiligne extensible, images et fichiers (bouton ＋, glisser-déposer, coller), commandes slash (choix avec ↑↓), saisie vocale
* **Réponses** : texte en streaming, Markdown, tableaux, code avec coloration syntaxique et bouton de copie, les outils utilisés par l'IA, un bouton d'arrêt. Chaque réponse peut être **copiée** en Markdown, **régénérée** ou **lue à voix haute**, et vous pouvez **modifier** votre propre message et le renvoyer
* **Autorisations** : quand l'IA veut modifier un fichier ou lancer une commande, une carte vous propose **Autoriser**, **Refuser** ou **Autoriser pour cette discussion**. Vous pouvez aussi suivre les réglages d'autorisation de Claude Code lui-même
* **Conversations** : regroupées par projet, discussions épinglées en haut, renommer, supprimer (avec confirmation), rechercher, ouvrir dans une nouvelle fenêtre, rechercher dans une discussion. Une discussion s'ouvre sur le dernier message et charge les plus anciens à mesure que vous remontez
* **Ligne d'état** au-dessus de la saisie : contexte utilisé, dossier du projet, modèle actuel et durée de ce tour
* **Dossiers de projet** : une nouvelle discussion utilise le dernier dossier et mémorise les cinq plus récents
* **Panneau Git** : fichiers modifiés, indexation, diffs, commit, branches, pull et push (dossiers locaux)

<img src="docs/screenshots/fr/new-chat.png" width="860" alt="Démarrer une nouvelle discussion : choisir une IA et un dossier de projet">

<a name="supported-ai-tools"></a>

# Outils d'IA pris en charge

Ajoutez des sources, renommez-les et changez leurs icônes dans **Réglages → Sources d'IA**. La barre latérale regroupe les discussions par source. Un indicateur de chargement s'affiche à côté des discussions en cours, y compris celles qui tournent dans un terminal. Double-cliquez sur une discussion pour l'ouvrir dans une nouvelle fenêtre.

| Source | Il vous faut | Discussions antérieures | Remarques |
|---|---|:---:|---|
| Claude Code | La commande `claude` installée | ✅ | Choix du modèle, du niveau de réflexion et du mode d'autorisation |
| GitHub Copilot | Copilot CLI installé et connecté | ✅ | |
| Google Antigravity | `agy` installé et connecté | ✅ | |
| **SSH distant** | Un nom d'hôte et un utilisateur (utilise votre configuration SSH) | ✅ | Exécute Claude Code et d'autres outils **sur la machine distante** ([détails](#ssh-remote)) |
| URL d'IA | Une URL compatible OpenAI et une clé d'API | Discussions lancées dans Kumohane AI | Modèles auto-hébergés (Ollama, LM Studio…) ou autres services |
| Autre commande | Tout outil en ligne de commande qui parle [ACP](https://agentclientprotocol.com) | Selon l'outil | |

* **Vos anciennes discussions apparaissent aussi.** Les conversations menées dans un terminal sont listées ; ouvrez-en une et reprenez là où vous en étiez. Les discussions Copilot et Antigravity sont lues depuis les outils eux-mêmes ; faites un clic droit sur une source → **Actualiser** si une nouvelle n'apparaît pas.
* **Les changements de nom restent synchronisés.** Renommer une discussion dans Kumohane AI la renomme dans Claude Code (y compris en SSH distant), Copilot et Antigravity, et `/rename` dans ces outils apparaît ici en quelques secondes.
* **Supprimer** déplace les enregistrements Antigravity et Copilot vers la Corbeille.
* **Connectez-vous, déconnectez-vous et installez** chaque outil depuis Réglages → Sources d'IA. Une vraie fenêtre de Terminal s'ouvre pour que vous passiez par la connexion propre à l'outil ; Kumohane AI ne voit jamais votre mot de passe.
* Les **clés d'API** sont conservées dans le trousseau du système (Gestionnaire d'identification de Windows), jamais dans le fichier de réglages.

<a name="ssh-remote"></a>

# SSH distant : discutez avec l'IA de votre serveur

Si vous utilisez Claude Code sur un VPS ou un serveur de développement, vous pouvez discuter avec lui depuis votre bureau. Pas besoin d'une session de terminal lente ni d'une interface web sur le serveur.

<img src="docs/screenshots/fr/settings-ai-sources.png" width="720" alt="Sources d'IA avec un SSH distant">

**Configuration**

1. Vérifiez que vous pouvez déjà vous connecter depuis un terminal, par ex. `ssh dev@my-vps`. La connexion par clé est recommandée ; Kumohane AI utilise votre configuration SSH habituelle (`~/.ssh/config`, clés, agent) et ne demande ni ne stocke jamais de mot de passe.
2. Sur le serveur, installez l'outil d'IA (par exemple `claude`) et connectez-vous une fois.
3. Dans Kumohane AI, ouvrez **Réglages → Sources d'IA → Ajouter → SSH distant**. Saisissez l'hôte (`user@host`, ou un alias `Host` de votre configuration SSH). Si vous avez besoin d'un **hôte de rebond**, remplissez aussi ce champ.
4. Le serveur apparaît dans la barre latérale avec ses propres discussions. Les nouvelles discussions vous laissent choisir un dossier de projet **sur le serveur**.

**Ce que vous obtenez**

* L'IA s'exécute **sur le serveur** et modifie les fichiers **là-bas**, comme si vous vous étiez connecté en SSH et aviez lancé `claude` vous-même.
* Vos discussions antérieures sur ce serveur sont listées, et vous pouvez les renommer et les poursuivre.
* Les cartes d'autorisation, le choix du modèle, les pièces jointes et Question rapide fonctionnent comme avec un outil local.
* La connexion à l'outil sur le serveur peut être lancée depuis Réglages → Sources d'IA ; un Terminal s'ouvre avec la session SSH pour vous.
* Si la connexion échoue, la source affiche l'erreur SSH pour que vous sachiez quoi corriger.

<a name="quick-ask"></a>

# Question rapide

<img src="docs/screenshots/fr/quick-ask.png" width="520" alt="Question rapide">

Cliquez sur l'icône de la barre des menus (barre des tâches) ou sur le compagnon de bureau, et une barre de saisie translucide façon Siri apparaît :

* Les longues questions passent automatiquement à la ligne, jusqu'à cinq lignes, puis défilent dans la zone
* Une ligne sous la zone indique à quelle IA et à quelle discussion la question est envoyée. Dans les réglages, vous pouvez l'épingler à une conversation, ou démarrer une nouvelle discussion à chaque fois avec une IA et un dossier de projet choisis
* Joignez des images ou des fichiers ; « Coller » n'apparaît que lorsque le presse-papiers contient une image ou un fichier
* Quand la réponse arrive, le panneau se place en haut au centre de l'écran. Cliquez sur le bouton d'agrandissement pour continuer dans la fenêtre de discussion complète
* Un clic à l'extérieur la ferme, sauf pendant que l'IA réfléchit encore. Si l'IA a besoin d'une autorisation, elle réapparaît

<a name="settings"></a>

# Réglages

Tout se trouve dans une seule barre latérale : **Général** en haut, puis les sections **Discussion** et **Compagnon de bureau**, puis **À propos**.

| Général | Apparence |
|:---:|:---:|
| <img src="docs/screenshots/fr/settings-general.png" width="420" alt="Général"> | <img src="docs/screenshots/fr/settings-appearance.png" width="420" alt="Apparence"> |
| Lancer à l'ouverture de session, ouvrir la discussion à l'ouverture de session, taille de l'interface, effet de verre, langue, exporter et importer tous les réglages | 12 jeux de couleurs communs à toutes les fenêtres, largeur de la discussion, polices, interligne, image d'arrière-plan |
| **Modèle et autorisations** | **Question rapide** |
| <img src="docs/screenshots/fr/settings-model.png" width="420" alt="Modèle et autorisations"> | <img src="docs/screenshots/fr/settings-quick-ask.png" width="420" alt="Réglages de Question rapide"> |
| Modèle par défaut, niveau de réflexion, mode d'autorisation | Où vont les questions, où apparaît le panneau, animation |
| **Raccourcis et voix** | **Sauvegarde des discussions** |
| <img src="docs/screenshots/fr/settings-shortcuts.png" width="420" alt="Raccourcis et voix"> | <img src="docs/screenshots/fr/settings-backup.png" width="420" alt="Sauvegarde des discussions"> |
| Raccourci pour ouvrir la discussion, envoi avec Entrée ou ⌘Entrée, langue de la saisie vocale | Exporter et importer tous les réglages de discussion, **avec les clés d'API en option** (conservez ce fichier en lieu sûr) |

**Effet de verre** : le *Liquid Glass complet* réfracte ce qui se trouve derrière, comme Siri AI. Le *verre dépoli* se contente de le flouter et consomme moins de mémoire ; sous macOS, il passe aux commandes natives et opaques du système. Le changement demande confirmation avant de rouvrir les fenêtres, pour ne pas interrompre une réponse en cours.

Sous macOS, les interrupteurs, menus et fenêtres contextuelles sont les commandes du système. Sous Windows, la même disposition est dessinée par l'app, avec une barre de titre dans le style du nouveau Bloc-notes et de l'Explorateur de fichiers :

<img src="docs/screenshots/fr/windows-settings.png" width="640" alt="Réglages sous Windows">

**Langues** : English, 繁體中文, 简体中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский, Tiếng Việt, Bahasa Indonesia, Bahasa Melayu, Filipino, ไทย, ខ្មែរ, မြန်မာ, हिन्दी, বাংলা, العربية, اردو.

<a name="desktop-pet"></a>

# Compagnon de bureau (facultatif)

> [!TIP]
> Le compagnon de bureau est un **composant facultatif**. Décochez « Compagnon de bureau » à l'installation et l'app devient une simple app de discussion IA. Vous pourrez ajouter le compagnon plus tard en relançant le programme d'installation.

Un petit personnage vit dans un coin de votre bureau et change d'activité selon votre IA : il travaille pendant que l'IA réfléchit ou utilise des outils, se réjouit quand elle a fini et s'endort quand personne n'est là.

<div align="center">
<img src="packs/goku/preview/working.webp" width="200" alt="Au travail"> <img src="packs/goku/preview/happy.webp" width="200" alt="Content"> <img src="packs/goku/preview/sleeping.webp" width="200" alt="Endormi">
</div>

| Action | Résultat |
|---|---|
| Clic gauche sur le personnage | Ouvre Question rapide (compagnon seul : dit une réplique) |
| Glisser | Le déplace (avec « aimanter à droite » activé, il revient au bord droit) |
| Clic droit, ou clic sur l'icône de la zone de notification | Ouvre le menu |

| Au travail | Content | Endormi | En attente | Au repos |
|:---:|:---:|:---:|:---:|:---:|
| <img src="packs/goku/preview/working.webp" width="130"> | <img src="packs/goku/preview/happy.webp" width="130"> | <img src="packs/goku/preview/sleeping.webp" width="130"> | <img src="packs/goku/preview/waiting.webp" width="130"> | <img src="packs/goku/preview/idle.webp" width="130"> |
| L'IA est en cours d'exécution | Normal, ou vient de terminer | Aucune IA depuis 30 min, ou aucune saisie depuis 15 min | L'IA vous attend | Réglé à la main |

Ce sont les valeurs par défaut ; modifiez-les dans « Quand afficher », ou ajoutez vos propres états. Le personnage fourni est **Goku** (`packs/goku/`) ; l'app elle-même n'est liée à aucun personnage.

**Connectez vos outils d'IA** dans Réglages → Connexions d'IA. Le compagnon réagit à Claude Code, GitHub Copilot et Google Antigravity, y compris aux discussions de la fenêtre Kumohane AI.

| Outil | Où la notification est ajoutée | Remarques |
|---|---|---|
| Claude Code | `~/.claude/settings.json` | |
| GitHub Copilot | `~/.copilot/hooks/kintoun.json` | Copilot CLI |
| Google Antigravity | `~/.gemini/config/hooks.json` | App, IDE et CLI ; pas d'événement « vous attend » |

Seul un mot, comme « réflexion » ou « terminé », est enregistré. **Vos conversations ne sont jamais lues.** Les réglages existants sont conservés et sauvegardés avant toute modification. La désactivation supprime les notifications (désactivez-la avant de supprimer l'app macOS ; le programme de désinstallation Windows s'en charge pour vous).

**Utilisez votre propre personnage** : remplacez un état, ou importez un ensemble complet depuis un dossier ou un ZIP dans Réglages → Personnage et états. WebP animé, APNG, GIF ou PNG fixe à fond transparent ; carré, 256–1024 px ; 1–8 s. La fenêtre d'importation comprend des étapes, des prompts et des fichiers d'exemple pour créer des animations avec l'IA.

### Dans la fenêtre de chat

Activez Réglages → Mini-compagnon et le personnage s'installe dans un coin de la fenêtre de chat et suit l'IA : au travail, en attente de votre réponse, terminé. Il a sa propre place : il ne cache jamais la conversation ni la zone de saisie, et il est masqué dans les nouvelles conversations.

<div align="center">
<img src="docs/screenshots/fr/chat-pet.png" width="860" alt="Le personnage dans un coin de la fenêtre de chat">
</div>

### Captures d'écran du compagnon

| Personnage et états | Apparence et position |
|:---:|:---:|
| <img src="docs/screenshots/fr/pet-characters.png" width="420" alt="Personnage et états"> | <img src="docs/screenshots/fr/pet-position.png" width="420" alt="Apparence et position"> |
| **Quand afficher** | **Répliques** |
| <img src="docs/screenshots/fr/pet-when.png" width="420" alt="Quand afficher"> | <img src="docs/screenshots/fr/pet-lines.png" width="420" alt="Répliques"> |
| **Connexions IA** | **Mini-compagnon** |
| <img src="docs/screenshots/fr/settings-ai-connections.png" width="420" alt="Connexions IA"> | <img src="docs/screenshots/fr/settings-chat-pet.png" width="420" alt="Mini-compagnon"> |

| Content | Au travail |
|:---:|:---:|
| <img src="docs/screenshots/fr/pet-happy.png" width="300" alt="Content"> | <img src="docs/screenshots/fr/pet-working.png" width="300" alt="Au travail"> |

*Les bulles affichent des répliques modifiables (ci-dessus : japonais avec une ligne en français dessous). Les répliques du personnage fourni sont en japonais, avec une traduction dans la langue de l'interface (japonais seul si l'interface est en japonais).*

<a name="upgrading"></a>

# Mise à niveau depuis 筋斗雲 / Kintoun

Kumohane AI s'appelait auparavant **筋斗雲 (Kintoun)**. Installez la nouvelle version par-dessus :

* L'ancienne app est supprimée automatiquement (Windows la désinstalle ; le pkg Mac supprime `筋斗雲.app`).
* Vos réglages, discussions, personnages et répliques sont déplacés vers le nouveau dossier à la première ouverture.
* « Lancer à l'ouverture de session » est conservé.
* Les anciens liens de téléchargement et l'ancienne URL du dépôt redirigent ici.

<a name="building"></a>

# Compiler depuis les sources

Il vous faut [Rust](https://rustup.rs) 1.92+ et [Flutter](https://docs.flutter.dev/get-started/install) 3.50 :

```bash
git clone https://github.com/Timmy5818/kumohane-ai.git
cd kumohane-ai
(cd app && flutter build macos --release)   # on Windows: flutter build windows --release
cargo run --release
```

Les programmes d'installation des versions sont compilés dans le cloud par `.github/workflows/build.yml` : le `.exe` (NSIS), le `.msi` (WiX 5) et le zip portable pour Windows, ainsi que les fichiers `.dmg` et `.pkg` pour Mac. Pour créer un pkg sur votre propre Mac : `tools/setup-mac.sh` (la première fois), puis `tools/package.sh`.

<details>
<summary><b>Structure du projet</b></summary>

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

Le logo est dessiné par `tools/make_logo.swift` ; `tools/make_icon.py` en tire toutes les tailles d'icône. Si vous travaillez sur le code avec Claude Code, il lit automatiquement le [guide du développeur](.claude/skills/kintoun-dev/SKILL.md).
</details>

<a name="faq"></a>

# FAQ

**La discussion indique que Claude Code est introuvable.** Vérifiez dans un terminal que `claude` fonctionne et que vous êtes connecté. Réglages → Sources d'IA affiche aussi l'état et propose un bouton Se connecter.

**Où sont stockés les réglages et les discussions ?** Windows : `%APPDATA%\KumohaneAI`. macOS : `~/Library/Application Support/KumohaneAI`. L'historique propre à chaque outil (par exemple `~/.claude`) reste où il est ; Kumohane AI se contente de le lire.

**Je veux ajouter le compagnon de bureau plus tard.** Relancez le programme d'installation de la même version et cochez « Compagnon de bureau » (`.msi` : Paramètres → Applications → Modifier). Vos discussions et réglages sont conservés.

**Comment désinstaller ?** Windows : Paramètres → Applications → Désinstaller. macOS : Réglages → À propos → **Désinstaller…**. Vous choisissez de garder ou non vos discussions et réglages.

**Le compagnon a disparu.** Icône de la zone de notification → Revenir en bas à droite. Si vous ne le voyez toujours pas, réglez le calque sur « Toujours au premier plan ».

<a name="license"></a>

# Licence

Le code (`src/`, `app/`, `tools/`, `packaging/`) et l'icône de l'app (`assets/`) sont sous licence **MIT** : [LICENSE](LICENSE).

Les animations du personnage dans `packs/goku/` sont une **création de fan non officielle et non commerciale** et **ne sont pas couvertes par la licence MIT**. Dragon Ball et Son Goku appartiennent à leurs ayants droit, et ce projet n'a aucun lien avec Akira Toriyama, Bird Studio, Shueisha ou Toei Animation. Les animations ont été générées par IA et sont tenues à l'écart de l'app. Voir [NOTICE.md](NOTICE.md). Ayants droit ayant des préoccupations, merci d'[ouvrir une issue](https://github.com/Timmy5818/kumohane-ai/issues).

Logiciels open source utilisés : [docs/THIRD_PARTY.md](docs/THIRD_PARTY.md). Feuille de route : [docs/PLAN.md](docs/PLAN.md).
