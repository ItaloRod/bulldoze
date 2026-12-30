# 🚜 Bulldoze 3.6 — Glassmorphic Desktop Shell for Linux

[![Wayland](https://img.shields.io/badge/Wayland-Hyprland-0055FF.svg?logo=wayland&logoColor=white)](https://hyprland.org)
[![Quickshell](https://img.shields.io/badge/Framework-Quickshell-FF4081.svg)](https://quickshell.org/)
[![Qt](https://img.shields.io/badge/Qt6-QML-41CD52.svg?logo=qt&logoColor=white)](https://www.qt.io/)
[![Arch Linux](https://img.shields.io/badge/OS-Arch_Linux-1793D1.svg?logo=archlinux&logoColor=white)](https://archlinux.org)
[![License: GPL v3](https://img.shields.io/badge/License-GPLv3-blue.svg)](LICENSE)

**Bulldoze 3.6** é um projeto de desktop shell para Linux, desenvolvido com **QtQuick / QML** e integrado ao ecossistema **Wayland**. O projeto é pensado principalmente para **Arch Linux** e **Hyprland**, com foco em uma interface moderna, modular e altamente personalizável.

Na área de trabalho, clique em **Buscar** para abrir aplicativos, em **Controles** junto ao relógio para ajustar o sistema ou no **sino** para rever avisos. Em telas estreitas, procure a lupa e o símbolo de ajustes ao lado do relógio.

Consulte a [proposta ilustrada](docs/bulldoze-3.6.pdf), o [sistema de design](docs/design.md) e os [resultados da validação](docs/validacao-3.6.md).

> **Nota sobre o escopo:** nomes de projetos, softwares, serviços, lojas e tecnologias de terceiros mencionados neste README são referências a dependências, integrações ou formatos compatíveis. O projeto Bulldoze não é afiliado, patrocinado ou endossado por esses projetos, salvo indicação expressa em seus respectivos canais oficiais.

---

## 📑 Sumário

- [🌟 Recursos](#-recursos)
- [🎨 Design e Interface](#-design-e-interface)
- [🕹️ Integração com Jogos](#️-integração-com-jogos)
- [🌌 Wallpapers](#-wallpapers)
- [🔒 Lock Screen e Greeter](#-lock-screen-e-greeter)
- [📦 Requisitos](#-requisitos)
- [🚀 Instalação](#-instalação)
- [⌨️ Atalhos](#️-atalhos)
- [🔌 IPC](#-ipc)
- [📂 Estrutura](#-estrutura)
- [⚖️ Licença e Terceiros](#️-licença-e-terceiros)
- [⚠️ Avisos](#️-avisos)

---

## 🌟 Recursos

| Componente | Arquivo / Área | Descrição |
| :--- | :--- | :--- |
| **Dynamic Islands** | `shell.qml`, `components/` | Ilhas e pílulas flutuantes superiores, inferiores e laterais com Liquid Glass. |
| **Busca** | `components/Spotlight.qml` | Aplicativos locais, pesquisa no Firefox e comandos de terminal. |
| **Controles** | `components/views/LauncherBarView.qml`, `components/views/ControlsPage.qml` | Estado de conexões, som, personalização, calendário, perfil e acessibilidade. |
| **Bandeja e áreas de trabalho** | `components/views/TrayBarView.qml`, `components/WorkspacePills.qml` | Ícones, menu de aplicativos da bandeja e áreas numeradas com acesso ao chat. |
| **Gaming Hub** | `components/views/GamingSettingsBarView.qml`, `modules/Gaming.qml` | Configurações para o wrapper de jogos e ferramentas externas. |
| **Wallpaper Manager** | `components/views/LauncherBarView.qml`, `modules/WallpaperEngine.qml` | Interface para wallpapers gerenciados por ferramentas externas. |
| **Notificações** | `components/NotificationCenter.qml` | Exibição e histórico de notificações. |
| **Volume** | `components/views/VolumeControl.qml`, `components/views/AudioBarView.qml` | Controle horizontal na ilha e indicador lateral para as teclas de volume. |
| **Lock Screen** | `components/LockScreen.qml` | Tela de bloqueio flutuante centralizada com Liquid Glass. |
| **Greeter** | `greeter.qml`, `components/Greeter.qml` | Interface de login destinada à integração com `greetd`. |

---

## 🎨 Design e Interface

| Para fazer isso | Caminho na interface |
| --- | --- |
| Abrir um aplicativo | Clique em **Buscar**, digite o nome, selecione com ↑ ou ↓ e pressione Enter. **Todos os aplicativos** ou `*` exibe a lista completa. |
| Pesquisar na web ou executar um comando | Escolha **Web** (`/`) ou **Comandos** (`>`). Confira o destino e confirme com Enter ou com o botão do resultado. Esc cancela. |
| Ajustar o som | Abra **Controles** pelo relógio e mova o controle de volume. Em **Som**, escolha uma saída. Uma marca identifica a saída em uso. |
| Conectar um dispositivo | Abra **Controles** e escolha **Wi-Fi** ou **Bluetooth** para consultar os dispositivos e as redes disponíveis. |
| Recuperar um aviso | Abra o **sino** no canto superior direito. O painel guarda até 25 avisos, com o mais recente no topo. Use × para descartar um aviso ou **Limpar todos** no rodapé. |
| Mudar de área de trabalho | Leve o ponteiro ao centro da borda inferior e escolha um número. O botão de conversa aparece ao lado das áreas. |

A ilha central também abre após 250 ms com o ponteiro sobre o relógio. Para usar apenas clique ou teclado, role até **Controles → Acessibilidade** e desative **Abrir ao repousar o ponteiro**. A opção **Reduzir movimento** fica na mesma seção. O shell grava essas preferências em `~/.config/bulldoze/appearance.json`.

Use Tab e Shift + Tab nos controles. Esc volta de uma categoria para a tela inicial da ilha ou fecha o painel. Ao abrir avisos, as setas percorrem os cartões e Delete descarta o selecionado.

As superfícies principais usam vidro preto translúcido, com 10% de opacidade, e foco branco. O papel de parede continua visível ao redor delas. O idioma da interface é português brasileiro. Nomes de aplicativos, notificações e algumas mensagens vêm de serviços externos.

### Vidro e Hyprliquid

O `LiquidGlass.qml` desenha as superfícies translúcidas; a refração e o blur dependem da configuração do compositor. Na configuração local usada neste desktop, o Hyprliquid aplica `liquid_glass` ao Kitty e à camada `bulldoze-bar`; o blur do Hyprland usa `size = 2` e `passes = 2`. O Kitty usa `background_opacity 0.10`. A camada principal do Quickshell ocupa a tela inteira e agrupa várias ilhas, por isso o efeito e seus contornos podem diferir de uma janela Kitty. O brilho de borda do plugin está desativado nessa camada para evitar um contorno na tela. A tela de bloqueio usa outro protocolo e não é abrangida pela regra da barra.

As regras do Hyprland (`~/.config/hypr/hyprland.lua`), a configuração do Kitty e o plugin são externos a este repositório e não são instalados por ele. Após atualizar o Hyprland ou suas bibliotecas, reinicie a sessão e confira `hyprctl plugin list`; uma incompatibilidade de versão pode exigir reconstruir o plugin para a versão instalada.

---

## 🕹️ Integração com Jogos

O Bulldoze pode integrar ferramentas externas para execução e monitoramento de jogos, como:

- **Gamescope**;
- **MangoHud**;
- **GameMode**.

Essas ferramentas são programas independentes e devem ser instaladas separadamente quando necessárias.

### Steam Launch Options

Um exemplo de uso do wrapper fornecido pelo projeto:

```bash
~/.config/quickshell/bulldoze/scripts/bulldoze-game-run %command%
```

A compatibilidade real depende do jogo, da configuração do sistema e das ferramentas externas instaladas.

---

## 🌌 Wallpapers

O Bulldoze pode oferecer uma interface para gerenciamento de wallpapers utilizando ferramentas e formatos compatíveis disponíveis no Linux.

Dependendo da implementação utilizada, podem ser necessários softwares de terceiros, arquivos fornecidos pelos próprios usuários e conteúdo distribuído por plataformas externas.

O Bulldoze **não redistribui automaticamente conteúdo de terceiros** apenas por disponibilizar uma interface para encontrá-lo ou utilizá-lo.

---

## 🔒 Lock Screen e Greeter

O cartão de sessão reúne hora, data, conta, senha e energia. **Entrar** permite escolher conta e sessão com `greetd`. **Desbloquear** usa PAM para voltar à sessão existente. As duas telas pedem confirmação para ações de energia. A [validação](docs/validacao-3.6.md) identifica as verificações que dependem de uma sessão real.

A configuração de autenticação e login deve ser tratada com cuidado, especialmente ao utilizar scripts que alterem arquivos de configuração do sistema ou executem comandos com privilégios administrativos.

O código do projeto não deve ser interpretado como uma auditoria de segurança. Revise a configuração antes de utilizá-la em uma máquina de produção.

---

## 📦 Requisitos

### Base

- Linux
- Wayland
- Qt 6 / QtQuick
- Quickshell
- RobotoMono Nerd Font Propo para os ícones do shell

### Ambiente recomendado

- Arch Linux ou distribuição compatível
- Hyprland

### Integrações opcionais

- PipeWire / WirePlumber
- NetworkManager
- BlueZ / `bluez-utils`
- Python 3
- `jq` (wrapper de jogos)
- `nmcli` / NetworkManager (gerenciamento de Wi-Fi)
- `bluetoothctl` / BlueZ (gerenciamento de Bluetooth)
- `notify-send` (avisos opcionais)
- `gamescope`
- `mangohud`
- `gamemode`
- `linux-wallpaperengine`
- `greetd`

As ferramentas acima são projetos independentes, sujeitos às suas próprias licenças e condições de uso.

---

## 🚀 Instalação

### 1. Clonar o repositório

```bash
git clone https://github.com/ItaloRod/bulldoze.git ~/.config/quickshell/bulldoze
```

### 2. Configurar permissões

```bash
chmod +x ~/.config/quickshell/bulldoze/scripts/*
```

### 3. Iniciar o shell

Para iniciar manualmente, execute o comando na sessão Wayland.

```sh
quickshell -p "$HOME/.config/quickshell/bulldoze"
```

Para iniciar com o Hyprland, associe esse comando ao mecanismo de inicialização da sua configuração. Evite iniciar duas instâncias do shell na mesma sessão.

### 4. Integração com o sistema

Alguns recursos dependem de configuração adicional do Hyprland, do sistema de áudio, da rede, do Bluetooth ou de outras ferramentas externas.

Consulte a documentação específica de cada componente antes de habilitá-lo.

---

## ⌨️ Atalhos

Os atalhos globais dependem da configuração local do Hyprland. A tabela sugere associações para quem deseja operar o shell sem mouse. Confira conflitos com as teclas que você já usa.

| Atalho sugerido | Comando a associar |
| --- | --- |
| Alt + D | `quickshell ipc -c bulldoze call shell toggleSpotlight` |
| Alt + C | `quickshell ipc -c bulldoze call shell toggleLauncher` |
| Alt + N | `quickshell ipc -c bulldoze call shell toggleNotifications` |
| Alt + X | `quickshell ipc -c bulldoze call shell togglePowerMenu` |
| Alt + G | `quickshell ipc -c bulldoze call shell toggleGamingSettings` |
| Alt + W | `quickshell ipc -c bulldoze call shell toggleWallpaperModal` |
| Super + L | `quickshell ipc -c bulldoze call shell lockScreen` |
| Aumentar volume | `quickshell ipc -c bulldoze call shell raiseVolume` |
| Diminuir volume | `quickshell ipc -c bulldoze call shell lowerVolume` |
| Mudo | `quickshell ipc -c bulldoze call shell toggleMute` |

---

## 🔌 IPC

Com o shell em execução, consulte `quickshell ipc -c bulldoze show`. O alvo `shell` expõe as funções de [shell.qml](shell.qml). Exemplos para abrir cada painel diretamente, um de cada vez, na instância chamada `bulldoze`.

```sh
quickshell ipc -c bulldoze call shell openLauncher home
quickshell ipc -c bulldoze call shell openSettings wifi
quickshell ipc -c bulldoze call shell openSettings bluetooth
quickshell ipc -c bulldoze call shell openSettings sound
quickshell ipc -c bulldoze call shell openSpotlight
quickshell ipc -c bulldoze call shell expandNotifications
quickshell ipc -c bulldoze call shell showTray
quickshell ipc -c bulldoze call shell showWorkspaces
```

Também são aceitas as categorias `wallpaper`, `gaming`, `profile`, `calendar` e `power`. Para apontar para outra pasta, substitua `-c bulldoze` por `-p` seguido do caminho da configuração.

---

## 📂 Estrutura

```text
~/.config/quickshell/bulldoze/
├── shell.qml
├── greeter.qml
├── components/
│   ├── Theme.qml
│   ├── GlassPanel.qml
│   ├── SideGlassPanel.qml
│   ├── BottomGlassPanel.qml
│   ├── ActionButton.qml
│   ├── LiquidGlass.qml
│   ├── Spotlight.qml
│   ├── SessionCard.qml
│   ├── NotificationCenter.qml
│   ├── LockScreen.qml
│   ├── Greeter.qml
│   ├── ChatPanel.qml
│   └── views/
│       ├── LauncherBarView.qml
│       ├── ControlsPage.qml
│       ├── ConnectionList.qml
│       ├── TrayBarView.qml
│       ├── VolumeControl.qml
│       ├── GamingSettingsBarView.qml
│       └── WallpaperBarView.qml
├── modules/
│   ├── Appearance.qml
│   ├── Audio.qml
│   ├── Network.qml
│   ├── Bluetooth.qml
│   ├── Gaming.qml
│   ├── UserProfile.qml
│   ├── WallpaperEngine.qml
│   ├── Notifications.qml
│   └── System.qml
├── scripts/
├── examples/
├── docs/
│   ├── bulldoze-3.6.pdf
│   ├── validacao-3.6.md
│   ├── design.md
│   ├── system_optimizations.md
│   ├── gaming_guide.md
│   └── specs/
├── agents.md
├── CHANGELOG.md
├── LICENSE
└── README.md
```

A estrutura pode mudar conforme o projeto evolui.

---

## ⚖️ Licença e Terceiros

Os arquivos originais do **Bulldoze** são distribuídos sob a **GNU General Public License v3.0**, conforme indicado no arquivo [`LICENSE`](LICENSE).

A licença GPL-3.0 se aplica aos arquivos que fazem parte deste projeto e que são efetivamente licenciados sob essa licença. **Dependências, bibliotecas, ferramentas, fontes, ícones, imagens, wallpapers e outros materiais de terceiros não passam automaticamente a ser licenciados pela GPL-3.0 do Bulldoze.**

Cada componente de terceiros continua sujeito à sua própria licença e aos respectivos avisos de copyright.

Quando este repositório incorporar código ou recursos de terceiros, a intenção é manter os respectivos avisos e informações de licença junto do material correspondente.

### Marcas e nomes de produtos

Nomes como **Linux**, **Arch Linux**, **Hyprland**, **Quickshell**, **Qt**, **Steam**, **Wallpaper Engine**, **Gamescope**, **MangoHud**, **GameMode**, **Firefox**, **greetd** e outros nomes mencionados neste projeto pertencem aos seus respectivos titulares.

A menção a essas tecnologias indica compatibilidade, dependência ou integração técnica e não implica endosso ou afiliação, salvo quando expressamente indicado.

---

## ⚠️ Avisos

- Este projeto é fornecido **como está**, sem garantia de funcionamento em todas as combinações de hardware, distribuição, compositor ou versões de dependências.
- Recursos que executam comandos do sistema, modificam configurações ou utilizam privilégios administrativos devem ser revisados antes de serem executados.
- Conteúdo obtido de plataformas externas, incluindo wallpapers, jogos e outros arquivos, permanece sujeito aos termos e licenças aplicáveis à respectiva plataforma e ao respectivo conteúdo.
- O usuário é responsável por verificar se a utilização e a redistribuição de qualquer conteúdo de terceiros são permitidas em sua região e no contexto de uso escolhido.

---

## 🤝 Contribuição

Contribuições são bem-vindas. Ao enviar código, imagens, documentação ou outros materiais para o projeto, certifique-se de que você possui os direitos necessários para contribuir com esse material e que sua contribuição pode ser distribuída de acordo com os termos aplicáveis ao projeto.

---

## 📄 Licença

Distribuído sob a **GNU General Public License v3.0**. Consulte o arquivo [`LICENSE`](LICENSE) para o texto completo da licença.
