#!/usr/bin/env bash
# system-check.sh : health check of My-ship after the 13-14 Oct work.
# Only checks, except hyde-post-update which re-applies its usual fixes.
#   bash system-check.sh          (add --pika to also test that Pika starts)
set -u
sudo -v || exit 1
BAD=0
ok()  { printf '  \e[32m[ok]\e[0m %s\n' "$*"; }
bad() { printf '  \e[31m[!!]\e[0m %s\n' "$*"; BAD=$((BAD+1)); }
chk() { if bash -c "$2" >/dev/null 2>&1; then ok "$1"; else bad "$1"; fi; }
h()   { printf '\n\e[1m== %s\e[0m\n' "$*"; }
dot() { git --git-dir="$HOME/.dotfiles" --work-tree="$HOME" "$@"; }

h "1. Disks"
use=$(df --output=pcent / | tail -1 | tr -dc 0-9)
[ "$use" -lt 85 ] && ok "/ at ${use}%" || bad "/ at ${use}% (over 85%)"
iso=$(df --output=pcent "$HOME/ISOs" 2>/dev/null | tail -1 | tr -dc 0-9)
[ -n "$iso" ] && { [ "$iso" -lt 95 ] && ok "~/ISOs at ${iso}%" || bad "~/ISOs at ${iso}%"; }
jr=$(journalctl --disk-usage 2>/dev/null | grep -oE '[0-9.]+[MG]' | head -1)
[[ $jr == *M ]] && [ "${jr%%.*}" -le 220 ] 2>/dev/null && ok "journal $jr (cap 200M)" || bad "journal $jr"

h "2. Services"
f=$(systemctl --failed --no-legend | wc -l); fu=$(systemctl --user --failed --no-legend | wc -l)
[ "$f" -eq 0 ] && [ "$fu" -eq 0 ] && ok "no failed units" || { bad "failed units: system $f, user $fu"; systemctl --failed --no-legend; systemctl --user --failed --no-legend; }
chk "ufw active" 'sudo ufw status | grep -q '\''Status: active'\'''
chk "docker.socket enabled (docker on demand)" 'systemctl is-enabled docker.socket'
chk "libvirtd enabled" 'systemctl is-enabled libvirtd'
chk "lid closes = lock (logind)" 'grep -q '\''^HandleLidSwitch=lock'\'' /etc/systemd/logind.conf.d/lid.conf'
chk "luarocks pacman hook present" 'test -f /etc/pacman.d/hooks/luarocks-fetch-fix.hook'

h "3. HyDE / Hyprland (run inside the Hyprland session)"
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  [ -z "$(hyprctl configerrors 2>/dev/null | grep -v '^$')" ] && ok "hyprctl configerrors empty" || bad "hyprctl configerrors not empty"
  chk "Super+J layout-aware bind loaded" 'hyprctl binds -j | grep -q '\''toggle split / orientation'\'''
else bad "not in a Hyprland session, section skipped"; fi
chk "hypridle lock_cmd -> qylock" 'grep -q '\''lock_cmd.*HYDE_LOCKSCREEN=qylock'\'' "$HOME/.config/hypr/hypridle.conf"'
! grep -q 'listener' "$HOME/.config/hypr/hypridle.conf" && ok "hypridle: no idle timers" || bad "hypridle has listeners"
chk "qylock themes link target exists" 'test -d "$HOME/qylock/themes"'
chk "no gtk-4.0/gtk-dark.css (Pika hang)" 'test ! -e "$HOME/.config/gtk-4.0/gtk-dark.css"'
chk "hyde-post-update linked to system-scripts" 'test -L "$HOME/.local/bin/hyde-post-update"'
echo "  --- hyde-post-update (re-applies its own fixes, then checks):"
hpu=$("$HOME/.local/bin/hyde-post-update" 2>&1); echo "$hpu" | sed 's/^/    /'
grep -q '\[!!\]' <<<"$hpu" && BAD=$((BAD+1))

h "4. Timeshift"
sudo timeshift --list 2>/dev/null | grep -E 'snapshots,|Status' | sed 's/^/  /'
chk "excludes: containerd first" 'sudo jq -e '\''.exclude[0]=="/var/lib/containerd/**"'\'' /etc/timeshift/timeshift.json'
chk "excludes: ~/.cache before the dotfiles include" 'sudo jq -e '\''(.exclude|index("/home/darkvador/.cache/**")) < (.exclude|index("+ /home/darkvador/.**"))'\'' /etc/timeshift/timeshift.json'

h "5. Docker stack (hedal-cloud-lab)"
for p in $(sudo docker inspect -f '{{range .Mounts}}{{.Source}} {{end}}' $(sudo docker ps -aq) 2>/dev/null | tr ' ' '\n' | grep "^$HOME" | sort -u); do
  [ -e "$p" ] || bad "mount source missing: $p"
done
ok "$(sudo docker ps -aq | wc -l) containers, all bind-mount sources checked"

h "6. libvirt VMs (every disk and backing file exists)"
n=0
for u in $(sudo virsh list --all --uuid); do
  name=$(sudo virsh domname "$u")
  for d in $(sudo virsh domblklist "$u" --details | awk '$2=="disk"{print $4}'); do
    n=$((n+1))
    [ -e "$d" ] || { bad "$name: disk missing $d"; continue; }
    b=$(sudo qemu-img info -U "$d" 2>/dev/null | awk '/^backing file:/{print $3}')
    [ -z "$b" ] || [ -e "$b" ] || bad "$name: backing file missing $b"
  done
done
ok "$n VM disks checked"

h "7. Dotfiles repo"
if [ -d "$HOME/.dotfiles" ]; then
  m=$(dot status --short | wc -l)
  [ "$m" -eq 0 ] && ok "dot: everything committed ($(dot log --oneline | wc -l) commits)" || { bad "dot: $m tracked files modified"; dot status --short | head -10 | sed 's/^/    /'; }
else bad "~/.dotfiles missing"; fi

h "8. Home layout"
for d in Documents/Hedal Lab Alea My-scripts system-scripts hedal-cloud-lab HyDE qylock My-vault; do
  chk "~/$d" "test -d '$HOME/$d'"
done
loose=$(find "$HOME/Downloads" -maxdepth 1 -type f ! -name '*.rar' ! -name 'rescue_codes.jpg' | wc -l)
[ "$loose" -eq 0 ] && ok "Downloads tidy" || bad "Downloads: $loose new loose files (rerun organize-home.sh)"

h "9. Packages"
o=$(pacman -Qqdt | wc -l); echo "  orphans: $o ($(pacman -Qqdt | tr '\n' ' '))"
p=$(sudo find /etc -name '*.pacnew' 2>/dev/null | wc -l); echo "  .pacnew files: $p"

if [ "${1:-}" = "--pika" ]; then
  h "10. Pika starts (12 s test)"
  pkill -f pika-backup; sleep 1
  timeout 12 pika-backup 2>&1 | grep -q 'Loading file' && ok "pika-backup starts" || bad "pika-backup hangs"
  pkill -f pika-backup
fi

printf '\n\e[1m== RESULT: %s\e[0m\n' "$([ $BAD -eq 0 ] && echo 'all good' || echo "$BAD problem(s), see [!!] above")"
