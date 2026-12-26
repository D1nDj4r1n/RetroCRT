#!/bin/sh
# retrocrt — verify palette consistency and that adapters load.

set -eu

ROOT=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
cd "$ROOT"

fail=0
ok() { printf 'OK    %s\n' "$1"; }
bad() { printf 'FAIL  %s\n' "$1"; fail=1; }
# check LABEL COMMAND...: OK when COMMAND succeeds, else FAIL.
check() {
  label=$1
  shift
  if "$@" >/dev/null 2>&1; then ok "$label"; else bad "$label"; fi
}

# Everything temporary goes here, removed on exit.
tmp=$(mktemp -d "${TMPDIR:-/tmp}/retrocrt-verify.XXXXXX")
finished=0
trap '[ "$finished" -eq 1 ] || echo "verify: ABORTED (a command failed outside a check)"; rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
# tmux sockets too: a second verify.sh must not reach this one's servers.
TMUX_TMPDIR=$tmp
export TMUX_TMPDIR

# shellcheck disable=SC1091
. "$ROOT/palette"

CANON="$BACKGROUND $BACKGROUND_ALT $FOREGROUND $DIM $CYAN $AMBER $MAGENTA $GREEN $RED $BLUE"
DERIVED="$VISUAL_BG $DIFF_ADD_BG $DIFF_DELETE_BG $DIFF_CHANGE_BG"

# palette_only FILE PREFIX-REGEX: every RRGGBB after PREFIX is in the palette.
palette_only() {
  extra=$(grep -v '^[[:space:]]*#' "$1" | grep -Eio "$2[0-9a-f]{6}" | grep -Eio '[0-9a-f]{6}$' |
    tr 'A-F' 'a-f' | sort -u | while read -r h; do
      grep -Eiq "^[A-Z_]+=#${h}\$" palette || printf '%s ' "$h"
    done)
  if [ -z "$extra" ]; then ok "$1 hex values are in palette"; else bad "$1 uses colors outside the palette: $extra"; fi
}

need_hex() {
  file=$1
  shift
  for hex in "$@"; do
    if ! grep -Fq "$hex" "$file"; then
      bad "$file missing $hex"
      return 1
    fi
  done
  return 0
}

echo "=== palette ==="
for var in BACKGROUND BACKGROUND_ALT FOREGROUND DIM CYAN AMBER MAGENTA GREEN RED BLUE \
           VISUAL_BG DIFF_ADD_BG DIFF_DELETE_BG DIFF_CHANGE_BG \
           BRIGHT_RED BRIGHT_GREEN BRIGHT_YELLOW BRIGHT_BLUE BRIGHT_MAGENTA BRIGHT_CYAN BRIGHT_WHITE; do
  eval "val=\$$var"
  case "$val" in
    \#[0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]) ok "$var=$val" ;;
    *) bad "$var unset or not #RRGGBB ($val)" ;;
  esac
done

[ "$BACKGROUND" = "#0a0e14" ] && ok "BACKGROUND canonical" || bad "BACKGROUND drifted"
[ "$CYAN" = "#00d4c8" ] && ok "CYAN canonical" || bad "CYAN drifted"
[ "$AMBER" = "#ffb020" ] && ok "AMBER canonical" || bad "AMBER drifted"
[ "$BRIGHT_BLACK" = "$DIM" ] && ok "bright-black is DIM" || bad "bright-black is not DIM"
[ "$ANSI_YELLOW" = "$AMBER" ] && ok "ANSI yellow is AMBER" || bad "ANSI yellow drifted"
[ "$ANSI_BLACK" = "$BACKGROUND" ] && ok "ANSI black is BACKGROUND" || bad "ANSI black drifted"

echo
echo "=== adapters contain canonical HEX ==="
for f in \
  adapters/vim/colors/retrocrt.vim \
  adapters/nvim/lua/retrocrt.lua \
  adapters/yazi/theme.toml \
  adapters/zsh/retrocrt.zsh
do
  if need_hex "$f" $CANON; then
    ok "$f canonical colors"
  fi
done
# Ghostty has one background surface; BACKGROUND_ALT is unused (documented deviation).
if need_hex adapters/ghostty/retrocrt $BACKGROUND $FOREGROUND $DIM $CYAN $AMBER $MAGENTA $GREEN $RED $BLUE; then
  ok "adapters/ghostty/retrocrt canonical colors"
fi

need_hex adapters/vim/colors/retrocrt.vim $DERIVED && ok "vim derived colors"
need_hex adapters/nvim/lua/retrocrt.lua $DERIVED && ok "nvim derived colors"
need_hex adapters/ghostty/retrocrt "$BRIGHT_RED" "$BRIGHT_CYAN" "$VISUAL_BG" && ok "ghostty ANSI brights"
# tmux: GREEN has no chrome role (documented deviation).
if need_hex adapters/tmux/retrocrt.conf $BACKGROUND $BACKGROUND_ALT $FOREGROUND $DIM $CYAN $AMBER $MAGENTA $RED $BLUE $VISUAL_BG; then
  ok "adapters/tmux/retrocrt.conf canonical colors"
fi
# Sway clients: MAGENTA unused (no selection chrome). GREEN is on swaylock.
if need_hex adapters/sway/colors $BACKGROUND $BACKGROUND_ALT $FOREGROUND $DIM $CYAN $RED $DIFF_DELETE_BG; then
  ok "adapters/sway/colors canonical colors"
fi
if need_hex adapters/mako/config $BACKGROUND_ALT $FOREGROUND $DIM $CYAN $RED $DIFF_DELETE_BG; then
  ok "adapters/mako/config canonical colors"
fi
if need_hex adapters/swaylock/config $BACKGROUND $BACKGROUND_ALT $FOREGROUND $DIM $CYAN $AMBER $GREEN $RED $DIFF_ADD_BG $DIFF_DELETE_BG $DIFF_CHANGE_BG; then
  ok "adapters/swaylock/config canonical colors"
fi
# swaynag takes RRGGBB without '#'.
if need_hex adapters/swaynag/config "=${BACKGROUND#\#}" "=${BACKGROUND_ALT#\#}" "=${FOREGROUND#\#}" "=${CYAN#\#}" "=${RED#\#}" "=${AMBER#\#}"; then
  ok "adapters/swaynag/config canonical colors"
fi

echo
echo "=== vim colorscheme ==="
if command -v vim >/dev/null 2>&1; then
  vimout=$(RETROCRT_PALETTE="$ROOT/palette" vim --not-a-term -u NONE -n -es \
    --cmd "set runtimepath+=${ROOT}/adapters/vim" \
    -c "colorscheme retrocrt" \
    -S "${ROOT}/testdata/verify-vim.vim" 2>&1) && rc=0 || rc=$?
  if [ "$rc" -eq 0 ]; then
    ok "vim :colorscheme retrocrt; every highlight group stays in the palette"
  else
    bad "vim colorscheme failed (exit $rc) ${vimout}"
  fi
else
  bad "vim not installed"
fi

echo
echo "=== nvim colorscheme ==="
if command -v nvim >/dev/null 2>&1; then
  nvimout=$(RETROCRT_PALETTE="$ROOT/palette" nvim --headless --clean \
    -c "set runtimepath+=${ROOT}/adapters/nvim" \
    -c "colorscheme retrocrt" \
    -c "luafile ${ROOT}/testdata/verify-nvim.lua" 2>&1) && rc=0 || rc=$?
  if [ "$rc" -eq 0 ]; then
    ok "nvim :colorscheme retrocrt; oil, diagnostics, treesitter; every group stays in the palette"
  else
    bad "nvim colorscheme failed (exit $rc) ${nvimout}"
  fi
else
  printf 'SKIP  nvim not installed\n'
fi

echo
echo "=== yazi theme.toml ==="
if command -v python3 >/dev/null 2>&1; then
  if yzout=$(python3 -I - adapters/yazi/theme.toml 2>&1 <<'PY'
import sys, tomllib
d = tomllib.load(open(sys.argv[1], "rb"))
right, left = "\ue0b0", "\ue0b2"
status, bar = d["status"], d["status"]["overall"]["bg"]
assert bar == d["app"]["overall"]["bg"], "the bar is not BACKGROUND"
assert status["sep_left"]["close"] == right and status["sep_right"]["open"] == left, "status bar without arrows"
for mode in ("normal", "select", "unset"):
    pill, alt = d["mode"][mode + "_main"]["bg"], d["mode"][mode + "_alt"]["bg"]
    assert len({pill, alt, bar}) == 3, f"{mode}: an arrow between two equal surfaces is invisible"
assert d["tabs"]["sep_inner"] == {"open": left, "close": right}, "tabs without arrows"
# One cell on each side, or the hovered row shifts against the others.
assert all(len(v) == 1 for v in d["indicator"]["padding"].values()), "indicator padding is not one cell"
PY
  ); then
    ok "yazi theme.toml: valid TOML; bars with arrows as tmux power; hovered row in line"
  else
    bad "yazi theme.toml: $(printf '%s\n' "$yzout" | tail -n 1)"
  fi
else
  printf 'SKIP  python3 not installed (yazi TOML not parsed)\n'
fi
palette_only adapters/yazi/theme.toml '#'
check "yazi directories cyan" grep -q 'url = "\*/", fg = "#00d4c8"' adapters/yazi/theme.toml
check "yazi mode colors present" grep -q '^normal_main = .*#00d4c8' adapters/yazi/theme.toml
if grep -q 'flavors' adapters/yazi/theme.toml; then
  bad "yazi theme references a flavor pack"
else
  ok "yazi is a manual theme, not a flavor pack"
fi

echo
echo "=== kitty theme (main terminal) ==="
KT=adapters/kitty/retrocrt.conf
# Kitty has a tab bar, so BACKGROUND_ALT has a slot (inactive tabs).
if need_hex "$KT" $CANON $VISUAL_BG $DIFF_DELETE_BG \
     $BRIGHT_RED $BRIGHT_GREEN $BRIGHT_YELLOW $BRIGHT_BLUE $BRIGHT_MAGENTA $BRIGHT_CYAN $BRIGHT_WHITE; then
  ok "$KT canonical colors"
fi
grep -q '^color6 #00d4c8$' "$KT" && ok "kitty cyan ANSI" || bad "kitty color6 is not CYAN"
grep -q '^background #0a0e14$' "$KT" && ok "kitty background" || bad "kitty background is not BACKGROUND"
grep -q '^cursor #00d4c8$' "$KT" && ok "kitty cursor is CYAN (NORMAL)" || bad "kitty cursor is not CYAN"
grep -q '^active_tab_background #00d4c8$' "$KT" && ok "kitty active tab is CYAN" || bad "kitty active tab is not CYAN"
kitty_n=0
while read -r k; do
  grep -q "^$k #" "$KT" || { bad "kitty missing $k"; kitty_n=1; }
done <<EOF
foreground
selection_background
color0
color15
inactive_tab_background
bell_border_color
EOF
[ "$kitty_n" -eq 0 ] && ok "kitty has colors 0-15, selection, tabs, borders"
# kitty.conf syntax: "key value", one per line; inline comments are not allowed.
if grep -v '^[[:space:]]*#' "$KT" | grep -v '^[[:space:]]*$' | grep -Eqv '^[a-z0-9_]+ #[0-9a-f]{6}$'; then
  bad "kitty adapter has a line that is not 'key #rrggbb'"
else
  ok "kitty lines are 'key #rrggbb'"
fi
palette_only "$KT" '#'
if grep -Eq '^(font_|font_size|window_padding|background_opacity|shell_integration|include|map )' "$KT"; then
  bad "kitty adapter contains font/padding/opacity/shell integration/binds"
else
  ok "kitty adapter is colors only"
fi
check "kitty theme is listed by kitty +kitten themes" grep -q '^## name: retrocrt' "$KT"
if command -v kitty >/dev/null 2>&1; then
  # Prints the number of bad lines; an unknown key adds a message.
  ktout=$(kitty +runpy "from kitty.config import load_config; b = []; load_config('$ROOT/$KT', accumulate_bad_lines=b); print(len(b))" 2>&1 || true)
  if [ "$ktout" = 0 ]; then ok "kitty parses the theme"; else bad "kitty rejects the theme: $ktout"; fi
else
  printf 'SKIP  kitty not installed (theme checked statically)\n'
fi
grep -q 'set \$term kitty' adapters/sway/sway.conf.fragment && ok "sway \$term is kitty" || bad "sway fragment does not set \$term kitty"

echo
echo "=== ghostty theme (optional) ==="
check "ghostty cyan ANSI" grep -q '^palette = 6=#00d4c8$' adapters/ghostty/retrocrt
check "ghostty background" grep -q '^background = #0a0e14$' adapters/ghostty/retrocrt
palette_only adapters/ghostty/retrocrt '#'
if grep -Eq 'font-family|window-padding|background-opacity' adapters/ghostty/retrocrt; then
  bad "ghostty adapter contains font/padding/opacity"
else
  ok "ghostty adapter is colors only"
fi

echo
echo "=== foot theme ==="
# foot takes RRGGBB without '#'; compare against the palette with it stripped.
foot_ok=1
for hex in $BACKGROUND $FOREGROUND $DIM $CYAN $AMBER $MAGENTA $GREEN $RED $BLUE $VISUAL_BG \
           $BRIGHT_RED $BRIGHT_GREEN $BRIGHT_YELLOW $BRIGHT_BLUE $BRIGHT_MAGENTA $BRIGHT_CYAN $BRIGHT_WHITE; do
  if ! grep -Fq "=${hex#\#}" adapters/foot/retrocrt && ! grep -Fq " ${hex#\#}" adapters/foot/retrocrt; then
    bad "adapters/foot/retrocrt missing ${hex#\#}"
    foot_ok=0
  fi
done
[ "$foot_ok" -eq 1 ] && ok "adapters/foot/retrocrt canonical colors"
check "foot cyan ANSI" grep -q '^regular6=00d4c8$' adapters/foot/retrocrt
check "foot background" grep -q '^background=0a0e14$' adapters/foot/retrocrt
palette_only adapters/foot/retrocrt '[= ]'
# foot >= 1.28 has no [colors] section and ignores everything in it.
if [ "$(grep -E '^\[' adapters/foot/retrocrt)" = '[colors-dark]' ]; then
  ok "foot section is [colors-dark]"
else
  bad "foot section must be [colors-dark] only ([colors] was removed in foot 1.28)"
fi
if command -v foot >/dev/null 2>&1; then
  printf 'include=%s/adapters/foot/retrocrt\n' "$ROOT" > "$tmp/foot.ini"
  if footout=$(foot --check-config -c "$tmp/foot.ini" 2>&1); then
    ok "foot --check-config accepts the theme"
  else
    bad "foot rejects the theme: $footout"
  fi
else
  printf 'SKIP  foot not installed (theme checked statically)\n'
fi
if grep -Eq '^(font|pad|alpha|term|shell|dpi-aware)' adapters/foot/retrocrt; then
  bad "foot adapter contains font/pad/alpha"
else
  ok "foot adapter is colors only"
fi
if grep -v '^[[:space:]]*#' adapters/foot/retrocrt | grep -q '#'; then
  bad "foot colors must not use a leading #"
else
  ok "foot colors are RRGGBB"
fi

echo
echo "=== zsh adapter ==="
if command -v zsh >/dev/null 2>&1; then
  # Palette next to the adapter, also without ~/.config/retrocrt; nothing exported.
  mkdir -p "$tmp/zsh/adapters/zsh" "$tmp/nohome"
  cp adapters/zsh/retrocrt.zsh "$tmp/zsh/adapters/zsh/"
  sed 's/^CYAN=.*/CYAN=#010203/' palette > "$tmp/zsh/palette"
  zout=$(HOME="$tmp/nohome" zsh -f -c "source '$tmp/zsh/adapters/zsh/retrocrt.zsh' && print -r -- \$CYAN \$ZSH_HIGHLIGHT_STYLES[command] \$ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE; env | grep -c '^CYAN='" 2>&1 || true)
  if [ "$zout" = "#010203 fg=#010203 fg=$DIM
0" ]; then
    ok "zsh adapter reads the palette next to it and exports nothing"
  else
    bad "zsh adapter: $zout"
  fi
else
  printf 'SKIP  zsh not installed\n'
fi
check "zsh adapter documents plugin order" grep -q 'syntax-highlighting (LAST plugin)' adapters/zsh/retrocrt.zsh

echo
echo "=== starship (zsh prompt) ==="
ST=adapters/starship/retrocrt.toml
if need_hex "$ST" $CANON $VISUAL_BG; then
  ok "$ST canonical colors"
fi
palette_only "$ST" '#'
if LC_ALL=C grep -q '[^ -~]' "$ST"; then
  bad "$ST is not ASCII (write glyphs as \\u escapes)"
else
  ok "$ST is ASCII (\\u escapes)"
fi
if command -v python3 > /dev/null 2>&1; then
  if stout=$(python3 -I - "$ST" 2>&1 <<'EOF'
import re, sys, tomllib
d = tomllib.load(open(sys.argv[1], "rb"))
assert d["palette"] == "retrocrt", "palette is not retrocrt"
pal = d["palettes"]["retrocrt"]
attrs = {"bold", "italic", "underline", "dimmed", "inverted", "blink", "hidden", "strikethrough", "none"}
bad = []
def styles(node, path=""):
    if isinstance(node, dict):
        for k, v in node.items():
            styles(v, f"{path}.{k}" if path else k)
    elif isinstance(node, str):
        key = path.rsplit(".", 1)[-1]
        if key.startswith("style") or key.endswith("_style"):
            yield_style(path, node)
        for m in re.finditer(r"\]\(([^)]*)\)", node):
            yield_style(path, m.group(1))
def yield_style(path, st):
    if st.startswith("$"):
        return
    for tok in st.split():
        name = tok.split(":", 1)[1] if ":" in tok else tok
        if name not in pal and name not in attrs:
            bad.append(f"{path}: {tok}")
styles({k: v for k, v in d.items() if k != "palettes"})
assert not bad, "styles outside the palette: " + ", ".join(sorted(set(bad)))
c = d["character"]
assert "amber" in c["success_symbol"] and "red" in c["error_symbol"] and "cyan" in c["vimcmd_symbol"], "vi-mode colors"
f = d["format"]
for group in ("$git_branch", "$cmd_duration", "$status"):
    # "([arrow](style)$module" opens a conditional group with its own arrow
    assert re.search(r"\(\[[^\]]*\]\([^)]*\)" + re.escape(group), f), group + " is not in a conditional group"
assert d["status"]["disabled"] is False and d["os"]["disabled"] is False
assert set(d["os"]["symbols"]) == {"Void", "FreeBSD"}, "os icons are not exactly Void and FreeBSD"
print("ok")
EOF
); then
    ok "starship: TOML, palette-only styles, vi-mode colors, conditional groups"
  else
    bad "starship theme: $stout"
  fi
else
  printf 'SKIP  python3 not installed (starship TOML not parsed)\n'
fi
if command -v starship > /dev/null 2>&1; then
  # A bad key or value is only a warning; the exit status stays 0.
  stwarn=$(STARSHIP_LOG=warn STARSHIP_CONFIG="$ROOT/$ST" starship print-config 2>&1 >/dev/null || echo failed)
  if [ -z "$stwarn" ]; then ok "starship loads the theme without warnings"; else bad "starship: $stwarn"; fi
  case $(cd "$ROOT" && STARSHIP_CONFIG="$ROOT/$ST" starship prompt --status=1 --terminal-width=100 2> /dev/null) in
    *'224;80;80'*) ok "starship renders the error pill in RED" ;;
    *) bad "starship render has no RED error pill" ;;
  esac
else
  printf 'SKIP  starship not installed (theme checked statically)\n'
fi

echo
echo "=== tmux adapter ==="
if grep -Eq 'bind-key|bind -' adapters/tmux/retrocrt.conf; then
  bad "tmux adapter contains keybinds"
else
  ok "tmux adapter has no keybinds"
fi
if grep -q 'status-left " #' adapters/tmux/retrocrt.conf && grep -q 'battery' adapters/tmux/retrocrt.conf; then
  ok "tmux status-left is battery"
else
  bad "tmux status-left missing battery"
fi
if grep -q '%Y-%m-%d' adapters/tmux/retrocrt.conf; then
  ok "tmux status-right is date"
else
  bad "tmux status-right missing date"
fi
if grep -Eq '^[[:space:]]*set(-option)?[[:space:]]+(-[gw]+[[:space:]]+)?-g[[:space:]]+(window-status-format|window-status-current-format)[[:space:]]' adapters/tmux/retrocrt.conf; then
  bad "tmux adapter rewrites window-status-format"
else
  ok "tmux adapter does not rewrite window-status-format"
fi
need_hex adapters/tmux/battery $GREEN $AMBER $RED $DIM && ok "tmux battery uses semantic colors"
check "tmux battery is executable (tmux runs it directly)" test -x adapters/tmux/battery
if [ -f "${ROOT}/adapters/tmux/battery" ]; then
  batout=$(sh "${ROOT}/adapters/tmux/battery") || true
  case "$batout" in
    *BAT*) ok "tmux battery script runs (${batout})" ;;
    *) bad "tmux battery script unexpected: ${batout}" ;;
  esac
fi

# Battery on both systems, laptop and PC, without the hardware: a fake sysfs
# for Void, fake uname/sysctl for FreeBSD.
fx=$tmp/battery
fake_ps() { # dir name key value ...
  d="$fx/$1/$2"
  mkdir -p "$d"
  shift 2
  while [ $# -gt 1 ]; do printf '%s\n' "$2" > "$d/$1"; shift 2; done
}
fake_ps void-laptop AC type Mains online 1
fake_ps void-laptop BAT0 type Battery capacity 87 status Charging present 1
fake_ps void-laptop hidpp_battery_0 type Battery scope Device capacity 40
fake_ps void-pc AAA_gamepad type Battery scope Device capacity 55
fake_ps void-pc ACAD type Mains online 1
# Two batteries: 5% of 20 Wh and 95% of 60 Wh are 72% of 80 Wh.
fake_ps void-two BAT0 type Battery capacity 5 status Discharging energy_full 20000000
fake_ps void-two BAT1 type Battery capacity 95 status Charging energy_full 60000000
fake_ps void-bay BAT0 type Battery capacity 33 status Discharging
fake_ps void-bay BAT1 type Battery present 0 capacity 0
mkdir -p "$fx/none" "$fx/bsd-laptop" "$fx/bsd-pc"
for b in bsd-laptop bsd-pc; do
  printf '#!/bin/sh\necho FreeBSD\n' > "$fx/$b/uname"
done
printf '#!/bin/sh\ncase "$2" in hw.acpi.battery.life) echo 28 ;; hw.acpi.battery.state) echo 1 ;; *) exit 1 ;; esac\n' > "$fx/bsd-laptop/sysctl"
printf '#!/bin/sh\necho "sysctl: unknown oid" >&2\nexit 1\n' > "$fx/bsd-pc/sysctl"
chmod +x "$fx"/bsd-*/*
bat() { # sysfs-dir path-prefix mode
  RETROCRT_POWER_SUPPLY="$fx/$1" PATH="$2$PATH" sh "${ROOT}/adapters/tmux/battery" "$3"
}
bat_case() { # label expected sysfs-dir path-prefix mode
  got=$(bat "$3" "$4" "$5")
  if [ "$got" = "$2" ]; then
    ok "battery $1 $5: ${got:-(nothing)}"
  else
    bad "battery $1 $5: expected '${2}' got '${got}'"
  fi
}
bat_case "Void laptop" "#[fg=$GREEN]BAT 87%+" void-laptop "" auto
bat_case "Void laptop" "#[fg=$GREEN]BAT 87%+" void-laptop "" on
bat_case "Void laptop" "" void-laptop "" off
bat_case "Void laptop, two batteries" "#[fg=$GREEN]BAT 72%+" void-two "" auto
bat_case "Void laptop, empty second bay" "#[fg=$GREEN]BAT 33%" void-bay "" auto
bat_case "Void PC (gamepad battery only)" "" void-pc "" auto
bat_case "Void PC (gamepad battery only)" "#[fg=$DIM]BAT --" void-pc "" on
bat_case "FreeBSD laptop" "#[fg=$AMBER]BAT 28%" none "$fx/bsd-laptop:" auto
bat_case "FreeBSD PC"     ""                    none "$fx/bsd-pc:"     auto
bat_case "FreeBSD PC"     ""                    none "$fx/bsd-pc:"     off
bat_case "FreeBSD PC"     "#[fg=$DIM]BAT --"    none "$fx/bsd-pc:"     on

if command -v tmux >/dev/null 2>&1; then
  sock=v
  tmux -L "$sock" kill-server >/dev/null 2>&1 || true
  if ! TMUX='' tmux -L "$sock" -f "${ROOT}/adapters/tmux/retrocrt.conf" new-session -d -s verify >/dev/null 2>&1; then
    bad "tmux failed to start with adapter"
  else
    tmuxout=$(tmux -L "$sock" show -gv status-style 2>&1) || true
    case "$tmuxout" in
      *'#121820'*) ok "tmux status-style uses BACKGROUND_ALT" ;;
      *) bad "tmux status-style unexpected: ${tmuxout}" ;;
    esac
    cur=$(tmux -L "$sock" show -gwv window-status-current-style 2>/dev/null || true)
    case "$cur" in
      *'#00d4c8'*) ok "tmux current window is CYAN" ;;
      *) bad "tmux current window style unexpected: ${cur}" ;;
    esac
    mode=$(tmux -L "$sock" show -gwv mode-style 2>/dev/null || true)
    case "$mode" in
      *'#1e3a4c'*) ok "tmux copy-mode uses VISUAL_BG" ;;
      *) bad "tmux mode-style unexpected: ${mode}" ;;
    esac
    msg=$(tmux -L "$sock" show -gv message-style 2>/dev/null || true)
    case "$msg" in
      *'#ffb020'*) ok "tmux command prompt is AMBER" ;;
      *) bad "tmux message-style unexpected: ${msg}" ;;
    esac
    left=$(tmux -L "$sock" show -gv status-left 2>/dev/null || true)
    case "$left" in
      *battery*) ok "tmux status-left calls battery" ;;
      *) bad "tmux status-left unexpected: ${left}" ;;
    esac
    case "$msg" in
      *'fill=#ffb020'*) ok "tmux prompt fills the line (tmux >= 3.7)" ;;
      *) bad "tmux message-style has no fill: ${msg}" ;;
    esac
    case "$(tmux -L "$sock" show -gv terminal-features 2>/dev/null)" in
      *'xterm-kitty:utf8'*) ok "tmux treats Kitty as UTF-8 (tmux >= 3.8)" ;;
      *) bad "tmux terminal-features lacks xterm-kitty:utf8" ;;
    esac
    tmux -L "$sock" source-file "${ROOT}/adapters/tmux/retrocrt.conf" || true
    [ "$(tmux -L "$sock" show -gv terminal-features | grep -Ec 'RGB|xterm-kitty:utf8')" -eq 2 ] \
      && ok "tmux reload does not repeat terminal-features" || bad "tmux terminal-features grow on every reload"
    [ "$(tmux -L "$sock" show -gv @retrocrt_battery 2>/dev/null)" = auto ] \
      && ok "tmux @retrocrt_battery defaults to auto" || bad "tmux @retrocrt_battery is not auto"
    tmux -L "$sock" set -g @retrocrt_battery off
    [ "$(tmux -L "$sock" display -p '#{T:status-left}')" = "  " ] \
      && ok "tmux @retrocrt_battery off: no battery (PC)" || bad "tmux @retrocrt_battery off still calls battery"
    right=$(tmux -L "$sock" show -gv status-right 2>/dev/null || true)
    case "$right" in
      *'%Y-%m-%d'*) ok "tmux status-right is date" ;;
      *) bad "tmux status-right unexpected: ${right}" ;;
    esac
  fi
  tmux -L "$sock" kill-server >/dev/null 2>&1 || true
else
  printf 'SKIP  tmux not installed\n'
fi

echo
echo "=== tmux power (default status line) ==="
TP=adapters/tmux/power.conf
if grep -q '^source-file .*/adapters/tmux/power.conf' adapters/tmux/tmux.conf.fragment; then
  ok "tmux.conf.fragment sources power.conf"
else
  bad "tmux.conf.fragment does not source power.conf (bar stays flat)"
fi
if grep -Eq '^[[:space:]]*(bind|bind-key|unbind|unbind-key|run|run-shell)[[:space:]]' "$TP"; then
  bad "$TP contains keybinds or run-shell"
else
  ok "$TP has no keybinds or run-shell"
fi
# GREEN reaches the bar through the battery script.
if need_hex "$TP" $BACKGROUND $BACKGROUND_ALT $FOREGROUND $DIM $CYAN $AMBER $MAGENTA $RED $BLUE $VISUAL_BG $DIFF_DELETE_BG; then
  ok "$TP canonical colors"
fi
palette_only "$TP" '#'
palette_only adapters/tmux/retrocrt.conf '#'
# Uppercase hex breaks inside tmux formats: #D is pane_id, #F window_flags.
if grep -Eo '#[0-9a-fA-F]{6}' "$TP" | grep -q '[A-F]'; then
  bad "$TP has uppercase hex (tmux expands #D, #F, ...)"
else
  ok "$TP hex is lowercase"
fi
if grep -q 'client_utf8,\\ue0b0,' "$TP"; then
  ok "$TP separators are \\u escapes"
else
  bad "$TP separators are not \\u escapes (raw glyphs or no UTF-8 fallback)"
fi
if command -v tmux >/dev/null 2>&1; then
  psock=p
  pt() { tmux -u -L "$psock" "$@"; }
  strip_styles() { sed 's/#\[[^]]*\]//g'; }
  tmux -L "$psock" kill-server >/dev/null 2>&1 || true
  if ! TMUX='' tmux -L "$psock" -f "${ROOT}/adapters/tmux/retrocrt.conf" new-session -d -s verify >/dev/null 2>&1; then
    bad "tmux failed to start for power"
  elif ! pt source-file "${ROOT}/$TP" >/dev/null 2>&1; then
    bad "tmux power.conf failed to source"
  else
    ok "tmux sources retrocrt.conf + power.conf"
    left=$(pt display -p '#{T:status-left}' | strip_styles)
    case "$left" in
      *' NORMAL '*' verify '*) ok "power left: NORMAL pill, then session" ;;
      *) bad "power left unexpected: ${left}" ;;
    esac
    case "$(pt show -gv @retrocrt_power_left_c)" in
      *battery*) ok "power left C is the battery" ;;
      *) bad "power left C is not the battery" ;;
    esac
    right=$(pt display -p '#{T:status-right}' | strip_styles)
    case "$right" in
      *"$(date +%Y-%m-%d)"*) ok "power right ends with the date" ;;
      *) bad "power right unexpected: ${right}" ;;
    esac
    case "$(pt display -p '#{T:status-right}')" in
      *'#[bg=#4080c0]'*) ok "power date is BLUE" ;;
      *) bad "power date is not BLUE" ;;
    esac
    [ "$(pt display -p '#{E:@retrocrt_power_mode_color}')" = "$CYAN" ] \
      && ok "power NORMAL is CYAN" || bad "power NORMAL is not CYAN"
    pt set -w synchronize-panes on
    case "$(pt display -p '#{E:@retrocrt_power_mode}') $(pt display -p '#{E:@retrocrt_power_mode_color}')" in
      "SYNC $AMBER") ok "power SYNC is AMBER" ;;
      *) bad "power synchronize-panes not SYNC/AMBER" ;;
    esac
    pt set -w synchronize-panes off
    pt copy-mode
    case "$(pt display -p '#{E:@retrocrt_power_mode}') $(pt display -p '#{E:@retrocrt_power_mode_color}')" in
      "COPY $MAGENTA") ok "power COPY is MAGENTA" ;;
      *) bad "power copy-mode not COPY/MAGENTA" ;;
    esac
    pt send-keys -X cancel
    case "$(pt display -p '#{T:window-status-current-format}')" in
      *"bg=$CYAN"*) ok "power current window takes the mode color" ;;
      *) bad "power current window does not take the mode color" ;;
    esac
    # Empty B: the pill's separator goes straight onto C (BACKGROUND_ALT).
    # display -p does not run #() jobs, so C is a fixed string here.
    pt set -g @retrocrt_power_left_c 'C'
    pt set -g @retrocrt_power_left_b ''
    case "$(pt display -p '#{T:status-left}')" in
      *"$VISUAL_BG"*) bad "power empty B still draws VISUAL_BG" ;;
      *"#[fg=$CYAN]#[bg=$BACKGROUND_ALT]"*) ok "power empty section is skipped" ;;
      *) bad "power empty B: unexpected transition" ;;
    esac
    # A section that renders empty is hidden like an empty one (PC battery).
    pt set -g @retrocrt_power_left_c '#{?0,x,}'
    case "$(pt display -p '#{T:status-left}')" in
      *"$BACKGROUND_ALT"*) bad "power section rendering empty still draws a segment" ;;
      *) ok "power section rendering empty is hidden" ;;
    esac
    pt set -gu @retrocrt_power_left_c
    pt source-file "${ROOT}/$TP" >/dev/null 2>&1 || true
    case "$(pt show -gv @retrocrt_power_left_c)" in
      *'battery #{@retrocrt_battery}'*) ok "power C passes @retrocrt_battery to the battery" ;;
      *) bad "power C does not pass @retrocrt_battery" ;;
    esac
    [ "$(pt show -gv @retrocrt_battery)" = auto ] \
      && ok "power @retrocrt_battery defaults to auto" || bad "power @retrocrt_battery is not auto"
    pt set -g @retrocrt_battery off
    [ "$(pt display -p '#{E:@retrocrt_power_show_c}')" = 0 ] \
      && ok "power @retrocrt_battery off hides C (PC)" || bad "power @retrocrt_battery off does not hide C"
    case "$(pt show -gv @retrocrt_power_sep_right)" in
      *"$(printf '\356\202\260')"*) ok "power separator is U+E0B0" ;;
      *) bad "power separator is not U+E0B0" ;;
    esac
    # No UTF-8 client (display -p has none): no glyph, '|' for thin.
    [ -z "$(pt display -p '#{E:@retrocrt_power_sep_right}')" ] && [ "$(pt display -p '#{E:@retrocrt_power_sep_right_thin}')" = '|' ] \
      && ok "power separators fall back without UTF-8" || bad "power separators have no non-UTF-8 fallback"
  fi
  tmux -L "$psock" kill-server >/dev/null 2>&1 || true
  # A section set before sourcing survives (set -o). A new socket: the server
  # killed above may still be closing the old one.
  psock=p2
  if TMUX='' tmux -L "$psock" -f /dev/null new-session -d -s verify >/dev/null 2>&1; then
    pt set -g @retrocrt_power_left_b 'PRESET'
    pt source-file "${ROOT}/$TP" >/dev/null 2>&1 || true
    case "$(pt display -p '#{T:status-left}' | strip_styles)" in
      *PRESET*) ok "power keeps a section set before sourcing" ;;
      *) bad "power overwrote a section set before sourcing" ;;
    esac
  else
    bad "tmux failed to start for the preset section"
  fi
  tmux -L "$psock" kill-server >/dev/null 2>&1 || true
else
  printf 'SKIP  tmux not installed\n'
fi

echo
echo "=== waybar: Projekt Blackwall (FreeBSD) ==="
WD=dotfiles/waybar
# Own palette (Blackwall), a documented deviation from retrocrt: exactly these.
BW_HEX="#0c0f13 #12171d #26323d #d9e2ea #8f9eac #4fd6e0 #5fd38a #e3c84f #ee7262 #bb7be0"
if need_hex "$WD/style.css" $BW_HEX; then
  ok "waybar style.css has the Blackwall palette"
fi
bw_extra=$(grep -Eio '#[0-9a-f]{6}' "$WD/style.css" | tr 'A-F' 'a-f' | sort -u | while read -r h; do
  case " $BW_HEX " in *" $h "*) ;; *) printf '%s ' "$h" ;; esac
done)
[ -z "$bw_extra" ] && ok "waybar style.css uses no other hex" || bad "waybar style.css has colors outside the Blackwall palette: $bw_extra"
bw_cls_ok=1
for c in off zielony zolty czerwony czarny armed; do
  grep -Eq "\.$c([^a-z_-]|\$)" "$WD/style.css" || { bad "waybar style.css lacks state class .$c"; bw_cls_ok=0; }
done
[ "$bw_cls_ok" -eq 1 ] && ok "waybar style.css has the state classes off zielony zolty czerwony czarny armed"
if LC_ALL=C grep -q '[^ -~]' "$WD/icons.jsonc"; then
  bad "waybar icons.jsonc is not ASCII (use \\u escapes)"
else
  ok "waybar icons.jsonc is ASCII (\\u escapes)"
fi

if command -v jq > /dev/null 2>&1; then
  wb_strip() { sed 's#^[[:space:]]*//.*$##' "$1"; }
  wb_json_ok=1
  for f in "$WD"/config.jsonc "$WD"/icons.jsonc "$WD"/modules/*.jsonc; do
    wb_strip "$f" | jq -e . > /dev/null 2>&1 || { bad "waybar $f is not valid JSONC"; wb_json_ok=0; }
  done
  [ "$wb_json_ok" -eq 1 ] && ok "waybar config, icons, and modules are valid JSONC"
  # Waybar's include merge: first definition wins, objects merge recursively.
  wb_merge() { for f in "$@"; do wb_strip "$f"; done | jq -s 'reduce .[] as $x ({}; $x * .)'; }
  wb_with=$(wb_merge "$WD/config.jsonc" "$WD/icons.jsonc" "$WD"/modules/ice.jsonc "$WD"/modules/sway.jsonc "$WD"/modules/net.jsonc "$WD"/modules/system.jsonc)
  wb_text=$(wb_merge "$WD/config.jsonc" "$WD"/modules/ice.jsonc "$WD"/modules/sway.jsonc "$WD"/modules/net.jsonc "$WD"/modules/system.jsonc)
  wb_incl=$(wb_strip "$WD/config.jsonc" | jq -r '.include[]' | sed 's#^~/.config/waybar/##' | tr '\n' ' ')
  [ "$wb_incl" = "icons.jsonc modules/ice.jsonc modules/sway.jsonc modules/net.jsonc modules/system.jsonc " ] \
    && ok "waybar includes icons first, then the modules" || bad "waybar include list unexpected: $wb_incl"
  wb_missing=$(printf '%s' "$wb_with" | jq -r '(.["modules-left"]+.["modules-center"]+.["modules-right"])[] as $m | select(has($m)|not) | $m')
  [ -z "$wb_missing" ] && ok "waybar: every module has settings" || bad "waybar modules without settings: $wb_missing"
  wb_bad=$(printf '%s' "$wb_with" | jq -r '(.["modules-left"]+.["modules-center"]+.["modules-right"])[] | select(test("^(sway/window|network|battery|upower|pulseaudio|wireplumber|bluetooth|mpris|mpd|temperature)$|weather|update"))')
  [ -z "$wb_bad" ] && ok "waybar: no window title, no Linux-only, battery, or internet modules" || bad "waybar forbidden modules: $wb_bad"
  [ "$(printf '%s' "$wb_with" | jq -r '.["custom/ice"].format')" = "{icon} {}" ] && [ "$(printf '%s' "$wb_text" | jq -r '.["custom/ice"].format')" = "ICE {}" ] \
    && ok "waybar: icons.jsonc wins; without it the labels are text" || bad "waybar icon/text format merge"
  for m in ice blackwall; do
    acts=$(printf '%s' "$wb_with" | jq -r --arg m "custom/$m" '.[$m]["menu-actions"] | keys[]' | sort | tr '\n' ' ')
    ids=$(grep -o 'GtkMenuItem" id="[a-z]*"' "$WD/menus/$m.xml" | sed 's/.*id="//; s/"//' | sort | tr '\n' ' ')
    [ -n "$acts" ] && [ "$acts" = "$ids" ] && ok "waybar $m menu ids match menu-actions ($acts)" || bad "waybar $m menu: actions '$acts' xml '$ids'"
  done
  wb_ice_acts=$(printf '%s' "$wb_with" | jq -r '.["custom/ice"]["menu-actions"][]' | sed 's#.*/##' | tr '\n' '|')
  [ "$wb_ice_acts" = "ice-action raise|ice-action snapshot|" ] \
    && ok "waybar ICE menu only raises protection" || bad "waybar ICE menu actions: $wb_ice_acts"
  [ "$(printf '%s' "$wb_with" | jq -r '[.["custom/ice"].escape, .["custom/blackwall"].escape] | all')" = true ] \
    && ok "waybar ICE and Blackwall escape markup" || bad "waybar ICE/Blackwall without escape"
else
  printf 'SKIP  jq not installed (waybar config not parsed)\n'
fi
if command -v python3 > /dev/null 2>&1; then
  python3 -I -c 'import sys, xml.etree.ElementTree as E; [E.parse(f) for f in sys.argv[1:]]' "$WD"/menus/*.xml \
    && ok "waybar menus are well-formed XML" || bad "waybar menu XML broken"
fi
# GTK's own CSS parser, as Waybar loads it (needs libgtk-3 and python3).
if command -v python3 > /dev/null 2>&1 && python3 -I -c 'import ctypes; ctypes.CDLL("libgtk-3.so.0")' > /dev/null 2>&1; then
  if python3 -I "${ROOT}/testdata/gtk-css-check.py" "${ROOT}/$WD/style.css" > /dev/null 2>&1; then
    ok "waybar style.css loads in GTK 3"
  else
    bad "waybar style.css has GTK parse errors: $(python3 -I "${ROOT}/testdata/gtk-css-check.py" "${ROOT}/$WD/style.css" 2> /dev/null | head -3)"
  fi
else
  printf 'SKIP  libgtk-3 not available (waybar CSS not parsed)\n'
fi

# Module scripts against fake FreeBSD tools (ifconfig, sysctl, zpool, mixer).
# PATH holds only these and a few base utilities, and BW_SYSPATH keeps lib.sh
# off /sbin and /usr/local/bin: on Forteca the real zpool, sysctl, and iced-tui
# would answer in place of the "not installed" cases.
wbf=$tmp/waybar
mkdir -p "$wbf/base" "$wbf/none"
for t in sh awk cat dirname grep head sed tail timeout tr uname wc; do
  t_path=$(command -v "$t") && ln -s "$t_path" "$wbf/base/$t"
done
wb_env() { # tools-dir command...
  t_dir=$1
  shift
  env -i HOME="$wbf" PATH="$wbf/$t_dir:$wbf/base" BW_SYSPATH="$wbf/none" JACK_STATE_DIR="$wbf/jack" "$@"
}
wb_tool() { mkdir -p "$wbf/$1"; printf '#!/bin/sh\n%s\n' "$3" > "$wbf/$1/$2"; chmod +x "$wbf/$1/$2"; }
wb_tool ok ifconfig 'case "$1" in
-l) echo "bridge0 tap0 em0 em0.40 wgmgmt lo0" ;;
em0) printf "em0: flags=8843<UP,BROADCAST,RUNNING> mtu 1500\n\tinet 192.168.1.10 netmask 0xffffff00\n\tmedia: Ethernet autoselect (1000baseT <full-duplex>)\n\tstatus: active\n" ;;
wgmgmt) printf "wgmgmt: flags=80c1<UP,RUNNING,NOARP> mtu 1420\n\tinet 10.99.0.2 netmask 0xffffffff\n" ;;
*) exit 1 ;; esac'
wb_tool nowg ifconfig 'case "$1" in -l) echo "em0" ;; em0) printf "em0: flags=8843<UP> mtu 1500\n\tinet 192.168.1.10\n\tstatus: active\n" ;; *) exit 1 ;; esac'
wb_tool nocar ifconfig 'case "$1" in -l) echo "em0" ;; em0) printf "em0: flags=8843<UP> mtu 1500\n\tstatus: no carrier\n" ;; *) exit 1 ;; esac'
wb_tool ok sysctl 'case "$2" in dev.cpu.0.temperature) echo 45.0C ;; *) exit 1 ;; esac'
wb_tool ok zpool 'echo "all pools are healthy"'
wb_tool bad zpool 'printf " pool: forteca\n state: DEGRADED\n"'
wb_tool ok mixer 'case "$1" in vol.volume) echo vol.volume=0.75:0.75 ;; vol.mute) echo vol.mute=off ;; esac'
wb_tool bad mixer 'case "$1" in vol.volume) echo vol.volume=0.30:0.30 ;; vol.mute) echo vol.mute=on ;; esac'
wb_tool ok vpnmgr-bar 'echo "UP name=pl-waw if=wg1"'
wb_tool bad vpnmgr-bar 'echo "UP name=\$(id)"; echo second'
wb_case() { # label tools script args expected-text expected-class
  # shellcheck disable=SC2086 # $4 holds separate arguments
  out=$(wb_env "$2" sh "${ROOT}/$WD/scripts/$3" $4 2> /dev/null)
  if command -v jq > /dev/null 2>&1; then
    got=$(printf '%s' "$out" | jq -r '"\(.text)|\(.class[0])"' 2> /dev/null || echo "invalid JSON: $out")
  else
    got=$out
  fi
  case $got in
    "$5|$6"|*"\"text\":\"$5\""*"\"class\":[\"$6\"]"*) ok "waybar $3 $1: $5 ($6)" ;;
    *) bad "waybar $3 $1: expected '$5|$6' got '$got'" ;;
  esac
}
wb_case "em0 + wgmgmt"       ok    link  ""         "em0 · wg"          zielony
wb_case "no wgmgmt"          nowg  link  ""         "em0 · wg --"       zolty
wb_case "no carrier"         nocar link  ""         "em0 no carrier · wg --" czerwony
wb_case "no vpnmgr-bar"      none  vpn   ""         "VPN --"            off
wb_case "UP"                 ok    vpn   ""         "VPN pl-waw"        zielony
wb_case "invalid answer"     bad   vpn   ""         "VPN ?"             czerwony
wb_case "healthy"            ok    zfs   ""         "ZFS"               zielony
wb_case "degraded"           bad   zfs   ""         "ZFS !"             czerwony
wb_case "no zpool"           none  zfs   ""         "ZFS --"            off
wb_case "75%"                ok    audio ""         "75%"               zielony
wb_case "muted"              bad   audio ""         "mute"              off
wb_case "dev.cpu 45"         ok    temp  "0 70 85"  "45°C"              zielony
wb_case "no sensor"          none  temp  ""         "--"                off
# Actions: fixed commands, a message when a tool is missing, no sudo outside a session.
wbl=$wbf/calls
for t in notify-send kitty swaylock sudo iced-tui; do wb_tool act "$t" "echo \"$t \$*\" >> $wbl"; done
wb_tool nottui notify-send "echo \"notify-send \$*\" >> $wbl"
: > "$wbl"; wb_env nottui sh "${ROOT}/$WD/scripts/ice-action" raise
grep -q 'notify-send.*iced-tui is not installed' "$wbl" && ok "waybar ICE action without iced-tui: a message, no error" || bad "waybar ICE action without iced-tui"
: > "$wbl"; wb_env act sh "${ROOT}/$WD/scripts/ice-action" raise
grep -qx 'iced-tui --quickhack 4' "$wbl" && ok "waybar ICE raise runs iced-tui --quickhack 4" || bad "waybar ICE raise: $(cat "$wbl")"
: > "$wbl"; wb_env act sh "${ROOT}/$WD/scripts/blackwall-slide"
if grep -q '^sudo' "$wbl"; then bad "waybar Slide ran sudo without a session"; else ok "waybar Slide without a session: no sudo"; fi
mkdir -p "$wbf/jack"; : > "$wbf/jack/session"; : > "$wbl"
wb_env act sh "${ROOT}/$WD/scripts/blackwall-slide"
[ "$(tr '\n' '|' < "$wbl")" = "sudo -n /usr/local/bin/jack slide|swaylock -f|" ] \
  && ok "waybar Slide: sudo -n jack slide, then swaylock -f" || bad "waybar Slide calls: $(tr '\n' '|' < "$wbl")"
wb_exec_ok=1
for f in "$WD"/scripts/*; do
  case $f in */lib.sh) continue ;; esac
  [ -x "$f" ] || { bad "waybar $f is not executable"; wb_exec_ok=0; }
done
[ "$wb_exec_ok" -eq 1 ] && ok "waybar scripts are executable"
if grep -En 'pgrep|eval |curl|fetch |wget' "$WD"/scripts/* > /dev/null; then
  bad "waybar scripts use pgrep, eval, or the network"
else
  ok "waybar scripts: no pgrep, eval, or network"
fi

# iced-bar (C): -Werror build everywhere; the full test suite runs on FreeBSD
# (kqueue, a few seconds) or with VERIFY_SLOW=1 elsewhere (1 s re-read).
if command -v cc > /dev/null 2>&1; then
  ibtmp=$tmp/iced
  mkdir -p "$ibtmp"
  if cc -std=c11 -O2 -Wall -Wextra -Wpedantic -Werror -o "$ibtmp/iced-bar" "$WD/iced-bar/iced-bar.c" 2> "$ibtmp/err"; then
    ok "iced-bar builds (C11, -Wall -Wextra -Wpedantic -Werror)"
    if [ "$(uname -s)" = FreeBSD ] || [ "${VERIFY_SLOW:-0}" = 1 ]; then
      if TMPDIR=$ibtmp sh "$WD/iced-bar/test.sh" "$ibtmp/iced-bar" 3 > "$ibtmp/test.log" 2>&1; then
        ok "iced-bar test suite: $(tail -n 1 "$ibtmp/test.log")"
      else
        bad "iced-bar test suite: $(grep FAIL "$ibtmp/test.log" | head -3)"
      fi
    else
      printf 'SKIP  iced-bar test suite (FreeBSD, or VERIFY_SLOW=1)\n'
    fi
    if [ "${VERIFY_SLOW:-0}" = 1 ]; then
      if TMPDIR=$ibtmp sh "$WD/iced-bar/test.sh" "$WD/scripts/iced-bar.sh" 7 > "$ibtmp/test-sh.log" 2>&1; then
        ok "iced-bar.sh passes the same suite: $(tail -n 1 "$ibtmp/test-sh.log")"
      else
        bad "iced-bar.sh test suite: $(grep FAIL "$ibtmp/test-sh.log" | head -3)"
      fi
    fi
  else
    bad "iced-bar does not build: $(head -3 "$ibtmp/err")"
  fi
else
  printf 'SKIP  no C compiler (iced-bar not built)\n'
fi

echo
echo "=== sway / mako / swaylock / swaynag ==="
if grep -Eq 'bindsym|bindcode|exec |^bar' adapters/sway/colors; then
  bad "sway adapter contains binds, exec, or a bar"
else
  ok "sway adapter is colors only"
fi
check "sway client.focused is CYAN" grep -Eq '^client\.focused +#00d4c8' adapters/sway/colors
palette_only adapters/sway/colors '#'
palette_only adapters/mako/config '#'
palette_only adapters/swaylock/config '#'
palette_only adapters/swaynag/config '='
if grep -q 'font=' adapters/mako/config adapters/swaylock/config adapters/swaynag/config; then
  bad "mako/swaylock/swaynag adapter sets font"
else
  ok "mako/swaylock/swaynag are colors only"
fi
check "mako critical urgency present" grep -q '^\[urgency=critical\]$' adapters/mako/config
check "swaylock ring is CYAN" grep -q '^ring-color=#00d4c8$' adapters/swaylock/config
# The types "error" (the default) and "warning" (sway's exit question) carry
# their own colours, which win over the general part of the file.
for t in error:e05050 warning:ffb020; do
  if awk -v t="[${t%%:*}]" -v b="border=${t#*:}" '
       /^\[/ { on = ($0 == t) }
       on && /=/ { split($0, kv, "="); k[kv[1]] = 1; if ($0 == b) hit = 1 }
       END { exit !(hit && k["background"] && k["text"] && k["border-bottom"] && k["button-background"] && k["button-text"] && k["details-background"]) }
     ' adapters/swaynag/config; then
    ok "swaynag [${t%%:*}] sets every colour, border #${t#*:}"
  else
    bad "swaynag [${t%%:*}] is missing a colour (swaynag then shows its own)"
  fi
done
# No title bars: the same lines in the fragment, the README, and the installer.
nt_ok=1
for f in adapters/sway/sway.conf.fragment README.md install.sh; do
  for k in 'default_border pixel 2' 'default_floating_border pixel 2'; do
    grep -q "$k" "$f" || { bad "$f lacks: $k"; nt_ok=0; }
  done
done
[ "$nt_ok" -eq 0 ] || ok "sway: title bars off in the fragment, the README, and install.sh"
# sway takes a line that ends in } as the end of a block, so a one-line
# "bar { swaybar_command waybar }" makes it reject the whole config.
oneline=$(grep -nE 'bar \{ *[a-z_]+ .*\}' README.md install.sh adapters/sway/* dotfiles/waybar/README.md || true)
if [ -z "$oneline" ]; then ok "no one-line sway bar block in the instructions"; else bad "one-line sway bar block (sway rejects it): $oneline"; fi
if command -v sway >/dev/null 2>&1; then
  mkdir -p "$tmp/run"
  chmod 700 "$tmp/run"
  { printf 'set $term kitty\nbindsym Mod4+Return exec $term\n'
    sed "s#~/.config/retrocrt#$ROOT#" adapters/sway/sway.conf.fragment
    printf 'bar {\n    swaybar_command waybar\n}\n'; } > "$tmp/sway.conf"
  if swayout=$(env -u WAYLAND_DISPLAY -u DISPLAY -u SWAYSOCK XDG_RUNTIME_DIR="$tmp/run" \
      WLR_BACKENDS=headless WLR_RENDERER=pixman sway --validate -c "$tmp/sway.conf" 2>&1); then
    ok "sway --validate accepts the fragment and the Waybar block"
  else
    bad "sway --validate: $swayout"
  fi
else
  printf 'SKIP  sway not installed\n'
fi

echo
echo "=== hikaru ==="
HC=adapters/hikaru/hikaru.conf.fragment
HL=adapters/hikaru/hikaru-lock.args
if need_hex "$HC" $BACKGROUND $BACKGROUND_ALT $DIM $CYAN $AMBER; then
  ok "$HC canonical colors"
fi
for key in color-background color-focused color-inactive color-unfocused color-urgent; do
  # Hikaru's parser accepts exactly '#' + 6 hex digits.
  if grep -Eq "^${key} #[0-9a-fA-F]{6}\$" "$HC"; then
    ok "hikaru $key is #rrggbb"
  else
    bad "hikaru $key missing or not #rrggbb"
  fi
done
# Every hex in the hikaru adapter must come from the palette.
for f in "$HC" "$HL"; do
  hexes=$(grep -v '^#' "$f" | grep -Eio '(#|0x)[0-9a-f]{6}' | sed 's/^0x/#/' | tr 'A-F' 'a-f' | sort -u)
  for h in $hexes; do
    if ! grep -Eiq "^[A-Z_]+=${h}\$" palette; then
      bad "$f uses $h which is not in palette"
    fi
  done
  ok "$f hex values are in palette"
done
if grep -Eiq '1e1e2e|89b4fa|585b70|313244|f38ba8|cdd6f4' "$HC" "$HL"; then
  bad "hikaru adapter still contains Catppuccin colors"
else
  ok "hikaru adapter has no Catppuccin colors"
fi
if grep -Eq '^(border|focus-border|gap-|cursor|layout|exec |bind)' "$HC"; then
  bad "hikaru adapter sets non-color keys"
else
  ok "hikaru adapter is colors only"
fi
need_hex "$HL" 0x0a0e14 0x00d4c8 0xe05050 && ok "hikaru-lock waylock colors"

echo
echo "=== install.sh ==="
# inst HOME [args...]: run install.sh in a throwaway HOME, output in $tmp/inst.out
inst() {
  i_home=$1
  shift
  mkdir -p "$i_home"
  env -u XDG_CONFIG_HOME HOME="$i_home" sh "$ROOT/install.sh" "$@" > "$tmp/inst.out" 2>&1
}
for sys in void freebsd; do
  if RETROCRT_SYSTEM=$sys inst "$tmp/$sys" --dotfiles; then
    ok "install.sh --dotfiles ($sys, scratch HOME)"
  else
    bad "install.sh --dotfiles ($sys): $(tail -n 2 "$tmp/inst.out")"
  fi
done
if [ -e "$tmp/freebsd/.config/waybar/config.jsonc" ] && [ ! -e "$tmp/void/.config/waybar" ]; then
  ok "install.sh puts Waybar on FreeBSD only"
else
  bad "install.sh: Waybar must be installed on FreeBSD only"
fi
# Every link resolves (a renamed file in the repository would leave it dangling).
dangling=$(find "$tmp/void" "$tmp/freebsd" -type l ! -exec test -e {} \; -print)
if [ -z "$dangling" ]; then ok "install.sh leaves no dangling link"; else bad "dangling links: $dangling"; fi

mkdir -p "$tmp/copy/.config/mako"
echo mine > "$tmp/copy/.config/mako/config"
inst "$tmp/copy" --link && inst "$tmp/copy" --copy && inst "$tmp/copy" --copy && rc=0 || rc=$?
if [ "$rc" -ne 0 ]; then
  bad "install.sh --link, then --copy: $(tail -n 2 "$tmp/inst.out")"
elif [ -n "$(find "$tmp/copy" -type l)" ] || ! cmp -s "$tmp/copy/.config/kitty/themes/retrocrt.conf" "$KT"; then
  bad "install.sh --copy after --link leaves links or wrong content"
else
  ok "install.sh --copy after --link copies the files"
fi
baks=$(find "$tmp/copy" -name '*.bak.*')
if [ "$(cat $baks)" = mine ]; then
  ok "install.sh backs up your file once, unchanged copies never"
else
  bad "install.sh backups unexpected: $baks"
fi

mkdir -p "$tmp/dry"
inst "$tmp/dry" --dry-run --dotfiles || bad "install.sh --dry-run failed"
if [ -z "$(ls -A "$tmp/dry")" ] && ! grep -q '^backed up' "$tmp/inst.out"; then ok "install.sh --dry-run changes nothing"; else bad "install.sh --dry-run changed the HOME"; fi
if grep -qi ghostty "$tmp/inst.out" && ! command -v ghostty >/dev/null 2>&1; then
  grep -v '^DRY:' "$tmp/inst.out" | grep -qi ghostty && bad "install.sh shows the Ghostty hint without Ghostty" || ok "install.sh: Ghostty hint only with Ghostty"
fi

mkdir -p "$tmp/xdg"
if HOME="$tmp/xdg" XDG_CONFIG_HOME="$tmp/xdg/cfg" sh "$ROOT/install.sh" >/dev/null 2>&1 &&
   [ -e "$tmp/xdg/cfg/kitty/themes/retrocrt.conf" ] && [ -e "$tmp/xdg/.config/retrocrt/adapters/tmux/battery" ]; then
  ok "install.sh follows XDG_CONFIG_HOME; ~/.config/retrocrt stays put"
else
  bad "install.sh with XDG_CONFIG_HOME: programs or ~/.config/retrocrt in the wrong place"
fi

pk_void=$(RETROCRT_SYSTEM=void sh "$ROOT/install.sh" --packages)
pk_bsd=$(RETROCRT_SYSTEM=freebsd sh "$ROOT/install.sh" --packages)
pk_ok=1
for w in 'xbps-install -S' elogind dbus '/var/service/' 'JetBrainsMono.tar.xz' 'fc-cache' 'git clone' 'dbus-run-session sway'; do
  case $pk_void in *"$w"*) ;; *) bad "--packages for Void lacks: $w"; pk_ok=0 ;; esac
done
for w in 'pkg install' seatd dbus 'pw groupmod video' waybar nerd-fonts-jetbrainsmono 'git clone' 'dbus-run-session sway'; do
  case $pk_bsd in *"$w"*) ;; *) bad "--packages for FreeBSD lacks: $w"; pk_ok=0 ;; esac
done
case $pk_void in *'pkg install'*|*waybar*) bad "--packages for Void lists FreeBSD packages"; pk_ok=0 ;; esac
case $pk_bsd in *xbps*|*elogind*) bad "--packages for FreeBSD lists Void packages"; pk_ok=0 ;; esac
[ "$pk_ok" -eq 1 ] && ok "install.sh --packages: Void and FreeBSD lists"
if RETROCRT_SYSTEM=nonsense sh "$ROOT/install.sh" --packages >/dev/null 2>&1; then
  bad "install.sh accepts an unknown RETROCRT_SYSTEM"
else
  ok "install.sh rejects an unknown RETROCRT_SYSTEM"
fi

echo
echo "=== dotfiles ==="
# Load each config from the HOME that install.sh --dotfiles filled above.
dothome=$tmp/void
if command -v vim >/dev/null 2>&1; then
  : > "$tmp/vimrc.log"
  RETROCRT_LOG="$tmp/vimrc.log" HOME="$dothome" vim --not-a-term -n -u "$dothome/.vimrc" \
    -S "$ROOT/testdata/verify-vimrc.vim" </dev/null >/dev/null 2>&1 && rc=0 || rc=$?
  if [ "$rc" -eq 0 ]; then
    ok "vimrc: colorscheme, ~/.vim/undo, status line, mode colors as the theme"
  else
    bad "vimrc failed (testdata/verify-vimrc.vim, exit $rc) $(cat "$tmp/vimrc.log")"
  fi
  # vim without +clipboard (the package on both systems) under Sway: unnamed
  # yanks go to wl-copy.
  if vim --version | grep -q -- '-clipboard'; then
    mkdir -p "$dothome/bin"
    printf '#!/bin/sh\ncat > "%s/wl-copy.out"\n' "$dothome" > "$dothome/bin/wl-copy"
    chmod +x "$dothome/bin/wl-copy"
    printf 'yank me\n' > "$dothome/yank.txt"
    HOME="$dothome" PATH="$dothome/bin:$PATH" WAYLAND_DISPLAY=wayland-verify \
      vim --not-a-term -n -es -u "$dothome/.vimrc" -c '1normal yy' -c 'qa!' "$dothome/yank.txt" >/dev/null 2>&1 || true
    if [ "$(cat "$dothome/wl-copy.out" 2>/dev/null)" = "yank me" ]; then
      ok "vimrc sends yanks to wl-copy when vim has no +clipboard"
    else
      bad "vimrc wl-copy fallback did not receive the yank"
    fi
  else
    printf 'SKIP  vim has +clipboard; wl-copy fallback not used\n'
  fi
fi

if command -v nvim >/dev/null 2>&1; then
  # oil.nvim is a hand-installed pack; its absence is a notice, not a failure.
  # Unset, not empty: Neovim takes an empty XDG_CONFIG_HOME as a relative path.
  nvimout=$(env -u XDG_CONFIG_HOME -u XDG_DATA_HOME -u XDG_STATE_HOME -u XDG_CACHE_HOME \
    HOME="$dothome" nvim --headless -c "luafile $ROOT/testdata/verify-ui.lua" 2>&1) && rc=0 || rc=$?
  nvimout=$(printf '%s\n' "$nvimout" | tr -d '\r' | grep -v 'oil\.nvim' | grep -v 'verify_cmd' | grep -v '^[[:space:]]*$' || true)
  if [ "$rc" -eq 0 ] && [ -z "$nvimout" ]; then
    ok "nvim config: colorscheme, status line, mode colors as the theme"
  else
    bad "nvim config failed (testdata/verify-ui.lua, exit $rc) ${nvimout}"
  fi
else
  printf 'SKIP  nvim not installed\n'
fi

if command -v zsh >/dev/null 2>&1; then
  check "zshrc parses (zsh -n)" zsh -n "$ROOT/dotfiles/zsh/zshrc"
  # zsh by its full path (on FreeBSD it is not in /usr/bin) and a PATH with
  # nothing in it but a fake starship, so an installed one does not count.
  # -d: without the system's zshrc, which could change PATH.
  zsh_bin=$(command -v zsh)
  mkdir -p "$tmp/fakebin" "$tmp/emptybin"
  printf '#!/bin/sh\n[ "$1 $2" = "init zsh" ] && echo "PROMPT=starship-init-ran"\n' > "$tmp/fakebin/starship"
  chmod +x "$tmp/fakebin/starship"
  zrun() { # bin-dir command
    env -i HOME="$dothome" ZDOTDIR="$dothome" TERM=xterm-256color PATH="$1" "$zsh_bin" -d -i -c "$2" 2>&1 || true
  }
  case $(zrun "$tmp/fakebin" 'print -r -- "$PROMPT"') in
    *starship-init-ran*) ok "zshrc runs starship init zsh" ;;
    *) bad "zshrc did not run starship init: $(zrun "$tmp/fakebin" 'print -r -- "$PROMPT"')" ;;
  esac
  # Starship init must come after the vi-mode widget so it wraps it.
  if awk '/zle -N zle-keymap-select/ { w = NR } /starship init zsh/ { s = NR } END { exit !(w && s && s > w) }' "$ROOT/dotfiles/zsh/zshrc"; then
    ok "zshrc: starship init after the zle-keymap-select widget"
  else
    bad "zshrc: starship init must follow the zle-keymap-select widget"
  fi
  zout=$(zrun "$tmp/emptybin" 'print -r -- "$PROMPT"')
  case $zout in
    *'brak starship'*'❯'*) ok "zshrc without starship: message and a plain prompt" ;;
    *) bad "zshrc without starship: ${zout}" ;;
  esac
  zout=$(zrun "$tmp/fakebin" 'print -r -- "$ZSH_HIGHLIGHT_STYLES[path] $ZSH_HIGHLIGHT_STYLES[reserved-word] $path[-1]"' | tail -n 1)
  if [ "$zout" = "fg=$CYAN fg=$CYAN $dothome/.local/bin" ]; then
    ok "zshrc takes its colors from the adapter; ~/.local/bin is in PATH"
  else
    bad "zshrc colors or PATH: ${zout}"
  fi
else
  printf 'SKIP  zsh not installed\n'
fi

finished=1
echo
if [ "$fail" -ne 0 ]; then
  echo "verify: FAILED"
  exit 1
fi
echo "verify: PASSED"
