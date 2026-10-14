# ~/.zshenv : minimal, the real config is in ~/.zshrc
typeset -U path PATH
path=("$HOME/.local/bin" $path)
export PATH
