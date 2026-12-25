# Comandos para validação e instalação

Execute a partir da raiz deste projeto. Faça a validação gráfica numa sessão de teste com uma forma alternativa de acesso ao computador. O greeter e a autenticação devem ser testados em ambiente isolado antes de substituir a configuração de entrada.

```sh
cd ~/.config/quickshell/bulldoze
/usr/lib/qt6/bin/qmllint components/ActionButton.qml components/SessionCard.qml components/views/ControlsPage.qml components/views/VolumeControl.qml components/views/ConnectionList.qml
quickshell --version
quickshell -p "$PWD"
```

Em outro terminal, selecione a instância de teste e confira a abertura e o fechamento dos painéis. Evite iniciar uma segunda instância na sessão de produção, pois servidores de notificações e atalhos podem disputar recursos.

```sh
quickshell ipc -p "$PWD" show
quickshell ipc -p "$PWD" call shell openLauncher home
quickshell ipc -p "$PWD" call shell openSettings sound
quickshell ipc -p "$PWD" call shell openSpotlight
quickshell ipc -p "$PWD" call shell expandNotifications
quickshell ipc -p "$PWD" call shell toggleNotifications
```

Para instalar o greeter, revise antes o script e a configuração do greetd. O script solicita `sudo` e grava arquivos em `/etc/greetd` e `/usr/local/bin`.

```sh
less scripts/install-greeter.sh
bash scripts/install-greeter.sh
```

O aviso de incompatibilidade entre versões Qt aparece na inicialização do Quickshell. Atualize ou reconstrua o pacote Quickshell usando os procedimentos e pacotes apropriados à instalação local e confirme novamente com `quickshell --version`. Não foi feita alteração de pacotes nesta tarefa.
