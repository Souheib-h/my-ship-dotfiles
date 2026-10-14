# Setup Arch + HyDE — Guide de reproduction (chemin vert)

Ce guide ne contient que ce qui a été validé comme fonctionnel. Pas de debug, pas d'alternative — juste la séquence à suivre pour retrouver un système identique.

---

## 1. Installation de base (archinstall)

- **Kernels** : `linux-zen` + `linux-lts` (zen en daily driver, lts en filet de secours)
- **Disk configuration** : vérifier la partition par **taille réelle**, pas par nom (`nvme0n1`/`nvme1n1` peuvent s'inverser entre deux boots). Le disque OS fait ~476GB.
- **Profile** : Desktop, driver Intel open-source, greeter SDDM
- **Additional packages** : `git` (minimum, pour bootstrap la suite)

---

## 2. Premier boot — bootstrap paru

```bash
sudo pacman -S --needed base-devel
git clone https://aur.archlinux.org/paru.git
cd paru
makepkg -si
```

## 3. Mirror rapide (optionnel mais utile)

```bash
echo "Server = https://geo.mirror.pkgbuild.com/\$repo/os/\$arch" | sudo tee /etc/pacman.d/mirrorlist
sudo pacman -Syy
```

## 4. Chaotic-AUR

```bash
sudo pacman-key --recv-key 3056513887B78AEB --keyserver keyserver.ubuntu.com
sudo pacman-key --lsign-key 3056513887B78AEB
sudo pacman -U 'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-keyring.pkg.tar.zst' 'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-mirrorlist.pkg.tar.zst'
echo -e "\n[chaotic-aur]\nInclude = /etc/pacman.d/chaotic-mirrorlist" | sudo tee -a /etc/pacman.conf
sudo pacman -Syy
```

## 5. Installer la liste de paquets perso

Garder une copie à jour de `pkglist-cli-only.txt` sur un disque externe. Avant d'installer :

```bash
sed -i '/^paru-debug$/d; /^videodownloader-debug$/d' pkglist-cli-only.txt
paru -S --needed - < pkglist-cli-only.txt
```

- Si conflit `power-profiles-daemon` / `tuned-ppd` → répondre `y` pour retirer `tuned-ppd`, garder `power-profiles-daemon`.
- Prompts de provider AUR (containerlab, gns3-gui) → Entrée pour le défaut, ou choisir la variante voulue.

## 6. Btrfs — swapfile isolé (obligatoire avant tout snapshot)

```bash
sudo btrfs subvolume create /swap
sudo btrfs filesystem mkswapfile --size 8G /swap/swapfile
sudo swapon /swap/swapfile
```
Mettre à jour `/etc/fstab` : `/swap/swapfile none swap sw 0 0` (retirer l'ancienne entrée `/swapfile` si présente).

*Sans ça, Timeshift échoue avec "Text file busy" sur tout snapshot Btrfs.*

## 7. Timeshift

Configurer en mode **Btrfs**, `@home` inclus, via le wizard graphique (`timeshift-launcher`). Créer un premier snapshot une fois le CLI stable, avant d'installer le GUI.

## 8. Hook pacman (snapshot auto avant install/upgrade/remove)

```bash
cd ~/system-scripts/pacman-hooks
./install.sh
```

## 9. Montage des disques secondaires (VM storage, ISO storage)

Toujours identifier par **UUID**, jamais par nom de device :
```bash
blkid | grep -E "UUID_VM_STORAGE|UUID_ISO_STORAGE"
sudo mkdir -p /var/lib/libvirt/images /home/$USER/ISOs
sudo mount UUID=<uuid_vm_storage> /var/lib/libvirt/images
sudo mount UUID=<uuid_iso_storage> /home/$USER/ISOs
```
Ajouter à `/etc/fstab` avec ces mêmes UUID pour montage automatique au boot.

---

## 10. HyDE — installation

```bash
sudo pacman -S luarocks   # OBLIGATOIRE avant install.sh, sinon échec du venv Lua
git clone --depth 1 https://github.com/HyDE-Project/HyDE ~/HyDE
cd ~/HyDE/Scripts
./install.sh
```
Sélectionner les dotfiles extra voulus (zsh, hyprlock, hypridle, fastfetch, etc.) quand demandé.

## 11. hyprquery (hyq) — dépendance silencieuse critique

```bash
paru -S hyprquery-git
```
**Sans ce paquet, `theme.select` ne peut pas correctement lire/appliquer les variables des thèmes** — il retombe sur des défauts (Bibata, Tela-circle-dracula) peu importe ce qui est écrit dans `hypr.theme`. C'est la cause racine la plus fréquente de "mon thème n'est pas pris en compte".

## 12. Profil dconf HyDE — version simplifiée qui évite la corruption

```bash
mkdir -p ~/.config/dconf/profile
echo "user-db:user" > ~/.config/dconf/profile/hyde_hyprland
```

⚠️ **Ne pas ajouter `system-db:hyde_hyprland` en seconde ligne.** Cette base système n'est jamais compilée dans `/etc/dconf/db/` sur une install manuelle — chaque appel `gsettings` génère alors un warning stderr (`unable to open file '/etc/dconf/db/hyde_hyprland'... expect degraded performance`). Certains outils (nwg-look notamment) capturent stdout+stderr ensemble et **écrivent ce warning directement dans les fichiers de config générés** (`.gtkrc-2.0`, `xsettingsd.conf`), corrompant les valeurs de police/rendu et causant des glitches visuels qui s'aggravent à chaque relance. `user-db:user` seul suffit largement et évite ce problème à la source.

Sans ce profil (même minimal), tout `gsettings set` échoue avec "not writable" — pas seulement le theming, n'importe quel réglage GTK/GNOME.

Pour qu'il persiste automatiquement s'il disparaît (comportement observé après un restore Timeshift), ajouter dans `~/.config/zsh/user.zsh` :
```bash
[[ -f ~/.config/dconf/profile/hyde_hyprland ]] || {
    mkdir -p ~/.config/dconf/profile
    echo "user-db:user" > ~/.config/dconf/profile/hyde_hyprland
}
```

## 13. Icon theme / cursor theme / cursor size — la vraie source de vérité

**Ne pas passer par `config.toml`.** Éditer directement chaque `hypr.theme`, juste après la déclaration `$GTK_THEME` :

```bash
for theme in ~/.config/hyde/themes/*/hypr.theme; do
    sed -i 's/^\$ICON_THEME.*/\$ICON_THEME = BeautySolar/' "$theme"
    sed -i '/^\$CURSOR_THEME/d; /^\$CURSOR_SIZE/d' "$theme"
    sed -i '/^\$ICON_THEME/a $CURSOR_THEME = Sweet-cursors\n$CURSOR_SIZE = 24' "$theme"
done
```

⚠️ Utiliser l'ancre `^` (début de ligne) dans les patterns `sed`, sinon ça matche aussi les lignes `exec = gsettings set ... $ICON_THEME` plus bas dans le fichier et crée un doublon.

Résultat attendu par thème :
```ini
$GTK_THEME = Decay-Green
$ICON_THEME = BeautySolar
$CURSOR_THEME = Sweet-cursors
$CURSOR_SIZE = 24
$COLOR_SCHEME = prefer-dark
```

`$COLOR_SCHEME` n'accepte que `prefer-dark` / `prefer-light` / `default` — ce n'est **pas** un endroit pour mettre le nom d'un autre thème.

### Réutiliser la palette de couleurs d'un thème dans un autre

Pour appliquer les couleurs (bordures, blur) d'un thème à un autre tout en gardant ses propres icônes/curseur/gtk-theme : copier les blocs `general {}`, `group {}`, `decoration {}` du thème source vers le thème cible, sans toucher aux 5 lignes de variables en haut du fichier.
```bash
sed -n '/^general {/,/^}/p; /^group {/,/^}/p; /^decoration {/,/^}/p' ~/.config/hyde/themes/'Decay Green'/hypr.theme
```
Puis remplacer manuellement les blocs correspondants dans le thème cible.

## 14. Copier icônes / curseurs / wallpapers perso depuis le backup

```bash
BACKUP=/chemin/vers/backup
mkdir -p ~/.icons ~/.local/share/icons ~/.themes ~/.local/share/themes
cp -r "$BACKUP/.icons/"* ~/.icons/
cp -r "$BACKUP/.local/share/icons/"* ~/.local/share/icons/
cp -r "$BACKUP/.themes/"* ~/.themes/
cp -r "$BACKUP/.local/share/themes/"* ~/.local/share/themes/
```

Vérifier qu'aucun `index.theme` copié ne contient de section dupliquée (ex. `[actions/scalable]` deux fois avec des `Context` différents — renommer la deuxième occurrence selon son vrai `Context`, ex. `[status/scalable]`). Une section dupliquée fait échouer `gtk-update-icon-cache` silencieusement.

Pour ajouter des wallpapers perso à tous les thèmes existants d'un coup :
```bash
for dir in ~/.config/hyde/themes/*/wallpapers/; do
    cp ~/Pictures/mes-wallpapers/* "$dir"
done
```

## 15. Appliquer le thème

```bash
hyde-shell theme.select
```
Choisir le thème voulu. Vérifier dans le récap affiché : `Icon theme`, `Cursor theme`, `Cursor size` doivent correspondre à ce qui a été mis dans `hypr.theme`.

Fermer/rouvrir les apps GTK (waybar, rofi, timeshift, etc.) après un changement de thème — **les apps GTK déjà ouvertes ne se remettent pas à jour à chaud** :
```bash
killall waybar; hyde-shell waybar
```

## 16. nwg-look — ajuster manuellement le thème GTK

```bash
nwg-look
```
Vérifier/sélectionner le bon thème GTK, appliquer. Nécessite le profil dconf simplifié du §12 pour ne pas corrompre `~/.gtkrc-2.0` et `~/.config/xsettingsd/xsettingsd.conf`.

Si un fichier généré contient une valeur bizarre (texte multi-lignes au lieu d'un simple mot comme `rgb`), la clé gsettings correspondante a été polluée par un warning capturé dans une exécution précédente. Fix :
```bash
gsettings set org.gnome.desktop.interface font-rgba-order 'rgb'
```
(remplacer `font-rgba-order` par la clé concernée si c'en est une autre), puis relancer `nwg-look` et vérifier que le fichier exporté est propre.

`xsettingsd` (propage les settings en live aux apps XWayland) n'est pas installé par défaut :
```bash
sudo pacman -S xsettingsd
```

---

## 16.5. hyprlock — layout manquant après install

Si `Win+L` (ou `hyprlock`) affiche `[hyprlock] Error :: Layout 'HyDE' not found`, c'est que le dotfile `hyprlock` n'a jamais été déployé (souvent parce qu'il n'était pas sélectionné au prompt "Discovered dots" de `./install.sh`, ou parce que le déployeur a raté ce dossier précis malgré un message "installed" trompeur).

**1. Réinstaller le dotfile hyprlock :**
```bash
cd ~/HyDE/Scripts
./install.sh
```
Au prompt "Discovered dots", sélectionner le numéro correspondant à **hyprlock** (généralement `7`).

**2. Copier manuellement les layouts** (le déployeur ne copie pas ce dossier correctement même après l'étape 1 — vérifier avec `ls` après, ne jamais se fier uniquement au message "copied") :
```bash
mkdir -p ~/.config/hypr/hyprlock
cp ~/HyDE/Configs/.config/hypr/hyprlock/*.conf ~/.config/hypr/hyprlock/
ls ~/.config/hypr/hyprlock/   # doit contenir HyDE.conf, Anurati.conf, theme.conf, etc.
```

**3. Régénérer et tester :**
```bash
hyde-shell hyprlock --reload
hyprlock
```

**4. Fixer le PATH manquant pour font.sh/battery.sh** (bonus — évite deux erreurs cosmétiques dans les logs hyprlock, `command not found`) :
```bash
echo 'export PATH="$PATH:$HOME/.local/lib/hyde"' >> ~/.config/zsh/user.zsh
```
Ouvrir un nouveau terminal, puis vérifier :
```bash
which font.sh battery.sh
```

### Changer de layout hyprlock

Sélection interactive (menu rofi listant tous les `.conf` disponibles) :
```bash
hyde-shell hyprlock --select
```

Prévisualiser un layout sans l'appliquer :
```bash
hyde-shell hyprlock --test-preview Anurati
```
(nom du fichier `.conf` sans l'extension — HyDE, Anurati, "Arfan on Clouds", "IBM Plex", "IMB Xtented", "SF Pro", greetd, greetd-wallbash)

### Changer le thème de couleurs de hyprlock

Les couleurs (`$wallbash_pry4_rgba` etc.) suivent le thème HyDE global, pas un réglage propre à hyprlock :
```bash
hyde-shell theme.select
```

---

## 17. Zsh — désactiver le message "no plugin system"

Dans `~/.config/zsh/.zshenv`, la ligne doit être placée **avant** la boucle `for file in conf.d/*.zsh` :
```bash
sed -i '/^for file in/i export HYDE_ZSH_NO_PLUGINS=1' ~/.config/zsh/.zshenv
```

## 18. Starship — prompt correct

Dans `~/.config/zsh/user.zsh` :
```bash
echo 'HYDE_ZSH_PROMPT=0' >> ~/.config/zsh/user.zsh
echo 'export STARSHIP_CONFIG=~/.config/starship/starship.toml' >> ~/.config/zsh/user.zsh
```
(Adapter le chemin si `starship.toml` n'est pas à cet emplacement non standard.)

⚠️ Vérifier que `user.zsh` ne contient que ces overrides, pas une copie complète de `.zshrc` — un restore de backup peut y avoir collé le mauvais contenu par erreur.

---

## 19. Apps GTK lancées en root (Dolphin --sudo, Timeshift, virt-manager)

```bash
sudo mkdir -p /root/.config/gtk-3.0 /root/.local/share /root/.config/dconf

sudo ln -sf /home/$USER/.icons /root/.icons
sudo ln -sf /home/$USER/.themes /root/.themes
sudo ln -sf /home/$USER/.local/share/icons /root/.local/share/icons
sudo ln -sf /home/$USER/.local/share/themes /root/.local/share/themes
sudo ln -sf /home/$USER/.config/gtk-3.0/settings.ini /root/.config/gtk-3.0/settings.ini
sudo ln -sf /home/$USER/.config/dconf/user /root/.config/dconf/user
```

Dans `~/.config/gtk-3.0/settings.ini`, s'assurer que :
```ini
gtk-application-prefer-dark-theme=1
```
(sinon le thème charge en variante claire même avec le bon `gtk-theme-name`).

Pour Dolphin spécifiquement, utiliser `dolphin --sudo` plutôt que `sudo dolphin` ou `pkexec dolphin` (ces deux derniers cassent l'affichage Wayland avec "could not connect to display").

---

## 21. Remplacer hyprlock + SDDM par qylock (Darkkal44/qylock)

Migration validée du thème SDDM par défaut (sddm-astronaut-theme/Candy) et de hyprlock vers le thème **clockwork/orbital** de [Darkkal44/qylock](https://github.com/Darkkal44/qylock).

### 21.1. Installation SDDM (login screen)

```bash
sudo pacman -S --needed sddm qt6-declarative qt6-5compat qt6-svg qt6-multimedia qt6-multimedia-ffmpeg gst-plugins-base gst-plugins-good gst-plugins-bad gst-plugins-ugly
git clone https://github.com/Darkkal44/qylock.git ~/qylock
cd ~/qylock
chmod +x sddm.sh && ./sddm.sh
```
Choisir Qt6 (Modern), le thème voulu (ex. Clockwork → Orbital), mode Dark.

### 21.2. Conflit de config SDDM — le thème ne s'applique pas

SDDM charge `/etc/sddm.conf` puis `/etc/sddm.conf.d/*.conf` en ordre alphabétique (le dernier gagne). HyDE pose `Current=sddm-astronaut-theme` dans `/etc/sddm.conf` **et** `Current=Candy` dans `/etc/sddm.conf.d/the_hyde_project.conf`, qui écrasent le `theme.conf` de qylock.

```bash
grep -rH "Current" /etc/sddm.conf /etc/sddm.conf.d/
sudo sed -i 's/Current=sddm-astronaut-theme/Current=orbital/' /etc/sddm.conf
sudo sed -i '/^Current=Candy$/d' /etc/sddm.conf.d/the_hyde_project.conf
grep -rH "Current" /etc/sddm.conf /etc/sddm.conf.d/   # un seul Current=orbital doit rester
```

Test sans casser la session, puis activation réelle :
```bash
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/orbital
sudo systemctl restart sddm   # ⚠️ tue la session Hyprland en cours
```

### 21.3. Remplacer hyprlock par le lockscreen Quickshell

```bash
sudo pacman -S --needed quickshell
cd ~/qylock
chmod +x quickshell.sh && ./quickshell.sh
```

**Le vrai point d'entrée HyDE** : `~/.local/lib/hyde/lockscreen.sh` résout le lockscreen à utiliser via des variables d'env, dans cet ordre :
```bash
lockscreen="${HYPRLAND_LOCKSCREEN:-hyprlock}"
lockscreen="${LOCKSCREEN:-$lockscreen}"
lockscreen="${HYDE_LOCKSCREEN:-$lockscreen}"
```
Si un script `<valeur>.sh` existe dans le `PATH`, il est exécuté à la place de `hyprlock`.

**Créer un wrapper** :
```bash
mkdir -p ~/.local/bin
cat > ~/.local/bin/qylock.sh << 'EOF'
#!/usr/bin/env bash
exec ~/.local/share/quickshell-lockscreen/lock.sh "$@"
EOF
chmod +x ~/.local/bin/qylock.sh
echo $PATH | tr ':' '\n' | grep -x "$HOME/.local/bin"   # vérifier qu'il est bien dans le PATH
```

**Déclarer la variable — ⚠️ piège** : la syntaxe Hyprland classique `env = { "VAR", "value" }` ne fonctionne pas avec le wrapper Lua HyDE (assigne une table à une variable ignorée, sans erreur). Il faut `hl.env()`, et **jamais** `$HOME` en texte littéral dans une chaîne Lua (ce n'est pas expansé — utiliser `os.getenv("HOME")` si besoin d'un chemin absolu, ou ici simplement le nom du wrapper puisqu'il est dans le PATH) :
```bash
cat >> ~/.config/hypr/hyprland.lua << 'EOF'

hl.env("HYDE_LOCKSCREEN", "qylock")
EOF
```

**⚠️ `hyprctl reload` ne suffit PAS** — il recharge la config du compositeur (binds, règles fenêtres), pas l'environnement des process déjà lancés. Il faut un **vrai logout/login** pour que `hl.env()` soit injecté dans toute la session :
```bash
loginctl terminate-user $USER   # ou déconnexion/reconnexion manuelle
```

**Vérification après reconnexion** :
```bash
hyde-shell lockscreen --get    # doit retourner "qylock", pas "hyprlock"
hyde-shell lockscreen          # doit lancer le lockscreen quickshell
```

Vérifier aussi qu'`hypridle` n'a pas de verrouillage auto configuré qui pointerait encore vers l'ancien lockscreen :
```bash
systemctl --user status hypridle.service
```

### 21.4. Fix clavier virtuel SDDM

Si `qtvirtualkeyboard` s'affiche automatiquement au login :
```bash
grep -H "InputMethod" /etc/sddm.conf.d/*.conf
sudo sed -i 's/InputMethod=qtvirtualkeyboard/InputMethod=/' /etc/sddm.conf.d/virtualkbd.conf
```

### 21.5. Points de vigilance après update

`sddm.sh` et `quickshell.sh` gèrent deux copies indépendantes du thème — relancer les deux séparément en cas de nouveau commit sur le repo. Aucun hook pacman ne régénère `the_hyde_project.conf` ou `virtualkbd.conf` à ce jour, mais une future update des paquets `hyde`/`sddm-astronaut-theme` pourrait recréer ces fichiers avec leurs valeurs par défaut — revérifier `Current=` et `InputMethod=` après un `pacman -Syu` touchant ces paquets.

---

## 22. Stockage — organisation multi-disques et pièges Timeshift

### Architecture type (2 disques physiques)

| Disque | Partitions | Rôle |
|---|---|---|
| Disque OS | `/`, `/home`, `/var/log`, `/var/cache/pacman/pkg` (Btrfs, subvolumes `@`/`@home`/`@log`/`@pkg`/`@swap`) + `/boot` | Système |
| Second disque | `vm-storage`, `iso-storage`, `backup-storage` (ext4/Btrfs séparés) | VMs libvirt, ISOs, snapshots Timeshift |

Identifier chaque partition par **UUID**, jamais par nom (`nvme0n1`/`nvme1n1` peuvent s'inverser entre deux boots) :
```bash
blkid | grep -E "UUID_1|UUID_2|..."
```

### ⚠️ Piège — Timeshift qui écrit sur le mauvais disque

Timeshift monte son device de snapshot automatiquement à la demande (pas besoin de `fstab`), mais **rien ne l'empêche de pointer par erreur sur `vm-storage` au lieu d'un vrai disque de backup dédié** si le wizard initial n'a pas été configuré avec soin. Vérifier régulièrement :
```bash
sudo timeshift --list | grep -E "UUID|Device"
```
Si l'UUID affiché correspond à `vm-storage` plutôt qu'à `backup-storage`, reconfigurer via `sudo timeshift-launcher` → Settings → Snapshot Location.

**Changer le device ne migre pas les anciens snapshots automatiquement.** Pour les récupérer sans les gonfler (les snapshots RSYNC utilisent des hardlinks entre eux pour économiser l'espace) :
```bash
# Toujours utiliser -H pour préserver les hardlinks, sinon la taille peut doubler
sudo rsync -avhH --progress /ancien/chemin/timeshift/ /nouveau/disque/timeshift-temp/
# Puis déplacer (pas copier) dans le vrai dossier snapshots/ géré par Timeshift, si les deux sont sur la même partition :
sudo mv /nouveau/disque/timeshift-temp/snapshots/* /nouveau/disque/timeshift/snapshots/
sudo timeshift --list   # vérifier que tous les snapshots sont bien reconnus avant de supprimer l'original
```

### Monter un disque de backup en permanence

```bash
sudo mkdir -p /mnt/backup-storage
sudo mount UUID=<uuid> /mnt/backup-storage
# ajouter à /etc/fstab pour un montage auto au boot si souhaité
```

### Comparer un backup externe au home actuel après une réinstall

Un `diff` sur les seuls noms de dossiers top-level (rapide, lisible) plutôt qu'un `rsync` complet en dry-run (peut sortir 100k+ lignes sur un gros repo) :
```bash
diff <(sudo ls /chemin/vers/backup/ | sort) <(ls -a ~/ | sort) | grep "^<"
```
Ça isole ce qui existe uniquement dans le backup — trier ensuite entre vraies données perso (à restaurer) et résidus réinstallables (repos git, logs de session, anciennes configs déjà remplacées).

Restaurer un dossier précis, hardlinks/permissions préservés :
```bash
rsync -avh --progress /chemin/vers/backup/NomDossier/ ~/NomDossier/
```

Regrouper le bruit non-critique plutôt que le laisser épars à la racine du home :
```bash
mkdir -p ~/old-backup-misc
sudo cp -r /chemin/vers/backup/{fichier1,dossier2,...} ~/old-backup-misc/
sudo chown -R $USER:$USER ~/old-backup-misc
```

---

## 23. libvirt / KVM — restauration des VMs

```bash
sudo pacman -S --needed libvirt qemu-full virt-manager dnsmasq
sudo usermod -aG libvirt $USER
# déconnexion/reconnexion nécessaire pour le groupe
sudo systemctl enable --now libvirtd
```

Restaurer depuis les XML exportés (`virsh dumpxml`/`net-dumpxml` sauvegardés à l'avance) :
```bash
BACKUP_XML=/chemin/vers/libvirt-xml

for f in "$BACKUP_XML"/net-*.xml; do
    sudo virsh net-define "$f"
done

for f in "$BACKUP_XML"/*.xml; do
    [[ "$f" != *"/net-"* && "$f" != *"/pool-"* ]] && sudo virsh define "$f"
done

for net in $(sudo virsh net-list --all --name); do
    sudo virsh net-start "$net" 2>/dev/null
    sudo virsh net-autostart "$net"
done
```

Si un `qemu-system-x86_64: Display 'sdl' is not available` apparaît sur une VM lancée manuellement (hors virt-manager) : installer `qemu-full` avec tous les backends d'affichage :
```bash
sudo pacman -S qemu-full qemu-ui-gtk qemu-ui-sdl
```

---

## Résumé — les causes racines à connaître par cœur

| Symptôme | Cause | Fix |
|---|---|---|
| Thème/icônes/curseur pas appliqués après `theme.select` | `hyprquery-git` absent | `paru -S hyprquery-git` |
| `gsettings set` échoue "not writable" | Profil dconf `hyde_hyprland` manquant | Le recréer (§12) |
| Fichiers générés par nwg-look contiennent du texte corrompu / glitch visuel | Profil dconf avec `system-db:hyde_hyprland` → warning capturé et écrit dans les fichiers de config, valeur gsettings polluée qui s'aggrave à chaque relance | Profil dconf en `user-db:user` seul (§12) + reset la clé gsettings polluée avec une valeur propre |
| App root (Dolphin, Timeshift, virt-manager) reste en Adwaita clair | Pas d'accès aux thèmes/dconf de l'user | Symlinks vers `/root` (§19) |
| `hyprctl keyword ...` renvoie "can't work with non-legacy parsers" | Hyprland en config Lua, pas `.conf` | Utiliser `hyprctl eval` à la place |
| `hyprlock` / `Win+L` → "Layout 'HyDE' not found" | Dotfile `hyprlock` jamais déployé (dossier `~/.config/hypr/hyprlock/` absent, même si l'install dit "copied") | Réinstaller le dotfile + copier manuellement depuis `~/HyDE/Configs/.config/hypr/hyprlock/` (§16.5) |
| Scripts HyDE (`font.sh`, `battery.sh`...) → "command not found" en CLI mais fonctionnent depuis Hyprland | `~/.local/lib/hyde` absent du `$PATH` shell (présent côté Hyprland via `env.lua`, pas hérité par zsh) | Ajouter le chemin dans `user.zsh` (§16.5) |
| `hl.env("VAR", "value")` sans effet après `hyprctl reload` | `hyprctl reload` ne recharge que le compositeur, pas l'environnement des process déjà lancés | Vrai logout/login (`loginctl terminate-user $USER`) après tout ajout de `hl.env()` |
| Erreur Lua "File not found: $HOME/..." | `$HOME` est du texte littéral en Lua, jamais expansé comme en bash | Utiliser `os.getenv("HOME")` pour un chemin absolu, ou un nom de script déjà dans le `$PATH` |
