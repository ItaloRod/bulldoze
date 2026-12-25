# 🎮 Guia Completo: Gamescope & MangoHud no Bulldoze 3.0

Este guia descreve as opções presentes no painel de jogos e no wrapper `scripts/bulldoze-game-run`. O efeito depende das versões instaladas, do jogo, do driver e dos modos suportados pelo monitor. Resoluções menores podem reduzir a carga de renderização, mas não garantem aumento específico de FPS.

---

## 📑 Sumário
1. [Conceito Fundamental: Como Funciona o Gamescope](#1-conceito-fundamental-como-funciona-o-gamescope)
2. [Aba Gamescope: Configurações de Escala & Vídeo](#2-aba-gamescope-configurações-de-escala--vídeo)
   - [Micro-compositor Gamescope](#micro-compositor-gamescope)
   - [Resolução de Renderização Interna (Entrada)](#resolução-de-renderização-interna-entrada)
   - [Resolução de Saída (Display Físico)](#resolução-de-saída-display-físico)
   - [Upscaling & Filtros de Escala (FSR / NIS / Linear / Nearest)](#upscaling--filtros-de-escala)
   - [Nitidez do Upscaler](#nitidez-do-upscaler)
   - [Escalonamento Inteiro](#escalonamento-inteiro)
   - [Taxa de Atualização (Hz)](#taxa-de-atualização-hz)
   - [Modos de Janela & Sincronização (Fullscreen, Borderless, VRR)](#modos-de-janela--sincronização)
   - [HDR & Inverse Tone Mapping](#hdr--inverse-tone-mapping)
3. [Aba MangoHud: Telemetria e Monitoramento](#3-aba-mangohud-telemetria-e-monitoramento)
   - [Presets Rápidos](#presets-rápidos)
   - [Consumo de VRAM e RAM](#consumo-de-vram-e-ram)
   - [Métricas de GPU e CPU](#métricas-de-gpu-e-cpu)
   - [FPS, Frametimes e Posição](#fps-frametimes-e-posição)
4. [Como Jogar: Integração no Steam e Lutris](#4-como-jogar-integração-no-steam-e-lutris)
5. [Perfis Recomendados](#5-perfis-recomendados)

---

## 1. Conceito Fundamental: Como Funciona o Gamescope

O **Gamescope** é um micro-compositor Wayland desenvolvido pela Valve (o mesmo utilizado no SteamOS / Steam Deck). Em vez de rodar o jogo diretamente na sua área de trabalho, ele cria uma "janela isolada" onde controla de forma independente:
1. **A resolução interna que o jogo enxerga** (Entrada: `-w` e `-h`).
2. **A resolução física final do monitor** (Saída: `-W` e `-H`).
3. **O algoritmo que estica/reconstrói essa imagem** (Filtro: `-F fsr`, `-F nis`, etc.).

```
┌──────────────────────────────────────────────────────────┐
│ JOGO RENDERIZA EM: 1080p (1920x1080)                     │
│ -> A GPU processa menos pixels; o ganho varia por jogo   │
└────────────────────────────┬─────────────────────────────┘
                             │
                             ▼
┌──────────────────────────────────────────────────────────┐
│ GAMESCOPE APLICA: FILTRO DE ESCALA CONFIGURADO           │
│ -> A qualidade depende do filtro, jogo e driver          │
└────────────────────────────┬─────────────────────────────┘
                             │
                             ▼
┌──────────────────────────────────────────────────────────┐
│ SAÍDA FINAL: RESOLUÇÃO E TAXA CONFIGURADAS               │
│ -> Devem ser compatíveis com o monitor e Gamescope       │
└──────────────────────────────────────────────────────────┘
```

---

## 2. Aba Gamescope: Configurações de Escala & Vídeo

### Micro-compositor Gamescope
* **O que faz:** Ativa ou desativa o micro-compositor no script de lançamento (`bulldoze-game-run`).
* **Quando usar:** Deixe sempre ativo quando desejar usar upscaling, isolamento gráfico ou forçar taxas de atualização específicas.

---

### Resolução de Renderização Interna (Entrada)
* **Argumentos aplicados:** `-w <largura> -h <altura>`
* **O que faz:** Define a resolução virtual em que o jogo roda internamente antes de ser ampliado para o monitor.
* **Opções no Painel:**
  * **Nativa (2K / 1440p):** O jogo roda nativamente em 2560x1440 (sem upscaling). Máxima qualidade visual.
  * **1080p (1920x1080):** exemplo de resolução interna abaixo de 1440p. O ganho depende de o jogo estar limitado pela GPU.
  * **960p (1706x960 - 66%):** *Modo Balanceado*. Ideal para jogos muito pesados (ex: Cities: Skylines com mods ou Cyberpunk).
  * **720p (1280x720 - 50%):** *Modo Desempenho / Inteiro*. Renderiza na metade da resolução do monitor. Excelente para jogos 2D/Pixel Art com *Escalonamento Inteiro* (escala perfeita de 2x).

---

### Resolução de Saída (Display Físico)
* **Argumentos aplicados:** `-W <largura> -H <altura>`
* **O que faz:** Informa ao Gamescope qual é a resolução real da sua tela física.
* **Opções:** `1440p` (2560x1440 - Padrão do seu monitor), `1080p`, `4K`, `720p`.

---

### Upscaling & Filtros de Escala
* **Argumentos aplicados:** `-F <filtro>`
* **O que faz:** Define a fórmula matemática usada para ampliar a imagem renderizada para a resolução da tela.
* **Opções Disponíveis:**
  * **FSR (AMD FidelityFX Super Resolution 1.0):** Reconstrói bordas geométricas e aplica contraste adaptativo em duas passagens. Excelente definição geral.
  * **NIS:** o wrapper oferece o identificador `nis`, mas o suporte depende da versão/build do Gamescope e do driver. Confirme antes de usá-lo.
  * **Linear:** Filtro bilinear suave tradicional. Deixa a imagem mais macia, sem efeito de sharpening.
  * **Nearest (Vizinho Mais Próximo):** Não interpola pixels; mantém blocos puros.

---

### Nitidez do Upscaler
* **Argumento aplicado:** `--fsr-sharpness <valor>` quando FSR está ativo.
* **Valores oferecidos pela interface:** 0 (suave), 2 (padrão), 5 (nítido) e 10 (máximo). O resultado visual deve ser ajustado no jogo; não há garantia de um padrão universal.

---

### Escalonamento Inteiro
* **Argumento aplicado:** `-S integer`
* **O que faz:** Solicita o modo de escala inteira (`-S integer`). O enquadramento e as bordas dependem da relação entre resolução de entrada e saída.

---

### Taxa de Atualização (Hz)
* **Argumento aplicado:** `-r <Hz>`
* **O que faz:** Sincroniza a taxa de varredura do micro-compositor com o monitor.
* **Opções mostradas pela interface:** `240Hz`, `165Hz`, `144Hz`, `120Hz`, `60Hz`.
* Escolha um modo disponível no monitor e aceito pela instalação do Gamescope. A lista da interface é fixa; no lançamento, o wrapper verifica os modos anunciados pelo monitor em Hyprland e usa o modo atual como fallback se o modo salvo não estiver disponível.

---

### Modos de Janela & Sincronização
* **Tela Cheia (`--fullscreen`):** solicita tela cheia ao Gamescope. O efeito sobre latência varia conforme jogo, compositor e driver.
* **Janela Sem Bordas (`-b`):** Executa em janela borderless. Facilita o Alt+Tab para a área de trabalho sem perder o foco.
* **Taxa Variável / VRR (`--adaptive-sync`):** solicita adaptive sync; depende de monitor, compositor, driver e suporte efetivo do Gamescope.

---

### HDR & Inverse Tone Mapping
* **Habilitar Saída HDR (`--hdr-enabled`):** solicita HDR. Essa opção não garante sozinha um pipeline HDR funcional nem saída de 10 bits.
* **Mapeamento Inverso SDR ➔ HDR (`--hdr-itm-enabled`):** Utiliza algoritmo em shader para expandir o alcance dinâmico de jogos desenvolvidos originalmente em SDR.
* **Luminância SDR (`--hdr-sdr-content-nits`):** controla o parâmetro SDR do Gamescope. O valor depende do monitor e da preferência; não há padrão universal recomendado.

---

## 3. Aba MangoHud: Telemetria e Monitoramento

O **MangoHud** projeta uma camada de telemetria diretamente na tela com baixíssimo impacto no desempenho.

### Presets Rápidos
* **Essencial:** conjunto de métricas definido pelo painel; pode incluir FPS, frametime, RAM, VRAM, GPU e CPU.
* **Completo:** Todas as métricas (temperaturas, frequências de clock em MHz, consumo elétrico em Watts, CPU e GPU).
* **Mínimo:** Exibição ultra compacta em linha única.

### Métricas Individuais
* **Consumo de VRAM (`vram`):** métrica disponibilizada pelo MangoHud; compatibilidade e disponibilidade dependem do hardware/driver.
* **Consumo de RAM (`ram`):** Mostra o total de memória RAM do sistema em uso.
* **Uso & Temp da GPU (`gpu_stats`, `gpu_temp`):** Carga percentual da GPU e temperatura em °C.
* **Clock da GPU (`gpu_core_clock`):** Frequência atual do chip gráfico (MHz).
* **Potência da GPU (`gpu_power`):** Consumo em Watts da placa de vídeo.
* **Uso, Temp & Clock da CPU (`cpu_stats`, `cpu_temp`, `cpu_mhz`):** métricas expostas pelo MangoHud e sensores disponíveis no sistema.
* **Frametime (`frametime`):** mostra o intervalo entre quadros; picos ajudam a identificar variações, mas não diagnosticam sozinhos a causa.
* **Posição na Tela:** Escolha entre os 4 cantos (`Superior Esquerdo`, `Superior Direito`, `Inferior Esquerdo`, `Inferior Direito`).

---

## 4. Como Jogar: Integração no Steam e Lutris

O script central `bulldoze-game-run` lê automaticamente as preferências salvas no `gaming.json` através do painel.

### No Steam:
Abra as **Propriedades do Jogo** e na linha **Opções de Inicialização**, insira:
```bash
bulldoze-game-run %command%
```

### No Cities: Skylines (com Mods / Bypass do Launcher):
```bash
WINEDLLOVERRIDES="winhttp=n,b" bulldoze-game-run %command%
```

### No Heroic / Lutris / Terminal:
```bash
bulldoze-game-run /caminho/para/o/executavel
```

---

## 5. Exemplos para começar

| Cenário | Renderização | Saída | Upscaler | Nitidez | VRR | MangoHud |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Jogos limitados pela GPU** | Reduzir gradualmente | Modo disponível | FSR ou linear | Ajustar no jogo | Conforme suporte | Opcional |
| **Jogos competitivos** | Nativa ou resolução validada | Modo disponível | Conforme preferência | Ajustar no jogo | Conforme suporte | Mínimo |
| **Jogos leves** | Nativa | Modo disponível | Desativado | — | Conforme suporte | Opcional |
| **Jogos 2D / retrô** | Testar proporções inteiras | Modo disponível | Escala inteira, se compatível | — | Opcional | Desativado |
