#!/usr/bin/env bash
# install.sh : remet en place mes dotfiles et la partie système de My-ship sur une Arch neuve.
# usage : bash install.sh <url-ou-chemin-du-depot>
# À lancer APRÈS l'installation d'Arch, de paru et des paquets (GUIDE.md, sections 1 à 3).
# Relançable sans risque : chaque étape vérifie ce qui est déjà fait.
set -euo pipefail

REPO="${1:?usage: install.sh <url-ou-chemin-du-depot>}"
GIT_DIR="$HOME/.dotfiles"
BACKUP="$HOME/.dotfiles-backup/$(date +%F_%H-%M-%S)"
S="$HOME/system-scripts"
dot()  { git --git-dir="$GIT_DIR" --work-tree="$HOME" "$@"; }
step() { printf '\n==> %s\n' "$*"; }
warn() { printf '  [!!] %s\n' "$*"; }

[ "$EUID" -ne 0 ] || { echo "À lancer avec mon utilisateur, pas en root (sudo est appelé quand il faut)."; exit 1; }

# 1. Dotfiles : dépôt bare, dossier de travail = $HOME
step "Dotfiles"
if [ -d "$GIT_DIR" ]; then
    echo "  $GIT_DIR existe déjà, je ne reclone pas"
else
    git clone --bare "$REPO" "$GIT_DIR"
fi
dot config status.showUntrackedFiles no
if ! dot checkout 2>/dev/null; then
    echo "  des fichiers existent déjà, je les déplace dans $BACKUP"
    dot checkout 2>&1 | awk '/^\s+/{print $1}' | while read -r f; do
        mkdir -p "$BACKUP/$(dirname "$f")"
        mv "$HOME/$f" "$BACKUP/$f"
    done
    dot checkout
fi

# 2. Fichiers système
step "Fichiers système (sudo)"
sudo install -Dm644 "$S/logind/lid.conf" /etc/systemd/logind.conf.d/lid.conf
sudo install -Dm644 "$S/sddm/theme.conf" /etc/sddm.conf.d/theme.conf
sed "s/@USER@/$USER/" "$S/sddm/zz-autologin.conf" | sudo install -Dm644 /dev/stdin /etc/sddm.conf.d/zz-autologin.conf
sudo systemctl kill -s HUP systemd-logind || true
[ -d /usr/share/sddm/themes/orbital ] || warn "thème SDDM orbital absent : lancer ~/qylock/sddm.sh (GUIDE.md, section 7)"

# 3. Services système (seulement ceux qui sont installés)
step "Services système"
for u in NetworkManager bluetooth cups docker libvirtd sddm ufw cronie avahi-daemon lm_sensors; do
    if systemctl list-unit-files "$u.service" --no-legend | grep -q .; then
        sudo systemctl enable "$u.service" >/dev/null 2>&1 && echo "  $u activé"
    else
        warn "$u.service absent, ignoré"
    fi
done

# 4. Groupes
step "Groupes de $USER"
for g in libvirt docker uucp; do
    if getent group "$g" >/dev/null && ! id -nG "$USER" | grep -qw "$g"; then
        sudo usermod -aG "$g" "$USER" && echo "  ajouté à $g (effectif à la prochaine connexion)"
    fi
done

# 5. Pare-feu : refus par défaut en entrée et en routage, puis les bridges libvirt
step "ufw"
sudo ufw default deny incoming >/dev/null
sudo ufw default deny routed >/dev/null
sudo ufw --force enable >/dev/null && echo "  ufw actif"
"$S/bin/ufw-libvirt-bridges" || true

# 6. Session utilisateur : DMS, portails, menus KDE
step "Session niri"
systemctl --user disable dms.service >/dev/null 2>&1 || true   # DMS est lancé par niri, pas par systemd
systemctl --user daemon-reload                                  # prend en compte le masque du portail GNOME
XDG_MENU_PREFIX=arch- kbuildsycoca6 --noincremental >/dev/null 2>&1 \
    || warn "kbuildsycoca6 a échoué, le relancer depuis niri : XDG_MENU_PREFIX=arch- kbuildsycoca6 --noincremental"
mkdir -p "$HOME/.local/share/niri-backups"

# 7. Thèmes pour les apps lancées en root (Timeshift, virt-manager)
step "Thèmes pour root"
sudo mkdir -p /root/.config/gtk-3.0 /root/.local/share
for p in .icons .themes .local/share/icons .local/share/themes .config/gtk-3.0/settings.ini; do
    [ -e "$HOME/$p" ] && sudo ln -sfn "$HOME/$p" "/root/$p"
done
echo "  liens créés"

# 8. tmux : tpm et ses plugins
step "tmux"
TPM="$HOME/.config/tmux/plugins/tpm"
[ -d "$TPM" ] || git clone -q https://github.com/tmux-plugins/tpm "$TPM"
"$TPM/bin/install_plugins" >/dev/null && echo "  plugins tmux installés"

# 9. Exclusions Timeshift (seulement si Timeshift est déjà configuré et fermé)
TJ=/etc/timeshift/timeshift.json
if [ -f "$TJ" ] && ! pgrep -x timeshift-gtk >/dev/null; then
    step "Exclusions Timeshift"
    sudo cp "$TJ" "$TJ.bak"
    sudo jq --arg home "$HOME" '["/var/lib/containerd/**",
              "/var/lib/waydroid/**",
              "/var/tmp/**",
              "\($home)/.cache/**",
              "\($home)/.vagrant.d/**"] as $n
             | .exclude = ($n + ((.exclude // []) - $n))' "$TJ.bak" | sudo tee "$TJ" >/dev/null
    echo "  exclusions ajoutées"
else
    warn "Timeshift pas encore configuré : faire l'assistant, puis relancer ce script"
fi

cat <<'EOF'

==> Fini. Ce qui reste à la main (détails dans GUIDE.md, section « Ce qui reste manuel ») :
  - thème SDDM : ~/qylock/sddm.sh si l'avertissement plus haut l'a demandé
  - plugins DMS : les réinstaller, refaire leurs réglages, relancer le bloc SSH du guide
  - Plasma : choisir Sweet comme curseur
  - mes secrets : ~/.ssh, ~/.kube, clés GPG (depuis Bitwarden et la sauvegarde Borg)
  - mes VM : remettre les XML, puis relancer system-scripts/bin/ufw-libvirt-bridges
  - se déconnecter, ouvrir niri, puis : ~/system-scripts/niri-check.sh
EOF
