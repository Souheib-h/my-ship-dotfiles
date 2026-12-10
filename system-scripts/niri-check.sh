#!/usr/bin/env bash
# niri-check.sh : diagnostic lecture seule de la session niri + DMS (My-ship)
G='\e[32m'; Y='\e[33m'; R='\e[31m'; B='\e[1;36m'; D='\e[2m'; N='\e[0m'
W=0; F=0
ok()   { printf "  ${G}ok${N}    %s\n" "$*"; }
warn() { printf "  ${Y}warn${N}  %s\n" "$*"; W=$((W+1)); }
fail() { printf "  ${R}FAIL${N}  %s\n" "$*"; F=$((F+1)); }
info() { printf "  ${D}info${N}  %s\n" "$*"; }
sec()  { printf "\n${B}== %s${N}\n" "$*"; }
NIRI="$HOME/.config/niri"
DOT=(git --git-dir="$HOME/.dotfiles" --work-tree="$HOME")
json_ok() { python -c 'import json,sys; json.load(open(sys.argv[1]))' "$1" 2>/dev/null; }

sec "Versions"
info "$(niri --version 2>/dev/null)"
info "kernel $(uname -r)"
info "$(pacman -Qo "$(command -v dms)" 2>/dev/null | awk '{print $(NF-1), $NF}')"
info "$(pacman -Qo "$(command -v qs)" 2>/dev/null | awk '{print $(NF-1), $NF}')"

sec "Session"
[ "$XDG_CURRENT_DESKTOP" = niri ] && ok "XDG_CURRENT_DESKTOP=niri" \
  || warn "XDG_CURRENT_DESKTOP=$XDG_CURRENT_DESKTOP (lancer le script depuis niri)"
envs=$(systemctl --user show-environment)
for v in WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP; do
  grep -q "^$v=" <<<"$envs" && ok "systemd connait $v" || fail "systemd ne connait pas $v"
done
systemctl --user is-active -q niri.service && ok "niri.service actif" || warn "niri.service inactif"

sec "niri"
niri validate >/dev/null 2>&1 && ok "config valide" || fail "niri validate echoue"
for f in outputs windowrules cursor layout input colors wpblur alttab binds; do
  grep -q "include \"dms/$f.kdl\"" "$NIRI/config.kdl" || warn "include dms/$f.kdl absent"
done
ok "includes DMS verifies"
grep -q 'QT_QPA_PLATFORMTHEME "qt6ct"' "$NIRI/config.kdl" && ok "Qt -> qt6ct" || warn "QT_QPA_PLATFORMTHEME absent"
n=$(find "$NIRI" -maxdepth 1 -name 'config.kdl.*' | wc -l)
[ "$n" -eq 0 ] && ok "aucune copie de config.kdl qui traine" || warn "$n copie(s) config.kdl.* dans ~/.config/niri"

sec "DMS"
n=$(pgrep -cx qs); [ "$n" -eq 1 ] && ok "1 instance quickshell" || fail "$n instance(s) quickshell (attendu 1)"
systemctl --user is-enabled -q dms 2>/dev/null && warn "dms.service active en plus de spawn-at-startup" \
  || ok "dms.service desactive (lance par niri)"
json_ok ~/.config/dms/settings.json && ok "settings.json valide" || fail "settings.json invalide"
json_ok ~/.config/dms/themes/decay-green/theme.json && ok "theme Decay Green valide" || fail "theme.json invalide"

sec "Portails"
systemctl --user is-active -q xdg-desktop-portal && ok "xdg-desktop-portal actif" || fail "xdg-desktop-portal inactif"
systemctl --user is-active -q xdg-desktop-portal-gtk && ok "backend GTK actif" \
  || info "backend GTK pas encore demarre (normal s'il n'a pas servi)"
[ "$(systemctl --user is-enabled xdg-desktop-portal-gnome 2>/dev/null)" = masked ] \
  && ok "backend GNOME masque" || warn "backend GNOME non masque"
pgrep -x nautilus >/dev/null && warn "nautilus tourne en fond (verifier le CPU)" || ok "pas de nautilus en fond"

sec "Services en echec"
s=$(systemctl --failed --no-legend --plain | awk '{print $1}' | xargs)
[ -z "$s" ] && ok "systeme : aucun" || fail "systeme : $s"
u=$(systemctl --user --failed --no-legend --plain | awk '{print $1}' | xargs)
[ -z "$u" ] && ok "utilisateur : aucun" || fail "utilisateur : $u"

sec "Applications par defaut"
chk() { local got; got=$(xdg-mime query default "$1")
  [ "$got" = "$2" ] && ok "$1 -> $got" || warn "$1 -> ${got:-rien} (attendu $2)"; }
chk image/png org.kde.gwenview.desktop
chk inode/directory org.kde.dolphin.desktop
info "https -> $(xdg-mime query default x-scheme-handler/https)"

sec "Polices et theme"
fc-list | grep -q "JetBrainsMono Nerd Font" && ok "JetBrainsMono Nerd Font installee" || fail "JetBrainsMono absente"
fc-match -v "JetBrainsMono Nerd Font" | grep -q 'rgba: 1' && ok "rendu sous-pixel RGB" || warn "rendu sous-pixel non actif"
info "GTK icones : $(grep -h '^gtk-icon-theme-name' ~/.config/gtk-3.0/settings.ini 2>/dev/null | cut -d= -f2)"
info "GTK curseur : $(grep -h '^gtk-cursor-theme-name' ~/.config/gtk-3.0/settings.ini 2>/dev/null | cut -d= -f2)"
info "Qt icones : $(grep -h '^icon_theme' ~/.config/qt6ct/qt6ct.conf 2>/dev/null | cut -d= -f2)"

sec "Restes Hyprland / HyDE"
left=""
for p in Hyprland waybar hypridle hyprpaper swaync dunst rofi; do pgrep -x "$p" >/dev/null && left="$left $p"; done
[ -z "$left" ] && ok "aucun processus HyDE actif" || warn "tournent sous niri :$left"
pacman -Q xdg-desktop-portal-hyprland >/dev/null 2>&1 && info "xdg-desktop-portal-hyprland installe (sans effet sous niri)"

sec "Ressources"
free -h | awk 'NR==2{print "  RAM : "$3" / "$2}'
printf "  charge : %s\n" "$(cut -d' ' -f1-3 /proc/loadavg)"
echo "  top memoire :"
ps -eo rss,comm --sort=-rss | awk 'NR>1&&NR<=6{printf "    %6.0f Mo  %s\n",$1/1024,$2}'
while read -r cpu cmd; do
  awk -v c="$cpu" 'BEGIN{exit !(c>50)}' && warn "$cmd a ${cpu}% CPU"
done < <(ps -eo pcpu,comm --sort=-pcpu | awk 'NR>1 && $2!="ps"' | head -3)
df -h / /home 2>/dev/null | awk 'NR>1{print "  disque "$6" : "$3" / "$2" ("$5")"}'

sec "Journal (ce demarrage, erreurs)"
c=$(journalctl -b -p 3 -q --no-pager 2>/dev/null | wc -l); info "systeme : $c ligne(s) d'erreur"
echo "  utilisateur, erreurs les plus frequentes :"
journalctl --user -b -p 3 -q --no-pager -o cat 2>/dev/null | sort | uniq -c | sort -rn | head -6 \
  | awk '{c=$1; $1=""; printf "    %4d x%s\n", c, substr($0,1,110)}'

sec "Virtualisation"
if systemctl is-active -q libvirtd || systemctl is-active -q virtqemud; then ok "libvirt actif"; else warn "libvirt inactif"; fi
virsh -c qemu:///system net-list --all 2>/dev/null | awk 'NR>2&&NF{print "  reseau "$1" : "$2}'

sec "Dotfiles"
m=$("${DOT[@]}" status --porcelain -uno 2>/dev/null | wc -l)
[ "$m" -eq 0 ] && ok "aucune modification non commitee" || warn "$m fichier(s) suivi(s) modifie(s)"
a=$("${DOT[@]}" rev-list --count @{u}..HEAD 2>/dev/null)
[ "${a:-0}" -eq 0 ] && ok "tout est pousse sur GitHub" || warn "$a commit(s) pas encore pousse(s)"

sec "Bilan"
printf "  %d avertissement(s), %d echec(s)\n\n" "$W" "$F"
