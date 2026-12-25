# Validação do Bulldoze 3.6

A proposta visual está em [bulldoze-3.6.pdf](bulldoze-3.6.pdf). As [capturas dos testes isolados](capturas-3.6/) utilizam serviços e dados fictícios e o papel de parede de referência. Elas ilustram os estados de controles, busca, notificações, rede, som, login e bloqueio.

Foram realizados testes isolados do Quickshell com D-Bus privado para busca, ações por teclado, modos e acentos, estados de conexão e falha simulados, fluxo de autenticação simulado e notificações, incluindo limite de 25 e limpeza. O shell também foi carregado em um compositor Wayland mínimo com chamadas IPC. Esses ensaios não substituem uma sessão Hyprland real.

O `qmllint` do Qt 6 passa nos novos componentes de controles. O lint completo apresenta avisos da instalação de metadados Quickshell e avisos anteriores. O pacote Quickshell instalado informa que foi compilado com Qt 6.12.0 e encontra Qt 6.12.1 em execução.

Continuam necessários testes em sessão gráfica real para múltiplos monitores, foco e máscaras Hyprland, bandeja de aplicativos, leitor de tela, autenticação PAM e greetd, rede e dispositivos físicos, além de contraste e escala em fundos reais. A instalação do greeter não foi executada.
