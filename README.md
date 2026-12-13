# My-ship dotfiles

Arch Linux sur un ThinkPad E14 Gen 5 : **niri + Dux Shell (DMS)** au quotidien, **KDE Plasma** en session de secours.
Dépôt bare : l'arbre de travail est `$HOME`, on s'en sert via l'alias `dot`.

Le chiffrement du disque (LUKS2, Secure Boot, TPM2 + PIN) est documenté à part, dans le dépôt `arch-encrypt-in-place`.

## Contenu

| Domaine | Fichiers |
|---|---|
| Bureau niri | `.config/niri/config.kdl` (les fichiers `niri/dms/*.kdl` sont générés par DMS, non suivis) |
| Shell DMS | `.config/dms/settings.json`, `.config/dms/themes/decay-green/theme.json` |
| Thème | `.local/share/icons/BeautySolar`, `.icons/Sweet-cursors`, `.config/qt6ct/qt6ct.conf`, `.config/fontconfig/fonts.conf` |
| Portails et démarrage | `.config/xdg-desktop-portal/niri-portals.conf`, `.config/systemd/user/xdg-desktop-portal-gnome.service` (masque), `.config/autostart/` |
| Terminal et shell | `.zshrc`, `.zshenv`, `.config/starship.toml`, `.config/tmux/`, `.config/kitty/`, `.config/nvim/` (LazyVim) |
| Applications | `.config/dolphinrc`, `.config/mimeapps.list`, `.vscode/argv.json` |
| Système | `system-scripts/` (guide, install, listes de paquets, logind, diagnostic) |

## Restaurer sur une installation neuve

1. Installer Arch, paru et les paquets (`system-scripts/GUIDE.md`, sections 1 à 3).
2. Restaurer les dotfiles et les fichiers système :
```bash
git clone --bare https://github.com/Souheib-h/my-ship-dotfiles.git ~/.dotfiles
bash <(git --git-dir=$HOME/.dotfiles show main:system-scripts/install.sh) https://github.com/Souheib-h/my-ship-dotfiles.git
```
3. Se déconnecter, ouvrir la session **niri** dans SDDM, puis lancer `~/system-scripts/niri-check.sh`.

## Usage quotidien

```bash
dot status
dot add -u && dot commit -m "..." && dot push
~/system-scripts/niri-check.sh      # après une mise à jour ou un changement de config
```

Guide complet : `system-scripts/GUIDE.md`.
