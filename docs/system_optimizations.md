# Otimizações de sistema: escopo e limites

Este documento descreve o que o Bulldoze realmente altera e quais recursos externos são opcionais. Nenhuma dessas opções garante FPS, latência ou economia de memória específicos. Meça antes e depois no seu hardware.

## Ajustes feitos pelo wrapper de jogos

`scripts/bulldoze-game-run` pode iniciar um jogo através de GameMode, Gamescope e MangoHud, se estiverem instalados e habilitados. As opções salvas no painel são aplicadas ao processo iniciado pelo wrapper.

As configurações RADV do Bulldoze só fazem sentido em sistemas AMD/Mesa. Elas não são um otimizador universal e não alteram clocks da GPU. O wrapper não escreve em `/sys/class/drm` nem força políticas de energia persistentes.

O toggle Bulldoptimizer também pode pausar o wallpaper animado conforme a configuração escolhida. Ele não desativa animações, blur ou sombras do Hyprland, para evitar mudar configurações globais do usuário sem registrar e restaurar seu estado original.

## Ananicy e prioridades de processos

`ananicy-cpp` e conjuntos de regras são ferramentas opcionais de terceiros. O efeito depende das regras instaladas, permissões, kernel e carga de trabalho. Não assuma que jogos ou o compositor recebem prioridade em tempo real: confirme a regra aplicada e evite conceder políticas `SCHED_FIFO`/`SCHED_RR` sem entender os riscos de monopolizar CPU.

Instale e habilite esses componentes seguindo a documentação da distribuição e do pacote exato instalado. Os nomes de pacotes e serviços variam entre distribuições; os comandos de instalação e unidades apresentados em versões anteriores deste guia foram removidos por não serem universais.

## KSM (Kernel Samepage Merging)

KSM pode compartilhar páginas de memória idênticas em processos que explicitamente participam do mecanismo. O ganho depende da carga de trabalho; navegadores e aplicações Qt não passam automaticamente a compartilhar todas as páginas. A varredura também consome CPU.

Não habilite `ksmd` ou configurações de terceiros apenas esperando uma economia garantida. Confira a documentação do kernel/distribuição, meça o uso de CPU e memória e reverta a alteração se não houver benefício no seu caso.

## Diagnóstico recomendado

1. Registre consumo, frametimes e comportamento antes da mudança.
2. Ative uma opção por vez e repita a mesma carga de trabalho.
3. Confirme o estado efetivo com as ferramentas do sistema, em vez de inferir sucesso pelo toggle da interface.
4. Desative recursos que não produzam benefício mensurável ou que prejudiquem estabilidade, bateria ou temperatura.

Gamescope, MangoHud, GameMode, Ananicy e KSM são projetos independentes. Compatibilidade, disponibilidade e efeitos variam conforme versões, distribuição, hardware e configuração local.
