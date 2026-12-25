#!/bin/bash
set -e

# =========================================================
# Bulldoze 3.6 — QuickShell Greeter Installer for Greetd
# =========================================================

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TARGET_DIR="/etc/greetd/bulldoze-greeter"
START_SCRIPT="/usr/local/bin/bulldoze-greeter-start"

echo "==> Instalando Bulldoze QuickShell Greeter..."

if ! getent group greeter >/dev/null; then
    echo "O grupo 'greeter' não existe. Instale/configure greetd antes." >&2
    exit 1
fi

# Validate the complete standalone greeter before changing the installation.
files=(
    greeter.qml
    components/Greeter.qml
    components/SessionCard.qml
    components/ActionButton.qml
    components/LiquidGlass.qml
    components/Theme.qml
    scripts/greetd-client.py
)
for file in "${files[@]}"; do
    [ -f "$SRC_DIR/$file" ] || { echo "Arquivo necessário ausente: $file" >&2; exit 1; }
done

sudo install -d -o root -g greeter -m 0750 "$TARGET_DIR" "$TARGET_DIR/components" "$TARGET_DIR/scripts"
for file in "${files[@]}"; do
    sudo install -o root -g greeter -m 0640 "$SRC_DIR/$file" "$TARGET_DIR/$file"
done
sudo install -o root -g greeter -m 0640 "$SRC_DIR/greeter.qml" "$TARGET_DIR/shell.qml"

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
