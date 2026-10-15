#!/usr/bin/env bash
# install.sh : restore My-ship dotfiles + system files on a fresh Arch + HyDE install
# usage: bash install.sh <repo-url-or-path>
# run AFTER archinstall, paru, chaotic-aur and the HyDE install (guide sections 1 and 3.1)
set -euo pipefail

REPO="${1:?usage: install.sh <repo-url-or-path>}"
GIT_DIR="$HOME/.dotfiles"
BACKUP="$HOME/.dotfiles-backup/$(date +%F_%H-%M-%S)"
dot() { git --git-dir="$GIT_DIR" --work-tree="$HOME" "$@"; }
step() { printf '\n==> %s\n' "$*"; }

# 1. dotfiles (bare repo, work tree = $HOME)
step "Cloning dotfiles into $GIT_DIR"
if [ -d "$GIT_DIR" ]; then
    echo "$GIT_DIR already exists, skipping clone"
else
    git clone --bare "$REPO" "$GIT_DIR"
fi
dot config status.showUntrackedFiles no

step "Checking out (conflicting files are moved to $BACKUP)"
if ! dot checkout 2>/dev/null; then
    dot checkout 2>&1 | awk '/^\s+/{print $1}' | while read -r f; do
        mkdir -p "$BACKUP/$(dirname "$f")"
        mv "$HOME/$f" "$BACKUP/$f"
    done
    dot checkout
fi

# 2. system files
S="$HOME/system-scripts"
step "Installing system files (sudo)"
sudo install -Dm644 "$S/logind/lid.conf" /etc/systemd/logind.conf.d/lid.conf
sudo install -Dm755 "$S/bin/luarocks-fetch-fix" /usr/local/bin/luarocks-fetch-fix
sudo install -Dm644 "$S/pacman-hooks/luarocks-fetch-fix.hook" /etc/pacman.d/hooks/luarocks-fetch-fix.hook
sudo /usr/local/bin/luarocks-fetch-fix || echo "[!!] luarocks patch failed, check /usr/share/lua/5.5/luarocks/fetch.lua"
sudo systemctl kill -s HUP systemd-logind

# 3. user helpers
step "Linking hyde-post-update into ~/.local/bin"
mkdir -p "$HOME/.local/bin"
ln -sf "$S/bin/hyde-post-update" "$HOME/.local/bin/hyde-post-update"
chmod +x "$HOME/.local/bin/qylock.sh" "$HOME/.local/bin/set-wallpaper" \
         "$HOME/.local/share/kio/servicemenus/set-wallpaper-hyprland.desktop" 2>/dev/null || true

# 4. timeshift excludes (only if timeshift is configured and its GUI is closed)
TJ=/etc/timeshift/timeshift.json
if [ -f "$TJ" ] && ! pgrep -x timeshift-gtk >/dev/null; then
    step "Adding Timeshift excludes"
    sudo cp "$TJ" "$TJ.bak"
    sudo jq --arg home "$HOME" '["/var/lib/containerd/**",
              "/var/lib/waydroid/**",
              "/var/tmp/**",
              "\($home)/.cache/**",
              "\($home)/.vagrant.d/**"] as $n
             | .exclude = ($n + ((.exclude // []) - $n))' "$TJ.bak" | sudo tee "$TJ" >/dev/null
    sudo jq -r '.exclude[]' "$TJ" | head -6
else
    echo "[..] Timeshift not configured yet (or GUI open): apply guide section 2.1 later"
fi

# 5. HyDE fixes + checks
step "Running hyde-post-update"
"$HOME/.local/bin/hyde-post-update" || true

cat <<'EOF'

==> Done. Still manual:
  1. qylock:  git clone https://github.com/Darkkal44/qylock.git ~/qylock && cd ~/qylock && ./sddm.sh && ./quickshell.sh
              (Clockwork > Orbital > Dark > windup n)
  2. tmux plugins: open tmux, then prefix + I (tpm)
  3. logout / login, then: hyde-post-update   (everything must be [ok])
EOF
