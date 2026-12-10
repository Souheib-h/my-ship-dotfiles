#!/usr/bin/env zsh
# ============================================================================
# .zshrc — darkvador @ My-ship
# ============================================================================

# ── Environment ──────────────────────────────────────────────────────────
export STARSHIP_CONFIG=$HOME/.config/starship.toml
export TERM=xterm-256color
export EDITOR=nvim
export VISUAL=nvim
# export QT_QPA_PLATFORMTHEME=qt5ct          # Pour Qt5
# export QT_QPA_PLATFORMTHEME=qt6ct        # Pour Qt6
export PATH="$HOME/.local/bin:$PATH"

# Kubernetes
export KUBE_EDITOR=nvim
export KUBECONFIG=~/.kube/config

# ── Zinit (plugin manager) ──────────────────────────────────────────────
ZINIT_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}/zinit/zinit.git"

if [ ! -d "$ZINIT_HOME" ]; then
   mkdir -p "$(dirname $ZINIT_HOME)"
   git clone https://github.com/zdharma-continuum/zinit.git "$ZINIT_HOME"
fi

source "${ZINIT_HOME}/zinit.zsh"

# Plugins
zinit light zsh-users/zsh-syntax-highlighting
zinit light zsh-users/zsh-completions
zinit light zsh-users/zsh-autosuggestions
zinit light Aloxaf/fzf-tab

# Snippets Oh-My-Zsh
zinit snippet OMZP::git
zinit snippet OMZP::sudo
zinit snippet OMZP::archlinux
zinit snippet OMZP::kubectl
zinit snippet OMZP::kubectx
zinit snippet OMZP::command-not-found

# Annexes (requis pour certains plugins zinit)
zinit light-mode for \
    zdharma-continuum/zinit-annex-as-monitor \
    zdharma-continuum/zinit-annex-bin-gem-node \
    zdharma-continuum/zinit-annex-patch-dl \
    zdharma-continuum/zinit-annex-rust

# Completions
autoload -Uz compinit && compinit
zinit cdreplay -q

# ── Completion styling ───────────────────────────────────────────────────
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*' menu no
zstyle ':completion:*' completer _expand_alias _complete _ignored   # montre les alias complets
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'ls --color $realpath'
zstyle ':fzf-tab:complete:__zoxide_z:*' fzf-preview 'ls --color $realpath'

# ── Historique ────────────────────────────────────────────────────────────
HISTSIZE=5000
HISTFILE=~/.zsh_history
SAVEHIST=$HISTSIZE
HISTDUP=erase
setopt appendhistory
setopt sharehistory
setopt hist_ignore_space
setopt hist_ignore_all_dups
setopt hist_save_no_dups
setopt hist_ignore_dups
setopt hist_find_no_dups

# ── Keybindings ───────────────────────────────────────────────────────────
bindkey -e
bindkey '^p' history-search-backward
bindkey '^n' history-search-forward
bindkey '^[w' kill-region

# FZF — recherche d'historique sur Ctrl+R
export FZF_DEFAULT_OPTS="--height 40% --layout=reverse --border --inline-info"

fzf-history-widget() {
  local selected_command
  selected_command=$(fc -rl 1 | awk '{$1=""; print substr($0,2)}' | fzf --tac --ansi --preview 'echo {}' --preview-window=up:3:wrap)
  if [[ -n "$selected_command" ]]; then
    LBUFFER="$selected_command"
  fi
}
zle -N fzf-history-widget
bindkey '^r' fzf-history-widget
bindkey '^R' fzf-history-widget

# ── Prompt (starship) ────────────────────────────────────────────────────
eval "$(starship init zsh)"

# ── Navigation ────────────────────────────────────────────────────────────
alias ..='cd ..'
alias ...='cd ../..'
alias .3='cd ../../..'
alias .4='cd ../../../..'
alias .5='cd ../../../../..'

# ── eza (remplace ls) — tous avec --icons=auto pour éviter que clap
# n'avale un chemin en argument comme valeur de --icons ────────────────────
alias l='eza -a --color=always --group-directories-first --icons=auto'
alias ll='eza -lah --color=always --group-directories-first --icons=auto --time-style=long-iso'
alias ls='eza --icons=auto'
alias lt='eza -aT --color=always --group-directories-first --icons=auto'
alias l.='eza -al --color=always --group-directories-first --icons=auto | grep -E "^\."'
alias l.1='eza -al --color=always --group-directories-first --icons=auto ../'
alias l.2='eza -al --color=always --group-directories-first --icons=auto ../../'
alias l.3='eza -al --color=always --group-directories-first --icons=auto ../../../'
alias lsf='ls -lhF --icons=auto'
compdef eza=ls
# ── Utilitaires généraux ─────────────────────────────────────────────────
alias f='fastfetch'
alias s='sudo su '
alias b='btop'
alias x='exit'
alias t='tmux'
alias c='clear'

# Cp/Mv avec progression (via rsync)
alias rcp='rsync -av --info=progress2 --human-readable --stats'
alias rmv='rsync -av --remove-source-files --info=progress2 --human-readable --stats'

# Changer le shell par défaut
alias tobash="sudo chsh $USER -s /bin/bash && echo 'Log out and log back in for change to take effect.'"
alias tozsh="sudo chsh $USER -s /bin/zsh && echo 'Log out and log back in for change to take effect.'"
alias tofish="sudo chsh $USER -s /bin/fish && echo 'Log out and log back in for change to take effect.'"

# Mirrors pacman (reflector)
alias mirror="sudo reflector -f 30 -l 30 --number 10 --verbose --save /etc/pacman.d/mirrorlist"
alias mirrord="sudo reflector --latest 50 --number 20 --sort delay --save /etc/pacman.d/mirrorlist"
alias mirrors="sudo reflector --latest 50 --number 20 --sort score --save /etc/pacman.d/mirrorlist"
alias mirrora="sudo reflector --latest 50 --number 20 --sort age --save /etc/pacman.d/mirrorlist"

# yazi — file manager avec cd au dossier courant en sortie
function y() {
	local tmp cwd; tmp="$(mktemp -t "yazi-cwd.XXXXXX")"
	command yazi "$@" --cwd-file="$tmp"
	IFS= read -r -d '' cwd < "$tmp"
	[ "$cwd" != "$PWD" ] && [ -d "$cwd" ] && builtin cd -- "$cwd" || builtin true
	command rm -f -- "$tmp"
}

# ── Lab VMs — K3s cluster ────────────────────────────────────────────────
alias k3s-start="for vm in Opnsense Bastion-srv Load-srvs K3s-db K3s-srv-1 K3s-srv-2 K3s-srv-3 K3s-agent-node-1 K3s-agent-node-2 K3s-agent-node-3; do sudo virsh start \$vm; done"
alias k3s-stop="for vm in Opnsense Bastion-srv Load-srvs K3s-db K3s-srv-1 K3s-srv-2 K3s-srv-3 K3s-agent-node-1 K3s-agent-node-2 K3s-agent-node-3; do sudo virsh shutdown \$vm; done"

# ── Lab VMs — K8s cluster (distinct du K3s) ──────────────────────────────
alias k8s-start="for vm in Opnsense Bastion-srv k8s-cp k8s-worker-1 k8s-worker-2; do sudo virsh start \$vm; done"
alias k8s-stop="for vm in Opnsense Bastion-srv k8s-cp k8s-worker-1 k8s-worker-2; do sudo virsh shutdown \$vm; done"

# ── Lab VMs — Monitoring stack (Zabbix/Wazuh/Prometheus/Grafana) ────────
alias monitoring-start="for vm in Loki-srv  Ansible-srv Zabbix-srv Wazuh-srv Prometheus-srv Grafana-srv; do sudo virsh start \$vm; done"
alias monitoring-stop="for vm in Loki-srv Ansible-srv Zabbix-srv Wazuh-srv Prometheus-srv Grafana-srv; do sudo virsh shutdown \$vm; done"

# ── Divers / scripts perso ───────────────────────────────────────────────
alias vms-migrate="$HOME/scripts/vms/Vms-migration.sh"

# ── Session tmux automatique (sauf VSCode) ──────────────────────────────
if command -v tmux >/dev/null 2>&1 && [ -z "$TMUX" ] && [ "$TERM_PROGRAM" != "vscode" ]; then
    if ! tmux has-session -t Default 2>/dev/null; then
        tmux new-session -d -s Default
        tmux source-file ~/.config/tmux/tmux.conf
    fi
    tmux attach -t Default
fi

# HyDE helpers (were in ~/.config/zsh/user.zsh)
export PATH="$PATH:$HOME/.local/lib/hyde"
[[ -f ~/.config/dconf/profile/hyde_hyprland ]] || { mkdir -p ~/.config/dconf/profile; echo "user-db:user" > ~/.config/dconf/profile/hyde_hyprland; }
setopt interactive_comments
export HYPRLAND_CONFIG="$HOME/.local/share/hypr/hyde.lua"
alias dot='git --git-dir=$HOME/.dotfiles --work-tree=$HOME'
alias ctfp='bash ~/ctf-prep/tools/progress.sh'
eval "$(zoxide init zsh)"

# Hedal Cloud : démo K3s
export KUBECONFIG=~/.kube/hedal-demo.yaml
occ() { kubectl exec -n hedal deploy/nextcloud -c nextcloud -- su -s /bin/sh www-data -c "php /var/www/html/occ $*" }
cap() {
  local f="$HOME/Lab/hedal-cloud-k3s/docs/$1"
  mkdir -p "${f:h}" && grim -g "$(slurp)" "$f" && echo "✓ $f"
}
