# My-ship dotfiles

Les fichiers de config de mon portable, un ThinkPad E14 Gen 5 sous Arch Linux. Au quotidien je suis sur niri avec Dux Shell (DMS), et je garde Plasma installé pour les jours où quelque chose casse.

Avant ça, j'ai passé plusieurs mois sur Hyprland avec HyDE. Ça marchait, mais presque chaque mise à jour changeait la façon de configurer un truc, et je passais plus de temps à réparer mon bureau qu'à m'en servir. Avec niri et DMS, je règle une fois et je n'y touche plus.

Le chiffrement du disque (LUKS2, Secure Boot, TPM2 avec PIN) a son propre dépôt : `arch-encrypt-in-place`.

![niri + DMS sur My-ship](system-scripts/screenshots/setup-niri-dms.jpg)

Mes fonds d'écran sont dans un dépôt à part : [my-ship-wallpapers](https://github.com/Souheib-h/my-ship-wallpapers).

## Ce qu'il y a dedans

C'est un dépôt bare : le dossier de travail, c'est directement mon `$HOME`. Je le manipule avec un alias :

```bash
alias dot='git --git-dir=$HOME/.dotfiles --work-tree=$HOME'
```

- `.config/niri/config.kdl` : la config de niri. Les fichiers `niri/dms/*.kdl` ne sont pas suivis, DMS les régénère tout seul.
- `.config/dms/` : les réglages de DMS et mon thème Decay Green (repris de HyDE).
- Le thème : icônes BeautySolar, curseur Sweet, Kvantum, qt5ct et qt6ct, fontconfig.
- Ce qu'il a fallu ajuster pour que niri se comporte bien : portails XDG, applets au démarrage, applications par défaut.
- Le terminal : zsh, starship, tmux, kitty, Neovim (LazyVim), fastfetch.
- `system-scripts/` : le guide de remontage, le script de restauration, les listes de paquets et un petit diagnostic.

## Si je dois tout réinstaller

1. Installer Arch, paru et les paquets : sections 1 à 3 de `system-scripts/GUIDE.md`.
2. Récupérer les dotfiles :
```bash
git clone --bare https://github.com/Souheib-h/my-ship-dotfiles.git ~/.dotfiles
bash <(git --git-dir=$HOME/.dotfiles show main:system-scripts/install.sh) https://github.com/Souheib-h/my-ship-dotfiles.git
```
3. Faire ce qui reste à la main : chiffrement, plugins DMS, secrets, VM. La liste est à la fin du guide.
4. Me déconnecter, choisir niri dans SDDM, puis lancer `~/system-scripts/niri-check.sh`.

## Au quotidien

```bash
dot status
dot add -u && dot commit -m "..." && dot push
~/system-scripts/niri-check.sh    # après une mise à jour, ou quand un truc me paraît bizarre
```

## Si tu passes par là

Tout est réglé pour ma machine : noms de disques, chemins, raccourcis. Prends ce qui t'intéresse, mais ne lance pas `install.sh` tel quel chez toi, il remplace des fichiers dans ton dossier personnel.
