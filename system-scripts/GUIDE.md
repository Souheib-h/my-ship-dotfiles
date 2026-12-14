# Remonter My-ship

Ce guide me sert à remonter la machine si je dois réinstaller. Je n'y mets que ce qui marche vraiment chez moi. Quand une étape m'a fait perdre du temps, je note pourquoi, pour ne pas refaire la même erreur dans six mois.

La machine : un ThinkPad E14 Gen 5 (i7-13700H, 32 Go, deux NVMe), hostname `My-ship`. Dans SDDM j'ai deux sessions, niri pour tous les jours et Plasma en secours. J'ai retiré HyDE et Hyprland le 10 décembre 2026.

---

## 1. Installation de base

Je commence toujours par le chiffrement (LUKS2, Secure Boot, TPM2 avec PIN). Tout est expliqué dans le dépôt `arch-encrypt-in-place`, je ne le répète pas ici.

Ensuite :

- deux noyaux, `linux-zen` pour tous les jours et `linux-lts` au cas où ;
- `plasma-meta` et `sddm` : Plasma me sert de session de secours, et il amène Dolphin, Gwenview et KDE Connect que j'utilise aussi sous niri.

Un truc qui m'a déjà piégé : `nvme0n1` et `nvme1n1` s'inversent d'un démarrage à l'autre. Je repère toujours une partition par sa taille ou son UUID, jamais par son nom.

## 2. paru, miroir et Chaotic-AUR

```bash
sudo pacman -S --needed base-devel git
git clone https://aur.archlinux.org/paru.git && cd paru && makepkg -si

echo "Server = https://geo.mirror.pkgbuild.com/\$repo/os/\$arch" | sudo tee /etc/pacman.d/mirrorlist

sudo pacman-key --recv-key 3056513887B78AEB --keyserver keyserver.ubuntu.com
sudo pacman-key --lsign-key 3056513887B78AEB
sudo pacman -U 'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-keyring.pkg.tar.zst' 'https://cdn-mirror.chaotic.cx/chaotic-aur/chaotic-mirrorlist.pkg.tar.zst'
echo -e "\n[chaotic-aur]\nInclude = /etc/pacman.d/chaotic-mirrorlist" | sudo tee -a /etc/pacman.conf
sudo pacman -Syu
```

## 3. Paquets

Mes listes sont dans `system-scripts/` :

```bash
sudo pacman -S --needed - < ~/system-scripts/pkglist.txt
paru -S --needed - < ~/system-scripts/pkglist-aur.txt
```

Je les régénère après chaque gros changement, sinon elles vieillissent vite (elles contenaient encore tout Hyprland quand je l'ai retiré) :

```bash
pacman -Qqen > ~/system-scripts/pkglist.txt
pacman -Qqem | grep -v -- '-debug$' > ~/system-scripts/pkglist-aur.txt
```

S'il y a un conflit entre `power-profiles-daemon` et `tuned-ppd`, je garde `power-profiles-daemon`, DMS s'en sert.

## 4. Timeshift

Timeshift tourne en mode RSYNC (pas Btrfs) et écrit sur la partition `system-backup`, chiffrée elle aussi et ouverte par keyfile au démarrage. Je prends les instantanés à la main avant chaque gros changement. J'ai essayé `timeshift-autosnap`, je n'en veux pas.

J'exclus `/var/lib/containerd`, `/var/lib/waydroid`, `/var/tmp`, `~/.cache` et `~/.vagrant.d`. `install.sh` les ajoute s'il trouve déjà une config Timeshift.

```bash
sudo timeshift --create --comments "avant <changement>"
sudo timeshift --list | grep -E "Device|UUID"   # doit pointer sur system-backup, jamais sur vm-storage
```

Si un jour je dois déplacer des instantanés, c'est `rsync -aH` et rien d'autre. Les instantanés RSYNC partagent leurs fichiers par liens physiques : sans `-H`, la taille double. Je vérifie avec `timeshift --list` avant de supprimer l'original.

## 5. Disques secondaires

Ils sont chiffrés et s'ouvrent au démarrage avec des keyfiles (`/etc/crypttab` et `/etc/cryptsetup-keys.d/`), c'est aussi dans `arch-encrypt-in-place`. Dans `/etc/fstab` je n'utilise que des UUID.

| Partition | Monté sur | Ce qu'il y a dessus |
|---|---|---|
| vm-storage | `/var/lib/libvirt/images` | les disques des VM |
| iso-storage | `~/ISOs` | les ISO |
| Tout | `~/Videos` | mes vidéos |
| system-backup | monté par Timeshift quand il en a besoin | les instantanés système |
| File-backup | `/mnt/file-backup` | le dépôt Borg de Pika Backup |

---

## 6. niri et Dux Shell (DMS)

### 6.1. Paquets

```bash
paru -S --needed niri dux-shell quickshell matugen xwayland-satellite \
  xdg-desktop-portal-gtk qt6ct-kde kvantum kvantum-qt5 archlinux-xdg-menu \
  ttf-jetbrains-mono-nerd network-manager-applet blueman playerctl brightnessctl grim slurp gwenview
```

`qt6ct-kde` vient de l'AUR et remplace `qt6ct`, il faut répondre `y` au conflit.

### 6.2. La config de niri

Tout est déjà dans `.config/niri/config.kdl`. Ce qui compte :

- DMS est lancé par niri (`spawn-at-startup "dms" "run"`). Le service `dms.service` reste désactivé, sinon je me retrouve avec deux instances.
- La mise en page : une fenêtre seule est centrée, deux fenêtres se partagent l'écran, et ça ne commence à défiler qu'à la troisième. C'est `center-focused-column "on-overflow"`, `always-center-single-column` et deux largeurs prédéfinies, 0.5 et 0.8, que j'alterne avec `Mod+R`.
- Zen et virt-manager s'ouvrent agrandis, barre visible, pas en plein écran.
- `QT_QPA_PLATFORMTHEME "qt6ct"` est dans le bloc `environment` de niri, donc ça ne touche pas Plasma.
- `prefer-no-csd`, `hotkey-overlay { skip-at-startup }` et `overview { backdrop-color "#13131e" }`. Ce dernier évite l'écran gris pendant les deux ou trois secondes où DMS se charge.
- À la fin du fichier, les `include "dms/*.kdl"` (couleurs, curseur, souris, écrans, Alt+Tab, flou du fond). DMS génère ces fichiers lui-même. Ce qu'ils règlent, je le change dans les paramètres de DMS, pas dans `config.kdl` : ils sont lus en dernier et écrasent ce que j'aurais mis avant.

Après chaque modification, `niri validate`. Quand la config est valide, niri la recharge tout seul. Quand elle ne l'est pas, il garde l'ancienne et affiche une erreur, donc rien ne casse.

### 6.3. Raccourcis

Je n'avais aucune envie de réapprendre mes réflexes, alors j'ai gardé les touches que j'avais sous Hyprland et sous KDE. Ce sont les raccourcis par défaut de niri qui ont bougé. `Super+Shift+/` affiche la liste complète.

| Touches | Ce que ça fait |
|---|---|
| `Mod+X/E/Z/B/C/N/D/T/O/S/I` | kitty, Dolphin, Zen, Vivaldi, VS Code, nvim, DeaDBeeF, Timeshift, Obsidian, Spotify, paramètres |
| `Alt+Space` | virt-manager |
| `Mod+Space`, `Alt+F1` | le lanceur de DMS |
| `Mod+V`, `Mod+L` | presse-papiers et verrouillage, via DMS |
| `Mod+W`, `Mod+G` | vue d'ensemble |
| `Mod+Q`, `Alt+F4` | fermer la fenêtre |
| `Mod+J` | faire entrer ou sortir la fenêtre de la colonne voisine, mon ancien Super+J de Hyprland |
| `Mod+R`, `Mod+M`, `Mod+Page_Up`, `Mod+Shift+F` | largeur 50 ou 80 %, agrandir jusqu'aux bords, agrandir la colonne, plein écran |
| `Mod+Shift+H/J/K/L`, `Mod+Ctrl+H/J/K/L` | déplacer et redimensionner, comme avec Krohnkite |
| `Mod+1..9`, `Mod+Ctrl+1..9`, `Mod+Ctrl+↑/↓` | workspaces, comme sous KDE |
| `Mod+Alt+L/K` | disposition du clavier |

J'ai retiré les raccourcis qui lançaient des applications que je n'ai plus (Firefox, Elisa, Orca) : un raccourci vers une app absente ne fait rien, sans aucun message.

Deux choses que j'ai apprises en route. D'abord, niri ignore l'ordre des modificateurs : `Mod+Shift+Ctrl+X` et `Mod+Ctrl+Shift+X` sont le même raccourci, et `niri validate` refuse le doublon. Ensuite, ouvrir la vue d'ensemble avec Super tout seul (`Mod { release { toggle-overview; }; }`) n'existe pas encore dans niri 26.04, ça répond `invalid key: Mod`. À retenter à la prochaine version.

### 6.4. Thème

J'ai repris la palette Decay Green de HyDE dans un thème DMS personnalisé, `~/.config/dms/themes/decay-green/theme.json`, avec le style Classic et la police JetBrainsMono Nerd Font (la version Mono pour le texte à chasse fixe).

Pour modifier `theme.json`, je passe par un fichier temporaire. DMS surveille le fichier et il lui est arrivé de le relire pendant que mon heredoc l'écrivait, d'où un « Invalid JSON format » alors que le fichier final était bon :

```bash
f=~/.config/dms/themes/decay-green/theme.json
cat > "$f.tmp" <<'EOF'
...
EOF
python -m json.tool "$f.tmp" > /dev/null && mv "$f.tmp" "$f"
```

Le reste :

- Icônes BeautySolar et curseur Sweet (taille 24), suivis dans le dépôt. Je choisis aussi Sweet comme curseur dans les paramètres de Plasma : Plasma réécrit `~/.config/gtk-3.0/settings.ini`, et c'est ce qui aligne le curseur des apps GTK.
- Kvantum pour Qt, avec le thème Sweet-Ambar-Blue (suivi dans `.config/Kvantum/`), dans qt6ct sous niri et dans Plasma (`kvantum-dark`). C'est pour ça que je garde `kvantum` et `kvantum-qt5`. qt5ct et qt6ct utilisent les mêmes polices que le reste : Noto Sans 10 et JetBrainsMono Nerd Font Mono.
- qt6ct pointe sur `~/.local/share/color-schemes/DankMatugen.colors`. Ce fichier n'est pas dans le dépôt : DMS le génère à partir de mon thème au premier lancement.
- Decay-Green pour GTK. Je garde tous mes thèmes GTK dans `~/.themes` et `~/.local/share/themes`, et j'en change avec `nwg-look` sous niri.
- `~/.config/fontconfig/fonts.conf` active l'anticrénelage sous-pixel. Pour vérifier : `fc-match -v "JetBrainsMono Nerd Font" | grep rgba` doit répondre `1`.
- fastfetch affiche une image de `~/.config/fastfetch/logo/` (protocole graphique de kitty). Avant, c'était `hyde-shell` qui choisissait le logo. Pour en changer, je modifie `source` dans `.config/fastfetch/config.jsonc`.
- Je laisse « Apply GTK/Qt colors » désactivé dans DMS : il écrit dans `~/.config/gtk-3.0` et `gtk-4.0`, que Plasma lit aussi.

### 6.5. Portails XDG

Celui-là m'a coûté une matinée. `xdg-desktop-portal-gnome` 51 tournait en boucle à 100 % de CPU sous niri, avec un `nautilus` bloqué derrière. Le portail entier restait coincé en « activating », et toutes les apps GTK4 se figeaient au lancement (Loupe répondait `Failed to register: Timeout was reached`).

Ma solution : le portail GTK par défaut, dans `~/.config/xdg-desktop-portal/niri-portals.conf` :

```ini
[preferred]
default=gtk
```

et le backend GNOME masqué. Le masque est un lien vers `/dev/null`, `~/.config/systemd/user/xdg-desktop-portal-gnome.service`, suivi dans le dépôt.

Le prix à payer : pas de partage d'écran tant que le backend GNOME est masqué. Le jour où j'en ai besoin, `systemctl --user unmask xdg-desktop-portal-gnome`, puis j'ajoute ces deux lignes au fichier :

```ini
org.freedesktop.impl.portal.ScreenCast=gnome
org.freedesktop.impl.portal.Screenshot=gnome
```

### 6.6. Applets au démarrage

niri lance les entrées d'autostart XDG par systemd. Pour en exclure une de niri sans toucher à Plasma, je copie son `.desktop` dans `~/.config/autostart/` et j'ajoute `NotShowIn=niri;` juste sous `[Desktop Entry]`.

Ce que ça donne chez moi : `nm-applet` démarre avec `--indicator` (sans ça, pas d'icône sous Wayland), `blueman` démarre normalement, et `print-applet`, `remmina-applet` et `xapp-sn-watcher` sont exclus.

Ce que j'ai appris en le faisant :

- quand le fichier d'origine a déjà une ligne `NotShowIn`, j'ajoute `niri;` à cette ligne. Deux lignes `NotShowIn` rendent le fichier invalide ;
- `desktop-file-validate` se plaint que `niri` n'est pas une valeur officielle. Je l'ignore. Surtout pas `X-niri`, qui ne correspondrait jamais à `XDG_CURRENT_DESKTOP=niri` ;
- le service systemd est généré quoi qu'il arrive, l'exclusion n'est vérifiée qu'au lancement. Pour le contrôler : `systemctl --user cat 'app-<nom>@autostart.service' | grep ExecCondition`.

### 6.7. Les apps KDE hors de Plasma

Sous niri, le menu « Ouvrir avec » de Dolphin était vide. Il faut générer les menus KDE avec le préfixe d'Arch (paquet `archlinux-xdg-menu`), et recommencer si une app récente n'apparaît pas :

```bash
XDG_MENU_PREFIX=arch- kbuildsycoca6 --noincremental
```

Gwenview ouvre mes images (`~/.config/mimeapps.list`). Et quand le journal affiche `Couldn't start kglobalaccel`, c'est normal : ce service n'existe que dans Plasma, sous niri c'est niri qui gère les raccourcis.

### 6.8. Le démarrage de la session

J'ai mesuré : DMS démarre 0,4 seconde après niri, puis met deux à quatre secondes à charger son interface. Au repos, la machine tourne autour de 1,4 Go de RAM, dont 310 Mo pour DMS et 40 Mo pour niri.

### 6.9. Plugins DMS

J'en garde cinq :

| Plugin | À quoi il me sert | Ce que j'ai dû régler |
|---|---|---|
| System Monitor Plus | CPU, RAM et débit réseau dans la barre | *Fixed Text Width* et *Short Network Units*, sinon la barre bouge à chaque mesure |
| Virtual Machine Manager | voir et piloter mes VM libvirt | vérifier qu'il pointe sur `qemu:///system`, et mettre le chemin complet de `~/.local/bin/vm-console` comme commande du visualiseur : ce petit script ouvre la console dans virt-manager. Avec virt-viewer, il faut `virt-viewer --attach` (affichage SPICE local) |
| SSH Connections | me connecter à un serveur depuis le lanceur (préfixe `;` par défaut, je l'ai changé) | lui donner la liste des serveurs, voir plus bas |
| Dank Obsidian | ouvrir un coffre Obsidian depuis le lanceur (préfixe `\obs`) | désactiver l'option Flatpak quand Obsidian vient de pacman, sinon « No results found » |
| Dank Pomodoro Timer | minuteur de travail | rien |

J'ai essayé Media Control Plus et Media Controls Plus pour la musique. Aucun ne marche avec DMS 2.1.2 (`DankAlbumArt is not a type`), je reste sur le widget Media intégré.

SSH Connections ne lit pas `~/.ssh/config`, il garde sa propre liste dans `~/.config/dms/plugin_settings.json`. Plutôt que de taper chaque serveur à la main dans ses réglages, je génère la liste à partir des lignes `Host` de mon `~/.ssh/config`, sans les motifs (`*`, `?`) ni `github.com`. Comme le plugin lance juste `ssh <alias>`, chaque connexion reprend l'utilisateur, le port, la clé et le rebond définis dans `~/.ssh/config`. Je relance ce bloc quand j'ajoute un `Host` :

```bash
f=~/.config/dms/plugin_settings.json
cp "$f" "$f.bak"
awk 'tolower($1)=="host"{for(i=2;i<=NF;i++) if($i !~ /[*?]/ && $i!="github.com") print $i}' ~/.ssh/config \
  | awk '!seen[$0]++' | jq -R '{server: ., options: ""}' | jq -s . > /tmp/ssh-list.json
jq --slurpfile l /tmp/ssh-list.json '.sshConnections.server_list = $l[0]' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
jq -r '.sshConnections.server_list[].server' "$f"
dms restart
```

Si ça tourne mal : `mv "$f.bak" "$f" && dms restart`. Un serveur tapé à la main qui n'est pas dans la liste part dans l'historique du plugin, que je vide avec le bouton *Clear Host History*.

DMS tient à jour `~/.config/dms/plugins.lock.json` avec la liste des plugins installés et leur version exacte. Celui-là est dans le dépôt : il sert de liste de référence pour savoir quoi réinstaller.

Je ne mets pas `plugin_settings.json` dans ce dépôt : il contient la liste de mes serveurs, et le dépôt est public.

Sur une installation neuve, ni les plugins ni leurs réglages ne reviennent avec les dotfiles. Je les réinstalle depuis Settings → Plugins, je refais les réglages du tableau, puis je relance le bloc SSH ci-dessus. Seul le script `vm-console` revient tout seul, avec le dépôt.

---

## 7. SDDM avec le thème qylock orbital

```bash
sudo pacman -S --needed sddm qt6-declarative qt6-5compat qt6-svg qt6-multimedia qt6-multimedia-ffmpeg
git clone https://github.com/Darkkal44/qylock.git ~/qylock
cd ~/qylock && ./sddm.sh        # Qt6 (Modern), Clockwork > Orbital, Dark
grep -rH "Current" /etc/sddm.conf /etc/sddm.conf.d/   # il ne doit rester qu'un Current=orbital
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/orbital
```

SDDM lit `/etc/sddm.conf` puis les fichiers de `/etc/sddm.conf.d/` par ordre alphabétique, et c'est le dernier `Current=` qui gagne. Si le clavier virtuel s'affiche tout seul à la connexion, je vide `InputMethod=` dans le fichier de `/etc/sddm.conf.d/` qui le définit.

Comme le disque demande déjà mon PIN TPM au démarrage, SDDM me connecte directement à niri. C'est DMS qui verrouille ensuite, quand je ferme le couvercle ou après un moment d'inactivité.

Les deux fichiers de config sont dans `system-scripts/sddm/` et `install.sh` les copie dans `/etc/sddm.conf.d/` : `theme.conf` (thème orbital, curseur Sweet) et `zz-autologin.conf` (connexion directe à niri). Plasma écrit aussi un `kde_settings.conf` avec son propre thème, mais il est lu en premier, donc `theme.conf` passe après et gagne. Seul `./sddm.sh` reste à lancer à la main, c'est lui qui installe les fichiers du thème.

## 8. Couvercle fermé : verrouiller sans mettre en veille

Mes VM doivent continuer à tourner quand je ferme le portable. `system-scripts/logind/lid.conf`, qu'`install.sh` copie dans `/etc/systemd/logind.conf.d/`, verrouille la session sans jamais mettre en veille.

niri fait aussi sa part : il appelle le verrouillage de DMS à la fermeture du couvercle, avec `switch-events { lid-close { spawn "dms" "ipc" "call" "lock" "lock"; } }` dans `config.kdl`.

## 9. Les apps GTK lancées en root

Timeshift et virt-manager s'ouvraient en thème clair parce que root n'avait pas accès à mes thèmes. Des liens symboliques règlent ça, et `install.sh` les crée tout seul. Pour mémoire :

```bash
sudo mkdir -p /root/.config/gtk-3.0 /root/.local/share
sudo ln -sf /home/$USER/.icons /root/.icons
sudo ln -sf /home/$USER/.themes /root/.themes
sudo ln -sf /home/$USER/.local/share/icons /root/.local/share/icons
sudo ln -sf /home/$USER/.local/share/themes /root/.local/share/themes
sudo ln -sf /home/$USER/.config/gtk-3.0/settings.ini /root/.config/gtk-3.0/settings.ini
```

Pour Dolphin en root, c'est `dolphin --sudo`. `sudo dolphin` et `pkexec dolphin` répondent « could not connect to display ».

## 10. libvirt et KVM

```bash
sudo pacman -S --needed libvirt qemu-full virt-manager dnsmasq
sudo usermod -aG libvirt $USER     # puis se reconnecter
sudo systemctl enable --now libvirtd
```

Après chaque réinstallation, mes VM n'avaient plus de réseau. C'est ufw : il refuse par défaut le trafic entrant et routé, donc il bloque le DHCP et la sortie des VM. Il faut deux règles par bridge (`ufw allow in on virbrN` et `ufw route allow in on virbrN`). `system-scripts/bin/ufw-libvirt-bridges` les crée pour tous les bridges `virbr*` présents. `install.sh` le lance, mais sur une machine neuve les bridges n'existent pas encore : je le relance après avoir remis mes réseaux libvirt.

Pour remettre des VM à partir de leurs XML exportés (`virsh dumpxml` et `net-dumpxml`) :

```bash
for f in /chemin/xml/net-*.xml; do sudo virsh net-define "$f"; done
for f in /chemin/xml/*.xml; do [[ "$f" != */net-* && "$f" != */pool-* ]] && sudo virsh define "$f"; done
for n in $(sudo virsh net-list --all --name); do sudo virsh net-start "$n" 2>/dev/null; sudo virsh net-autostart "$n"; done
```

Pour l'accélération 3D dans une VM (SPICE et virgl), je la lance depuis virt-manager : sans client SPICE connecté, virgl part en timeout. Une fois, `virtio-vga-gl` n'était pas proposé alors que tout était installé. Le cache des capacités de libvirt était périmé :

```bash
sudo rm -f /var/cache/libvirt/qemu/capabilities/*.xml && sudo systemctl restart libvirtd
```

## 11. Diagnostic

```bash
~/system-scripts/niri-check.sh
```

Il ne fait que lire, sans sudo : la session, la config niri, DMS, les portails, les services en échec, les applications par défaut, le thème, les ressources, le journal, libvirt et l'état de ce dépôt. Je veux voir `0 avertissement(s), 0 echec(s)` à la fin.

DMS laisse une copie `config.kdl.backup*` à chaque fois qu'il modifie `config.kdl`. Je les range dans `~/.local/share/niri-backups/`.

---

## Ce que fait install.sh, et ce qui reste à la main

`install.sh` se relance sans risque, chaque étape vérifie ce qui est déjà fait. Il s'occupe de :

- récupérer les dotfiles (et mettre de côté les fichiers qui gênent) ;
- copier les fichiers système : couvercle (logind), thème et connexion automatique de SDDM ;
- activer les services : NetworkManager, bluetooth, cups, docker, libvirtd, sddm, ufw, cronie, avahi, lm_sensors ;
- m'ajouter aux groupes `libvirt`, `docker` et `uucp` ;
- régler ufw (refus par défaut en entrée et en routage) et ouvrir les bridges libvirt existants ;
- désactiver `dms.service`, recharger systemd (masque du portail GNOME), générer les menus KDE ;
- créer les liens de thèmes pour root ;
- installer tpm et les plugins tmux ;
- ajouter les exclusions Timeshift, si Timeshift est déjà configuré.

Ce que je fais à la main, parce que ça demande un choix, un secret ou une interface graphique :

| Quoi | Pourquoi ce n'est pas automatique | Où c'est expliqué |
|---|---|---|
| Chiffrement, Secure Boot, TPM | demande mes phrases de passe et le BIOS | dépôt `arch-encrypt-in-place` |
| Premier réglage de Timeshift | assistant graphique, choix de la partition | section 4 |
| Fichiers du thème SDDM | `./sddm.sh` pose des questions | section 7 |
| Plugins DMS et leurs réglages | ils s'installent depuis DMS, la liste des serveurs SSH n'est pas publique | section 6.9 |
| Curseur Sweet dans Plasma | réglage graphique de Plasma | section 6.4 |
| `~/.ssh`, `~/.kube`, clés GPG | ce sont des secrets, ils ne vont pas sur GitHub | Bitwarden et sauvegarde Borg |
| Mes VM et leurs réseaux | les XML viennent de ma sauvegarde | section 10 |

---

## Ce qui m'a fait perdre du temps

| Ce que je voyais | La cause | Ce qui a réglé le problème |
|---|---|---|
| Les apps GTK4 (Loupe…) figées au lancement, `Failed to register: Timeout` | `xdg-desktop-portal-gnome` en boucle sous niri | portail GTK par défaut, backend GNOME masqué (6.5) |
| « Invalid JSON format » dans DMS alors que le fichier est bon | DMS a relu `theme.json` pendant l'écriture | fichier temporaire, puis `mv` (6.4) |
| Un écran gris à chaque connexion | DMS pas encore chargé | `backdrop-color` Decay et `skip-at-startup` (6.2) |
| `niri validate` refuse un raccourci en double | niri ignore l'ordre des modificateurs | une seule combinaison par action (6.3) |
| Un réglage de `config.kdl` sans effet | un `include "dms/*.kdl"` l'écrase | le régler dans DMS (6.2) |
| Plus d'icône Wi-Fi dans la barre | `nm-applet` sans `--indicator`, ou exclu de niri | autostart avec `--indicator` (6.6) |
| Un `.desktop` invalide après une exclusion | deux lignes `NotShowIn` | les fusionner (6.6) |
| « Ouvrir avec » vide dans Dolphin | menus KDE jamais générés hors de Plasma | `kbuildsycoca6` avec `XDG_MENU_PREFIX=arch-` (6.7) |
| Le curseur change au survol des apps GTK | `gtk-3.0/settings.ini` resté sur Breeze | Sweet dans les paramètres de Plasma (6.4) |
| Timeshift et virt-manager en thème clair | root n'a pas accès à mes thèmes | liens vers `/root` (9) |
| Les VM sans réseau après une réinstallation | ufw bloque les bridges libvirt | `ufw-libvirt-bridges` (10) |
| Un raccourci qui ne fait rien | il lance une application désinstallée | retirer le raccourci (6.3) |
| Des instantanés Timeshift deux fois plus gros après un déplacement | `rsync` sans `-H` | `rsync -aH` (4) |
