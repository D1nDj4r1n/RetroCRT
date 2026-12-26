# retrocrt — zsh adapter
# Canonical palette: ../../palette
#
# Source this AFTER:
#   plugins -> Oh My Zsh -> zsh-syntax-highlighting (LAST plugin)
# and before `eval "$(starship init zsh)"`. The prompt colours come from
# adapters/starship/retrocrt.toml.
# This file is not a plugin. It only sets colors.
#
# It does not change bindkey, fonts, or plugin order.

# Load the palette next to this file (the link ~/.config/retrocrt resolves to
# the repository). Plain shell variables: nothing is exported to programs.
# %x is this file; %N would be the name of the anonymous function.
() {
  local f
  for f in "${1:A:h:h:h}/palette" "${HOME}/.config/retrocrt/palette"; do
    if [[ -r $f ]]; then
      source "$f"
      return
    fi
  done
} "${(%):-%x}"

: ${BACKGROUND:=#0a0e14}
: ${BACKGROUND_ALT:=#121820}
: ${FOREGROUND:=#c8d0d8}
: ${DIM:=#5a6570}
: ${CYAN:=#00d4c8}
: ${AMBER:=#ffb020}
: ${MAGENTA:=#e040a0}
: ${GREEN:=#40c070}
: ${RED:=#e05050}
: ${BLUE:=#4080c0}

# Suggestions / secondary information
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=${DIM}"

# Syntax highlighting. typeset first so this is safe even if sourced
# before the plugin; values still win if sourced after it (required).
typeset -gA ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[default]="fg=${FOREGROUND}"
ZSH_HIGHLIGHT_STYLES[unknown-token]="fg=${RED}"
ZSH_HIGHLIGHT_STYLES[reserved-word]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[alias]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[suffix-alias]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[global-alias]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[builtin]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[function]="fg=${GREEN}"
ZSH_HIGHLIGHT_STYLES[command]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[precommand]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[commandseparator]="fg=${DIM}"
ZSH_HIGHLIGHT_STYLES[hashed-command]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[autodirectory]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[path]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[path_prefix]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[globbing]="fg=${BLUE}"
ZSH_HIGHLIGHT_STYLES[history-expansion]="fg=${BLUE}"
ZSH_HIGHLIGHT_STYLES[single-hyphen-option]="fg=${DIM}"
ZSH_HIGHLIGHT_STYLES[double-hyphen-option]="fg=${DIM}"
ZSH_HIGHLIGHT_STYLES[single-quoted-argument]="fg=${AMBER}"
ZSH_HIGHLIGHT_STYLES[double-quoted-argument]="fg=${AMBER}"
ZSH_HIGHLIGHT_STYLES[dollar-quoted-argument]="fg=${AMBER}"
ZSH_HIGHLIGHT_STYLES[back-quoted-argument]="fg=${AMBER}"
ZSH_HIGHLIGHT_STYLES[assign]="fg=${FOREGROUND}"
ZSH_HIGHLIGHT_STYLES[redirection]="fg=${MAGENTA}"
ZSH_HIGHLIGHT_STYLES[comment]="fg=${DIM}"
ZSH_HIGHLIGHT_STYLES[arg0]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[bracket-error]="fg=${RED}"
ZSH_HIGHLIGHT_STYLES[bracket-level-1]="fg=${CYAN}"
ZSH_HIGHLIGHT_STYLES[bracket-level-2]="fg=${BLUE}"
ZSH_HIGHLIGHT_STYLES[bracket-level-3]="fg=${GREEN}"
ZSH_HIGHLIGHT_STYLES[cursor-matchingbracket]="fg=${BACKGROUND},bg=${CYAN}"
