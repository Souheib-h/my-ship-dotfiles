# My-ship : guide de reproduction (Arch + niri + DMS, Plasma en secours)

Ce guide ne contient que ce qui a été validé sur la machine. Chaque section dit quoi faire et, quand c'est utile, pourquoi. Le debug et les alternatives écartées sont résumés dans le tableau final.

Machine : ThinkPad E14 Gen 5 (i7-13700H, 32 Go), deux NVMe, hostname `My-ship`, utilisateur `darkvador`.
Sessions SDDM : **niri** (quotidien) et **Plasma** (secours). HyDE et Hyprland ont été retirés le 10 déc. 2026.

---

## 1. Installation de base

- **Chiffrement** : LUKS2 + Secure Boot + TPM2/PIN, documenté dans le dépôt `arch-encrypt-in-place`. Le suivre avant tout le reste.
- **Noyaux** : `linux-zen` au quotidien, `linux-lts` en secours.
- **Disques** : toujours identifier une partition par sa **taille** ou son **UUID**, jamais par son nom. `nvme0n1` et `nvme1n1` s'inversent d'un démarrage à l'autre.
- **Bureau** : `plasma-meta` + `sddm` (Plasma sert de session de secours et fournit Dolphin, Gwenview, KDE Connect…).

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

Les listes sont dans `system-scripts/` :

```bash
sudo pacman -S --needed - < ~/system-scripts/pkglist.txt
paru -S --needed - < ~/system-scripts/pkglist-aur.txt
```

Les régénérer après chaque gros changement (paquets installés explicitement, dépôts officiels et Chaotic d'un côté, AUR de l'autre) :

```bash
pacman -Qqen > ~/system-scripts/pkglist.txt
pacman -Qqem | grep -v -- '-debug$' > ~/system-scripts/pkglist-aur.txt
```

Conflit `power-profiles-daemon` / `tuned-ppd` : garder `power-profiles-daemon` (DMS s'en sert).

## 4. Timeshift

- Mode **RSYNC** (pas Btrfs), vers la partition dédiée `system-backup` (LUKS, ouverte par keyfile au démarrage).
- Instantanés **manuels** avant chaque gros changement, pas de `timeshift-autosnap`.
- Exclusions : `/var/lib/containerd/**`, `/var/lib/waydroid/**`, `/var/tmp/**`, `~/.cache/**`, `~/.vagrant.d/**`. `install.sh` les ajoute s'il trouve la config.

```bash
sudo timeshift --create --comments "avant <changement>"
sudo timeshift --list | grep -E "Device|UUID"   # doit pointer sur system-backup, jamais sur vm-storage
```

**Déplacer des instantanés RSYNC** : toujours `rsync -aH` (les instantanés partagent leurs fichiers par liens physiques, sans `-H` la taille double), puis `timeshift --list` pour vérifier avant de supprimer l'original.

## 5. Disques secondaires

Ils sont chiffrés et ouverts au démarrage par keyfile (`/etc/crypttab` + `/etc/cryptsetup-keys.d/`), voir `arch-encrypt-in-place`. Dans `/etc/fstab`, toujours des UUID :

| Partition | Point de montage | Rôle |
|---|---|---|
| vm-storage | `/var/lib/libvirt/images` | Disques des VM |
| iso-storage | `~/ISOs` | ISO |
| Tout | `~/Videos` | Vidéos perso |
| system-backup | monté par Timeshift à la demande | Instantanés système |
| File-backup | `/mnt/file-backup` | Dépôt Borg (Pika Backup) |

---

## 6. niri + Dux Shell (DMS)

### 6.1. Paquets

```bash
paru -S --needed niri dux-shell quickshell matugen xwayland-satellite \
  xdg-desktop-portal-gtk qt6ct-kde kvantum kvantum-qt5 archlinux-xdg-menu \
  ttf-jetbrains-mono-nerd network-manager-applet blueman playerctl brightnessctl grim slurp gwenview
```

`qt6ct-kde` (AUR) remplace `qt6ct` : répondre `y` au conflit.

### 6.2. Configuration (`~/.config/niri/config.kdl`)

Points clés, déjà dans le fichier suivi :

- `spawn-at-startup "dms" "run"` : DMS est lancé par niri. Le service `dms.service` reste **désactivé** (sinon deux instances).
- Mise en page : `center-focused-column "on-overflow"`, `always-center-single-column`, largeurs prédéfinies 0.5 et 0.8 (`Mod+R`). Une fenêtre seule est centrée, deux fenêtres se partagent l'écran, le défilement commence à la troisième.
- `window-rule` : Zen et virt-manager s'ouvrent agrandis (barre visible, pas en plein écran).
- `environment { QT_QPA_PLATFORMTHEME "qt6ct" }` : thème Qt sous niri seulement, Plasma n'est pas touché.
- `prefer-no-csd`, `hotkey-overlay { skip-at-startup }`, `overview { backdrop-color "#13131e" }` (fond Decay pendant que DMS démarre).
- À la fin : les `include "dms/*.kdl"` (couleurs, curseur, souris, écrans, Alt+Tab, flou du fond). **Ces fichiers sont générés par DMS** : on règle ces points dans les paramètres de DMS, jamais à la main, sinon conflit.

Après chaque modification : `niri validate`. niri recharge tout seul une config valide et garde l'ancienne si elle est invalide.

### 6.3. Raccourcis

Règle : les raccourcis Hyprland et KDE gardent leur touche, ceux de niri s'adaptent. `Super+Shift+/` affiche la liste active.

| Touches | Action |
|---|---|
| `Mod+X/E/Z/B/F/C/N/D/A/T/O/S/I` | kitty, Dolphin, Zen, Vivaldi, Firefox, VS Code, nvim, DeaDBeeF, Elisa, Timeshift, Obsidian, Spotify, paramètres |
| `Alt+Space` | virt-manager |
| `Mod+Space`, `Alt+F1` | lanceur DMS |
| `Mod+V`, `Mod+L` | presse-papiers DMS, verrouillage DMS |
| `Mod+W`, `Mod+G` | vue d'ensemble |
| `Mod+Q`, `Alt+F4` | fermer |
| `Mod+J` | basculer la fenêtre dans la colonne voisine (comme Super+J sous Hyprland) |
| `Mod+R`, `Mod+M`, `Mod+Page_Up`, `Mod+Shift+F` | largeur 50/80 %, agrandir jusqu'aux bords, agrandir la colonne, plein écran |
| `Mod+Shift+H/J/K/L`, `Mod+Ctrl+H/J/K/L` | déplacer, redimensionner (comme Krohnkite) |
| `Mod+1..9`, `Mod+Ctrl+1..9`, `Mod+Ctrl+↑/↓` | workspaces (comme KDE) |
| `Mod+Alt+L/K` | disposition du clavier |

Pièges rencontrés :
- L'ordre des modificateurs ne compte pas : `Mod+Shift+Ctrl+X` et `Mod+Ctrl+Shift+X` sont le **même** raccourci, `niri validate` refuse le doublon.
- **Super seul** pour la vue d'ensemble (`Mod { release { toggle-overview; }; }`) n'existe pas dans niri 26.04 (`invalid key: Mod`). À réessayer à la version suivante.

### 6.4. Thème

- **DMS** : thème personnalisé `~/.config/dms/themes/decay-green/theme.json` (palette Decay Green de HyDE), style Classic, police `JetBrainsMono Nerd Font` / `JetBrainsMono Nerd Font Mono`.
- **Modifier `theme.json`** : écrire dans un fichier temporaire puis `mv`, sinon DMS lit le fichier à moitié écrit (« Invalid JSON format ») :
```bash
f=~/.config/dms/themes/decay-green/theme.json
cat > "$f.tmp" <<'EOF'
...
EOF
python -m json.tool "$f.tmp" > /dev/null && mv "$f.tmp" "$f"
```
- **Icônes et curseur** : BeautySolar et Sweet-cursors (24), suivis dans le dépôt. Choisir Sweet comme curseur dans Plasma : Plasma réécrit `~/.config/gtk-3.0/settings.ini`, ce qui aligne aussi les apps GTK.
- **Qt** : style **Kvantum** dans qt6ct (niri) et dans Plasma (`kvantum-dark`), d'où `kvantum` et `kvantum-qt5` à garder.
- **GTK** : thème Decay-Green (`~/.themes`, `~/.local/share/themes`, tous les thèmes gardés). `nwg-look` permet d'en changer sous niri.
- **Polices** : `~/.config/fontconfig/fonts.conf` active l'anticrénelage sous-pixel RGB (`fc-match -v "JetBrainsMono Nerd Font" | grep rgba` doit donner `1`).
- **Apply GTK/Qt colors** de DMS : laissé désactivé, il écrit dans `~/.config/gtk-3.0` et `gtk-4.0`, que Plasma lit aussi.

### 6.5. Portails XDG

`~/.config/xdg-desktop-portal/niri-portals.conf` :
```ini
[preferred]
default=gtk
```
Et le backend GNOME est masqué (`~/.config/systemd/user/xdg-desktop-portal-gnome.service` → `/dev/null`, suivi dans le dépôt).

**Pourquoi** : `xdg-desktop-portal-gnome` 51 tournait en boucle sous niri (100 % CPU, avec un `nautilus` bloqué). Le portail entier restait en `activating`, et toutes les apps GTK4 (Loupe…) se figeaient au lancement (`Failed to register: Timeout was reached`). Conséquence connue : pas de partage d'écran tant que le backend GNOME est masqué. Pour le réactiver plus tard : `systemctl --user unmask xdg-desktop-portal-gnome`, puis ajouter `org.freedesktop.impl.portal.ScreenCast=gnome` et `org.freedesktop.impl.portal.Screenshot=gnome` au fichier.

### 6.6. Démarrage automatique

niri lance les entrées d'autostart XDG via systemd (générateur `systemd-xdg-autostart-generator`). Pour exclure une applet **de niri seulement**, sans toucher à Plasma, on en met une copie dans `~/.config/autostart/` avec `NotShowIn=niri;` juste après `[Desktop Entry]` :

| Applet | Sous niri |
|---|---|
| `nm-applet` | lancée avec `--indicator` (sinon pas d'icône sous Wayland) |
| `blueman` | lancée (fichier système d'origine) |
| `print-applet`, `remmina-applet`, `xapp-sn-watcher` | exclues |

Pièges :
- Si le fichier d'origine a déjà une ligne `NotShowIn`, **ajouter `niri;` à cette ligne** au lieu d'en créer une seconde (clé en double = fichier invalide).
- `desktop-file-validate` signale `niri` comme valeur non enregistrée : à ignorer. Ne surtout pas écrire `X-niri`, qui ne correspondrait jamais à `XDG_CURRENT_DESKTOP=niri`.
- Le service est toujours généré, l'exclusion se vérifie à son démarrage (`ExecCondition`). Contrôle : `systemctl --user cat 'app-<nom>@autostart.service' | grep ExecCondition`.

### 6.7. Applications KDE hors Plasma

- **Menus de Dolphin** (« Ouvrir avec ») : `XDG_MENU_PREFIX=arch- kbuildsycoca6 --noincremental` (paquet `archlinux-xdg-menu`), à relancer après l'installation d'une application si elle n'apparaît pas.
- **Images** : Gwenview par défaut (`~/.config/mimeapps.list`).
- Le journal affiche `Couldn't start kglobalaccel` : normal, ce service n'existe que dans Plasma. Les raccourcis globaux sont gérés par niri.

### 6.8. Démarrage de la session

Mesuré : DMS démarre 0,4 s après niri, puis met 2 à 4 s à charger son interface. Au repos : environ 1,4 Go de RAM (DMS ≈ 310 Mo, niri ≈ 40 Mo).

### 6.9. Plugins DMS

| Plugin | Rôle | À régler |
|---|---|---|
| System Monitor Plus | CPU, RAM et débit réseau dans la barre | Activer *Fixed Text Width* et *Short Network Units*, sinon la barre bouge à chaque mesure |
| Virtual Machine Manager | État et pilotage des VM libvirt | Vérifier qu'il pointe sur `qemu:///system` |
| SSH Connections | Connexions SSH depuis le lanceur (préfixe `;` par défaut, réglable) | Remplir la liste des serveurs (voir ci-dessous) |
| Dank Obsidian | Ouvrir un coffre Obsidian depuis le lanceur (préfixe `\obs`) | **Désactiver l'option Flatpak** si Obsidian vient de pacman, sinon « No results found » |
| Dank Pomodoro Timer | Minuteur de travail | |

Incompatibles avec DMS 2.1.2 : **Media Control Plus** et **Media Controls Plus** (`DankAlbumArt is not a type`). Garder le widget Media intégré.

**Remplir SSH Connections à partir de `~/.ssh/config`** : le plugin ne lit pas ce fichier, il garde sa propre liste dans `~/.config/dms/plugin_settings.json`. Ce bloc y copie tous les alias `Host` (sauf les motifs avec `*` ou `?` et `github.com`). Chaque connexion lance `ssh <alias>` et reprend donc l'utilisateur, le port, la clé et le rebond définis dans `~/.ssh/config`. À relancer après chaque ajout de `Host` :

```bash
f=~/.config/dms/plugin_settings.json
cp "$f" "$f.bak"
awk 'tolower($1)=="host"{for(i=2;i<=NF;i++) if($i !~ /[*?]/ && $i!="github.com") print $i}' ~/.ssh/config \
  | awk '!seen[$0]++' | jq -R '{server: ., options: ""}' | jq -s . > /tmp/ssh-list.json
jq --slurpfile l /tmp/ssh-list.json '.sshConnections.server_list = $l[0]' "$f" > "$f.tmp" && mv "$f.tmp" "$f"
jq -r '.sshConnections.server_list[].server' "$f"
dms restart
```

Retour arrière : `mv "$f.bak" "$f" && dms restart`. Les serveurs tapés à la main hors de la liste vont dans l'historique du plugin (bouton *Clear Host History* pour le vider).

⚠️ Ne pas suivre `~/.config/dms/plugin_settings.json` dans le dépôt : il contient la liste des serveurs, et le dépôt est public.


---

## 7. SDDM : thème qylock orbital

```bash
sudo pacman -S --needed sddm qt6-declarative qt6-5compat qt6-svg qt6-multimedia qt6-multimedia-ffmpeg
git clone https://github.com/Darkkal44/qylock.git ~/qylock
cd ~/qylock && ./sddm.sh        # Qt6 (Modern), Clockwork > Orbital, Dark
grep -rH "Current" /etc/sddm.conf /etc/sddm.conf.d/   # un seul Current=orbital doit rester
sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/orbital
```

- SDDM lit `/etc/sddm.conf` puis `/etc/sddm.conf.d/*.conf` par ordre alphabétique : le dernier `Current=` gagne.
- Clavier virtuel qui s'affiche tout seul : mettre `InputMethod=` (vide) dans le fichier de `/etc/sddm.conf.d/` qui le définit.
- Connexion automatique dans niri après le PIN TPM du disque (`[Autologin]`, `Session=niri`). Le verrouillage est assuré par DMS (couvercle et inactivité).

## 8. Couvercle fermé : verrouiller sans mettre en veille

`system-scripts/logind/lid.conf`, installé par `install.sh` dans `/etc/systemd/logind.conf.d/` : couvercle fermé = verrouillage, jamais de veille (les VM continuent de tourner).

Côté session, niri déclenche aussi le verrouillage de DMS à la fermeture du couvercle (`switch-events { lid-close { spawn "dms" "ipc" "call" "lock" "lock"; } }` dans `config.kdl`).

Côté session, niri déclenche aussi le verrouillage de DMS à la fermeture du couvercle (`switch-events { lid-close { spawn "dms" "ipc" "call" "lock" "lock"; } }` dans `config.kdl`).

## 9. Apps GTK lancées en root (Timeshift, virt-manager)

```bash
sudo mkdir -p /root/.config/gtk-3.0 /root/.local/share
sudo ln -sf /home/$USER/.icons /root/.icons
sudo ln -sf /home/$USER/.themes /root/.themes
sudo ln -sf /home/$USER/.local/share/icons /root/.local/share/icons
sudo ln -sf /home/$USER/.local/share/themes /root/.local/share/themes
sudo ln -sf /home/$USER/.config/gtk-3.0/settings.ini /root/.config/gtk-3.0/settings.ini
```

Pour Dolphin en root : `dolphin --sudo`, jamais `sudo dolphin` ni `pkexec dolphin` (« could not connect to display »).

## 10. libvirt / KVM

```bash
sudo pacman -S --needed libvirt qemu-full virt-manager dnsmasq
sudo usermod -aG libvirt $USER     # se reconnecter ensuite
sudo systemctl enable --now libvirtd
```

**ufw** (politique par défaut : refus en entrée et en routage) bloque le DHCP et la sortie des VM. Pour chaque bridge `virbrN` :
```bash
sudo ufw allow in on virbrN
sudo ufw route allow in on virbrN
```

Restaurer des VM depuis des XML exportés (`virsh dumpxml` / `net-dumpxml`) :
```bash
for f in /chemin/xml/net-*.xml; do sudo virsh net-define "$f"; done
for f in /chemin/xml/*.xml; do [[ "$f" != */net-* && "$f" != */pool-* ]] && sudo virsh define "$f"; done
for n in $(sudo virsh net-list --all --name); do sudo virsh net-start "$n" 2>/dev/null; sudo virsh net-autostart "$n"; done
```

**GPU dans une VM (SPICE + virgl)** : lancer la VM depuis virt-manager (sans client SPICE connecté, virgl part en timeout). Si `virtio-vga-gl` n'est pas proposé malgré les paquets installés, vider le cache des capacités et relancer libvirt :
```bash
sudo rm -f /var/cache/libvirt/qemu/capabilities/*.xml && sudo systemctl restart libvirtd
```

## 11. Diagnostic

```bash
~/system-scripts/niri-check.sh
```

Lecture seule, sans sudo : session, config niri, DMS, portails, services en échec, applications par défaut, polices et thème, ressources, journal, libvirt, état du dépôt. Objectif : `0 avertissement(s), 0 echec(s)`.

Les sauvegardes `config.kdl.backup*` que DMS crée à chaque modification de `config.kdl` se rangent dans `~/.local/share/niri-backups/`.

---

## Résumé : causes racines à connaître

| Symptôme | Cause | Correction |
|---|---|---|
| Apps GTK4 (Loupe…) figées au lancement, `Failed to register: Timeout` | `xdg-desktop-portal-gnome` en boucle sous niri, portail bloqué | Portail GTK par défaut, backend GNOME masqué (§6.5) |
| Toast DMS « Invalid JSON format » alors que le fichier est valide | DMS a lu `theme.json` pendant l'écriture du heredoc | Fichier temporaire + `mv` (§6.4) |
| Écran gris de niri seul à la connexion | DMS pas encore chargé | `backdrop-color` Decay + `skip-at-startup` (§6.2) |
| `niri validate` : raccourci en double | Ordre des modificateurs ignoré par niri | Une seule combinaison par action (§6.3) |
| Réglage niri ignoré | Écrasé par un `include "dms/*.kdl"` placé après | Le régler dans DMS (§6.2) |
| Pas d'icône Wi-Fi dans la zone de notification | `nm-applet` sans `--indicator` ou exclu de niri | Autostart avec `--indicator` (§6.6) |
| Fichier `.desktop` invalide après exclusion | Deux lignes `NotShowIn` | Fusionner en une seule ligne (§6.6) |
| « Ouvrir avec » vide dans Dolphin sous niri | Menus KDE non générés hors Plasma | `kbuildsycoca6` avec `XDG_MENU_PREFIX=arch-` (§6.7) |
| Curseur différent au survol des apps GTK | `gtk-3.0/settings.ini` sur Breeze | Sweet dans les paramètres de Plasma (§6.4) |
| App root en thème clair | Pas d'accès aux thèmes de l'utilisateur | Liens vers `/root` (§9) |
| VM sans réseau après réinstallation | ufw bloque les bridges libvirt | Règles `allow` + `route allow` par bridge (§10) |
| Instantanés Timeshift deux fois plus gros après déplacement | `rsync` sans `-H` | `rsync -aH` (§4) |
