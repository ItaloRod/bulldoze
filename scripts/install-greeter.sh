#!/bin/bash
set -e

# =========================================================
# Bulldoze 3.0 — QuickShell Greeter Installer for Greetd
# =========================================================

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_DIR="/etc/greetd/bulldoze-greeter"
START_SCRIPT="/usr/local/bin/bulldoze-greeter-start"

echo "==> Instalando Bulldoze QuickShell Greeter..."

if ! getent group greeter >/dev/null; then
    echo "O grupo 'greeter' não existe. Instale/configure greetd antes." >&2
    exit 1
fi

# 1. Cria diretório de destino
sudo install -d -o root -g greeter -m 0750 "$TARGET_DIR" "$TARGET_DIR/components" "$TARGET_DIR/modules" "$TARGET_DIR/scripts"

# 2. Copia arquivos necessários do QuickShell
for file in greeter.qml components/Greeter.qml components/Theme.qml modules/UserProfile.qml scripts/greetd-client.py scripts/write-config.py scripts/sync-profile.py; do
    [ -f "$SRC_DIR/$file" ] || { echo "Arquivo necessário ausente: $file" >&2; exit 1; }
done
sudo install -o root -g greeter -m 0640 "$SRC_DIR/greeter.qml" "$TARGET_DIR/shell.qml"
sudo install -o root -g greeter -m 0640 "$SRC_DIR/greeter.qml" "$TARGET_DIR/greeter.qml"
sudo install -o root -g greeter -m 0640 "$SRC_DIR/components/Greeter.qml" "$TARGET_DIR/components/Greeter.qml"
sudo install -o root -g greeter -m 0640 "$SRC_DIR/components/Theme.qml" "$TARGET_DIR/components/Theme.qml"
sudo install -o root -g greeter -m 0640 "$SRC_DIR/modules/UserProfile.qml" "$TARGET_DIR/modules/UserProfile.qml"
sudo install -o root -g greeter -m 0640 "$SRC_DIR/scripts/greetd-client.py" "$TARGET_DIR/scripts/greetd-client.py"
sudo install -o root -g greeter -m 0640 "$SRC_DIR/scripts/write-config.py" "$TARGET_DIR/scripts/write-config.py"
sudo install -o root -g greeter -m 0640 "$SRC_DIR/scripts/sync-profile.py" "$TARGET_DIR/scripts/sync-profile.py"

# 3. Ajusta permissões para leitura pelo usuário 'greeter'
# 3.1 Permite ao greeter ler a imagem de fundo, sem assumir um usuário local.
if [ -d /var/lib/greetd ] && [ ! -e /var/lib/greetd/Wallpaper_greeter.png ]; then
    sudo install -o root -g greeter -m 0640 /dev/null /var/lib/greetd/Wallpaper_greeter.png
fi
if [ -f /var/lib/greetd/Wallpaper_greeter.png ]; then
    sudo chgrp greeter /var/lib/greetd/Wallpaper_greeter.png
    sudo chmod 0640 /var/lib/greetd/Wallpaper_greeter.png
fi

# 4. Atualiza o script de inicialização do greeter
sudo tee "$START_SCRIPT" > /dev/null << 'EOF'
#!/bin/bash
set -e

# =========================================================
# Bulldoze Greeter — Bootstrap (QuickShell Greeter)
# =========================================================

exec quickshell -p /etc/greetd/bulldoze-greeter
EOF

sudo chmod 755 "$START_SCRIPT"

echo "==> QuickShell Greeter instalado com sucesso em $TARGET_DIR!"
echo "==> Script de bootstrap atualizado em $START_SCRIPT."
