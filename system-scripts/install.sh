#!/usr/bin/env bash
# install.sh : restaure les dotfiles My-ship et les fichiers système sur une Arch neuve
# usage : bash install.sh <url-ou-chemin-du-depot>
# à lancer APRÈS l'installation d'Arch, de paru et des paquets (guide, sections 1 à 3)
set -euo pipefail

REPO="${1:?usage: install.sh <url-ou-chemin-du-depot>}"
GIT_DIR="$HOME/.dotfiles"
BACKUP="$HOME/.dotfiles-backup/$(date +%F_%H-%M-%S)"
dot() { git --git-dir="$GIT_DIR" --work-tree="$HOME" "$@"; }
step() { printf '\n==> %s\n' "$*"; }

# 1. dotfiles (dépôt bare, arbre de travail = $HOME)
step "Clonage des dotfiles dans $GIT_DIR"
if [ -d "$GIT_DIR" ]; then
    echo "$GIT_DIR existe déjà, clonage ignoré"
else
    git clone --bare "$REPO" "$GIT_DIR"
fi
dot config status.showUntrackedFiles no

step "Checkout (les fichiers en conflit sont déplacés dans $BACKUP)"
if ! dot checkout 2>/dev/null; then
    dot checkout 2>&1 | awk '/^\s+/{print $1}' | while read -r f; do
        mkdir -p "$BACKUP/$(dirname "$f")"
        mv "$HOME/$f" "$BACKUP/$f"
    done
    dot checkout
fi

# 2. fichiers système
S="$HOME/system-scripts"
step "Installation des fichiers système (sudo)"
sudo install -Dm644 "$S/logind/lid.conf" /etc/systemd/logind.conf.d/lid.conf
sudo systemctl kill -s HUP systemd-logind

# 3. session utilisateur : portails et menus KDE hors Plasma
step "Rechargement de systemd utilisateur (masque du portail GNOME, autostart)"
systemctl --user daemon-reload
step "Menus KDE pour Dolphin hors Plasma (archlinux-xdg-menu)"
XDG_MENU_PREFIX=arch- kbuildsycoca6 --noincremental || echo "[..] kbuildsycoca6 a échoué, relancer depuis la session niri"

# 4. exclusions Timeshift (seulement si Timeshift est configuré et sa fenêtre fermée)
TJ=/etc/timeshift/timeshift.json
if [ -f "$TJ" ] && ! pgrep -x timeshift-gtk >/dev/null; then
    step "Ajout des exclusions Timeshift"
    sudo cp "$TJ" "$TJ.bak"
    sudo jq --arg home "$HOME" '["/var/lib/containerd/**",
              "/var/lib/waydroid/**",
              "/var/tmp/**",
              "\($home)/.cache/**",
              "\($home)/.vagrant.d/**"] as $n
             | .exclude = ($n + ((.exclude // []) - $n))' "$TJ.bak" | sudo tee "$TJ" >/dev/null
    sudo jq -r '.exclude[]' "$TJ" | head -6
else
    echo "[..] Timeshift pas encore configuré (ou fenêtre ouverte) : appliquer la section 4 du guide plus tard"
fi

cat <<'EOF'

==> Terminé. Reste à faire à la main :
  1. SDDM : thème qylock orbital (guide, section 7)
  2. tmux : ouvrir tmux, puis préfixe + I (tpm)
  3. Plasma : choisir Sweet comme curseur (aligne aussi le curseur des apps GTK)
  4. se déconnecter, ouvrir la session niri, puis : ~/system-scripts/niri-check.sh
EOF
