# My-ship dotfiles

Arch Linux + HyDE (Hyprland Lua config) on a ThinkPad E14 Gen 5.
Bare repo: the work tree is `$HOME`, used through the `dot` alias.

## Restore on a fresh install
1. archinstall, paru, Chaotic-AUR, then HyDE (`system-scripts/GUIDE.md`, sections 1 and 3).
2. Then:
```bash
   git clone --bare git@github.com:Souheib-h/my-ship-dotfiles.git ~/.dotfiles
   bash <(git --git-dir=$HOME/.dotfiles show main:system-scripts/install.sh) git@github.com:Souheib-h/my-ship-dotfiles.git
```
3. Logout / login, then `~/My-scripts/system-check.sh`.

## Daily use
```bash
dot status
dot add -u && dot commit -m "..." && dot push
```

After every HyDE update: `hyde-post-update`. Full guide: `system-scripts/GUIDE.md`.
