#!/bin/sh
# retrocrt — install adapters (and, with --dotfiles, dotfiles/) into a home directory.
# Systems: Void Linux (laptop, no bar) and FreeBSD (PC, Waybar). Sway is the WM
# and Kitty the terminal on both.
# Does not install packages, plugin managers, or fonts; --packages only prints commands.

set -eu

REPO=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
# Fixed even with XDG_CONFIG_HOME set: the tmux, zsh, and sway lines name this path.
DEST="$HOME/.config/retrocrt"
# Where the programs look for their configuration. Starship and Waybar stay in
# ~/.config: Starship reads only that, and the Waybar files name it.
CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"

usage() {
  cat <<EOF
install.sh [options]

  --link         symlink this repository to $DEST (default)
  --copy         copy palette, README, adapters, and dotfiles to $DEST
  --dotfiles     also install dotfiles/: ~/.vimrc, ~/.zshrc, and the Neovim
                 config (init.lua, lua/config, lua/plugins, after/ftplugin);
                 on FreeBSD also the Projekt Blackwall Waybar
                 (~/.config/waybar: config, modules, menus, scripts, style)
  --packages     print the package, service, and git clone commands for this
                 system, then exit
  --hikaru-conf  rewrite the five color-* lines in hikaru/hikaru.conf
                 (optional HikaruWM; timestamped backup; only if the file exists)
  --dry-run      print actions without changing files
  --help         show this help

  RETROCRT_SYSTEM=void|freebsd  overrides system detection (e.g. to prepare
                 or test the FreeBSD files on another machine)

Systems: Void Linux (glibc or musl) and FreeBSD; POSIX sh, base utilities only.
Main stack: Sway + Kitty + tmux + zsh + Vim/Neovim.

Installs visual adapters:
  Vim colorscheme, Neovim colorscheme + oil highlights, Yazi theme.toml,
  Kitty theme, foot and Ghostty themes, zsh colors, Starship prompt, tmux styles
  (+ powerline status line), Sway colors, mako, swaylock, swaynag, HikaruWM colors.
  Sway colors are included, not a full sway config.

Existing files are moved to <name>.bak.<timestamp> before they are replaced.

Adapters do not change: fonts, Kitty padding/opacity, bindkey,
Oh My Zsh plugin lists, tmux keybinds, or Sway keybinds/outputs.
--dotfiles installs your own vimrc, zshrc, and Neovim config from this
repository.
EOF
}

detect_system() {
  case ${RETROCRT_SYSTEM:-} in
    void|freebsd) echo "$RETROCRT_SYSTEM"; return 0 ;;
    '') ;;
    *) echo "RETROCRT_SYSTEM must be void or freebsd, not '$RETROCRT_SYSTEM'" >&2; return 1 ;;
  esac
  case $(uname -s 2>/dev/null) in
    FreeBSD) echo freebsd; return 0 ;;
    Linux)
      # shellcheck disable=SC1091
      if [ -r /etc/os-release ] && [ "$(. /etc/os-release && printf '%s' "${ID:-}")" = void ]; then
        echo void
        return 0
      fi
      ;;
  esac
  echo unsupported
}

print_packages() {
  # Printed, not run: review, then run the root lines as root.
  user=${SUDO_USER:-${DOAS_USER:-$(id -un)}}
  [ "$user" != root ] || user=YOUR_LOGIN
  if [ "$SYSTEM" = unsupported ]; then
    printf '# This is neither Void Linux nor FreeBSD; both lists follow.\n\n'
  fi
  if [ "$SYSTEM" != freebsd ]; then
    cat <<'EOF'
# Void Linux, glibc or musl (as root); update first with: xbps-install -Su
xbps-install -S sway swaylock swayidle swaybg mako kitty foot wl-clipboard dbus elogind \
    mesa-dri tmux zsh starship git fzf vim neovim yazi dejavu-fonts-ttf curl xz
# elogind gives Sway the seat, sets XDG_RUNTIME_DIR, and suspends on lid close.
ln -s /etc/sv/dbus /var/service/
ln -s /etc/sv/elogind /var/service/
# acpid handles the lid too and conflicts with elogind: turn it off if it is on.
rm -f /var/service/acpid
# Font, the same as on FreeBSD (as yourself, not root). xbps has it only together
# with every other family (nerd-fonts-ttf), so take it from the Nerd Fonts release:
mkdir -p ~/.local/share/fonts/JetBrainsMono
curl -fL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz |
    tar -xJ -C ~/.local/share/fonts/JetBrainsMono --wildcards 'JetBrainsMonoNerdFontMono-*'
fc-cache -f

EOF
  fi
  if [ "$SYSTEM" != void ]; then
    cat <<EOF
# FreeBSD (as root). Sway needs seatd and the video group (FreeBSD Handbook,
# Wayland chapter). XDG_RUNTIME_DIR is set automatically since FreeBSD 14.1.
pkg install sway swaylock swayidle swaybg mako kitty foot wl-clipboard dbus seatd drm-kmod \\
    waybar libnotify tmux zsh starship git fzf vim neovim yazi nerd-fonts-jetbrainsmono sudo
sysrc seatd_enable=YES
service seatd start
pw groupmod video -m $user
# GPU driver from drm-kmod, one of: sysrc kld_list+=i915kms | amdgpu | radeonkms
# CPU temperature for Waybar, one of: sysrc kld_list+=coretemp | amdtemp

EOF
  fi
  cat <<'EOF'
# Both systems (as yourself): what dotfiles/zsh/zshrc and dotfiles/nvim load
git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh ~/.oh-my-zsh
git clone --depth 1 https://github.com/zsh-users/zsh-autosuggestions ~/.oh-my-zsh/custom/plugins/zsh-autosuggestions
git clone --depth 1 https://github.com/zsh-users/zsh-syntax-highlighting ~/.oh-my-zsh/custom/plugins/zsh-syntax-highlighting
git clone --depth 1 https://github.com/stevearc/oil.nvim ~/.local/share/nvim/site/pack/retro/start/oil.nvim
chsh -s "$(command -v zsh)"

# Start Sway from a console login; mako needs the session bus:
#   dbus-run-session sway
EOF
}

MODE='link'
DRY=0
DOTFILES=0
PACKAGES=0
HIKARU_CONF=0
SYSTEM=$(detect_system)
for arg in "$@"; do
  case "$arg" in
    --link) MODE='link' ;;
    --copy) MODE='copy' ;;
    --dotfiles) DOTFILES=1 ;;
    --packages) PACKAGES=1 ;;
    --hikaru-conf) HIKARU_CONF=1 ;;
    --dry-run) DRY=1 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "unknown option: $arg" >&2; usage >&2; exit 1 ;;
  esac
done

if [ "$PACKAGES" -eq 1 ]; then
  print_packages
  exit 0
fi

run() {
  if [ "$DRY" -eq 1 ]; then
    printf 'DRY:'
    printf ' %s' "$@"
    printf '\n'
  else
    "$@"
  fi
}

same() {
  # Two regular files, or two directory trees, with the same content.
  if [ -d "$1" ] && [ -d "$2" ]; then
    diff -r "$1" "$2" >/dev/null 2>&1
  else
    [ -f "$1" ] && [ -f "$2" ] && cmp -s "$1" "$2"
  fi
}

backup_if_real() {
  # If path exists and is not already our symlink, keep a timestamped backup.
  target=$1
  if [ -e "$target" ] || [ -L "$target" ]; then
    if [ -L "$target" ]; then
      cur=$(readlink "$target" || true)
      case "$cur" in
        "$REPO"/*|"$DEST"/*) return 0 ;;
      esac
    fi
    bak="${target}.bak.$(date +%Y%m%d%H%M%S)"
    run mv "$target" "$bak"
    if [ "$DRY" -eq 0 ]; then
      echo "backed up $target -> $bak"
    fi
  fi
}

place() {
  # place FILE TARGET: FILE is a path in the repository. Links go through $DEST.
  src=$1
  dst=$2
  run mkdir -p "$(dirname "$dst")"
  if [ ! -L "$dst" ] && same "$REPO/$src" "$dst"; then
    # An unchanged copy from an earlier --copy: no backup needed.
    [ "$MODE" = link ] || return 0
    run rm -r "$dst"
  else
    backup_if_real "$dst"
  fi
  if [ "$MODE" = link ]; then
    run ln -sfn "$DEST/$src" "$dst"
  else
    # cp would follow a link left by --link and write into the repository.
    if [ -L "$dst" ]; then
      run rm "$dst"
    fi
    run cp -R "$REPO/$src" "$dst"
  fi
}

apply_hikaru_colors() {
  # Replace (or append) the color-* keys from the fragment in a personal
  # hikaru.conf. Writes through symlinks, keeps every other line as is.
  frag="$REPO/adapters/hikaru/hikaru.conf.fragment"
  conf="$CONFIG/hikaru/hikaru.conf"
  if [ ! -f "$conf" ]; then
    echo "hikaru: $conf not found; copy Hikaru's sample first, then re-run with --hikaru-conf"
    return 0
  fi
  tmp=$(mktemp "${TMPDIR:-/tmp}/retrocrt-hikaru.XXXXXX")
  awk -v frag="$frag" '
    BEGIN {
      while ((getline l < frag) > 0) {
        if (l ~ /^color-[a-z]+ #/) { split(l, a, " "); v[a[1]] = a[2]; order[++n] = a[1] }
      }
    }
    { split($0, b, " ")
      if (b[1] in v) { print b[1], v[b[1]]; seen[b[1]] = 1 } else print }
    END { for (i = 1; i <= n; i++) if (!(order[i] in seen)) print order[i], v[order[i]] }
  ' "$conf" > "$tmp"
  if cmp -s "$tmp" "$conf"; then
    echo "hikaru: colors already set in $conf"
  elif [ "$DRY" -eq 1 ]; then
    echo "DRY: would update color-* in $conf (diff follows)"
    diff "$conf" "$tmp" || true
  else
    bak="${conf}.bak.$(date +%Y%m%d%H%M%S)"
    cp "$conf" "$bak"
    cat "$tmp" > "$conf"
    echo "hikaru: updated color-* in $conf (backup: $bak)"
  fi
  rm -f "$tmp"
}

echo "repo: $REPO"
echo "dest: $DEST"
echo "mode: $MODE"
echo "os:   $(uname -sr 2>/dev/null) ($SYSTEM)"

if [ "$DEST" != "$REPO" ]; then
  run mkdir -p "$(dirname "$DEST")"
  if [ "$MODE" = link ]; then
    if [ ! -L "$DEST" ]; then
      backup_if_real "$DEST"
    fi
    run ln -sfn "$REPO" "$DEST"
  else
    # Left by --link: cp would copy the repository onto itself.
    if [ -L "$DEST" ]; then
      run rm "$DEST"
    fi
    run mkdir -p "$DEST"
    run cp "$REPO/palette" "$REPO/README.md" "$DEST/"
    run cp -R "$REPO/adapters" "$REPO/dotfiles" "$DEST/"
  fi
fi

# Vim adapter
place adapters/vim/colors/retrocrt.vim "$HOME/.vim/colors/retrocrt.vim"

# Neovim adapter (does not replace init.lua)
place adapters/nvim/lua/retrocrt.lua "$CONFIG/nvim/lua/retrocrt.lua"
place adapters/nvim/colors/retrocrt.lua "$CONFIG/nvim/colors/retrocrt.lua"

# Yazi adapter (theme only)
place adapters/yazi/theme.toml "$CONFIG/yazi/theme.toml"

# Kitty adapter, main terminal (theme file only; does not edit kitty.conf)
place adapters/kitty/retrocrt.conf "$CONFIG/kitty/themes/retrocrt.conf"

# foot adapter, fallback terminal (theme file only; does not edit font/pad/alpha)
place adapters/foot/retrocrt "$CONFIG/foot/themes/retrocrt"

# Ghostty adapter, optional (theme file only; does not edit font/padding/opacity)
place adapters/ghostty/retrocrt "$CONFIG/ghostty/themes/retrocrt"

# mako / swaylock / swaynag (color configs only; does not replace Sway keybinds)
place adapters/mako/config "$CONFIG/mako/config"
place adapters/swaylock/config "$CONFIG/swaylock/config"
place adapters/swaynag/config "$CONFIG/swaynag/config"

# Starship prompt theme (zsh)
place adapters/starship/retrocrt.toml "$HOME/.config/starship.toml"

# HikaruWM: mako above is the file hikaru-autostart reads.
# hikaru.conf is a personal file, so it is only touched with --hikaru-conf.
# hikaru-lock is installed by Hikaru; its waylock flags are printed below.
if [ "$HIKARU_CONF" -eq 1 ]; then
  apply_hikaru_colors
fi

# Dotfiles (opt-in): your vimrc, zshrc, and Neovim config from dotfiles/.
# Neovim gets per-directory links so nvim/lua stays a real directory for the
# adapter's retrocrt.lua and for anything else you keep there.
WAYBAR_ICONS=no
if [ "$DOTFILES" -eq 1 ]; then
  place dotfiles/vim/vimrc "$HOME/.vimrc"
  run mkdir -p "$HOME/.vim/undo"
  run chmod 700 "$HOME/.vim/undo"
  place dotfiles/nvim/init.lua "$CONFIG/nvim/init.lua"
  place dotfiles/nvim/lua/config "$CONFIG/nvim/lua/config"
  place dotfiles/nvim/lua/plugins "$CONFIG/nvim/lua/plugins"
  place dotfiles/nvim/after/ftplugin "$CONFIG/nvim/after/ftplugin"
  place dotfiles/zsh/zshrc "$HOME/.zshrc"
  # Projekt Blackwall Waybar: FreeBSD only (the Void laptop has no bar).
  if [ "$SYSTEM" = freebsd ]; then
    for f in config.jsonc style.css modules menus scripts; do
      place "dotfiles/waybar/$f" "$HOME/.config/waybar/$f"
    done
    # Icons only with a Nerd Font; without icons.jsonc the bar uses text.
    if command -v fc-list > /dev/null 2>&1 && fc-list : family 2> /dev/null | grep -qi 'nerd font'; then
      place dotfiles/waybar/icons.jsonc "$HOME/.config/waybar/icons.jsonc"
      WAYBAR_ICONS=yes
    fi
  fi
fi

echo
if [ "$DRY" -eq 1 ]; then
  echo "Dry run: nothing was changed."
elif [ "$DOTFILES" -eq 1 ]; then
  echo "Installed visual adapters and dotfiles (vimrc, zshrc, Neovim config)."
else
  echo "Installed visual adapters."
fi
echo
echo "Add these lines if they are not already present:"
echo
echo "  kitty, main terminal ($CONFIG/kitty/kitty.conf):"
echo "    include themes/retrocrt.conf"
echo "    font_family JetBrainsMono Nerd Font Mono"
echo
echo "  sway, main WM ($CONFIG/sway/config). Start from the default config"
case $SYSTEM in
  void) echo "  (/etc/sway/config), which sets foot as the terminal:" ;;
  freebsd) echo "  (/usr/local/etc/sway/config), which sets foot as the terminal:" ;;
  *) echo "  (Void /etc/sway/config, FreeBSD /usr/local/etc/sway/config), which sets foot:" ;;
esac
echo "    set \$term kitty"
echo "    include $DEST/adapters/sway/colors"
echo "    default_border pixel 2"
echo "    default_floating_border pixel 2"
echo "  The border lines remove the title bars; for windows that are already open:"
echo "    swaymsg '[all] border pixel 2'"
if [ "$SYSTEM" != freebsd ]; then
  echo "  Laptop: delete its bar { } block; tmux shows battery, time, and date."
fi
if [ "$SYSTEM" != void ]; then
  echo "  FreeBSD: replace its bar { } block with Waybar, on three lines (sway"
  echo "  rejects a block written on one line):"
  echo "    bar {"
  echo "        swaybar_command waybar"
  echo "    }"
fi
echo
if [ "$SYSTEM" = freebsd ]; then
  echo "  waybar (Projekt Blackwall):"
  if [ "$DOTFILES" -eq 0 ]; then
    echo "    ./install.sh --dotfiles installs it into ~/.config/waybar"
  elif [ "$WAYBAR_ICONS" = yes ]; then
    echo "    Nerd Font found: icons.jsonc installed (icons)"
  else
    echo "    no Nerd Font: icons.jsonc not installed (text labels);"
    echo "    pkg install nerd-fonts-jetbrainsmono, then run --dotfiles again"
  fi
  echo "    iced-bar (C, kqueue): make -C $DEST/dotfiles/waybar/iced-bar test install"
  echo "    until then the ICE modules use scripts/iced-bar.sh (polls every 5 s)"
  echo "    reload without logging out: pkill -USR2 -x waybar"
  echo
fi
echo "  tmux (~/.tmux.conf):"
echo "    source-file $DEST/adapters/tmux/retrocrt.conf"
echo "    source-file $DEST/adapters/tmux/power.conf   # powerline bar; omit for flat"
# Laptop or PC: the battery script in auto mode prints only if there is one.
if [ -n "$(sh "$REPO/adapters/tmux/battery" auto 2>/dev/null)" ]; then
  echo "    # battery found (laptop): shown by default (auto); to pin it:"
  echo "    # set -g @retrocrt_battery on"
else
  echo "    # no battery found (PC): hidden by default (auto); to pin it:"
  echo "    # set -g @retrocrt_battery off"
fi
echo
if [ "$DOTFILES" -eq 0 ]; then
  echo "  vim  (~/.vimrc):"
  echo "    colorscheme retrocrt"
  echo
  echo "  nvim ($CONFIG/nvim/init.lua):"
  echo "    vim.cmd.colorscheme('retrocrt')"
  echo
  echo "  zsh (~/.zshrc) after Oh My Zsh; zsh-syntax-highlighting stays the last plugin:"
  echo "    source $DEST/adapters/zsh/retrocrt.zsh"
  echo "    eval \"\$(starship init zsh)\"   # last line; theme: ~/.config/starship.toml"
  echo
fi
echo "  foot, fallback terminal ($CONFIG/foot/foot.ini, top of file):"
echo "    include=$CONFIG/foot/themes/retrocrt"
echo
if command -v ghostty >/dev/null 2>&1 || [ -e "$CONFIG/ghostty/config" ] || [ -e "$CONFIG/ghostty/config.ghostty" ]; then
  echo "  ghostty, optional ($CONFIG/ghostty/config):"
  echo "    theme = retrocrt"
  echo
fi
if [ "$HIKARU_CONF" -eq 1 ] || command -v hikaru >/dev/null 2>&1 || [ -d "$CONFIG/hikaru" ]; then
  echo "  hikaru, optional WM ($CONFIG/hikaru/hikaru.conf):"
  echo "    re-run with --hikaru-conf, or replace the five color-* lines with"
  echo "    $DEST/adapters/hikaru/hikaru.conf.fragment"
  echo "    waylock colors for hikaru-lock: $DEST/adapters/hikaru/hikaru-lock.args"
  echo "    note: a personal mako/config replaces Hikaru's shipped mako layout"
  echo "    entirely (font, size, anchor); the retrocrt mako adapter is colors only."
  echo
fi
case $SYSTEM in
  void)
    echo "Void Linux: elogind (with dbus) gives Sway the seat and sets XDG_RUNTIME_DIR"
    echo "at login. Turn acpid off when elogind is on; both handle the lid."
    ;;
  freebsd)
    echo "FreeBSD: Sway needs seatd running and your user in the video group."
    echo "XDG_RUNTIME_DIR is set automatically since FreeBSD 14.1."
    ;;
  *)
    echo "This is neither Void Linux nor FreeBSD; the adapters are installed anyway."
    ;;
esac
echo "Start Sway with: dbus-run-session sway   (mako needs the session bus)"
echo "Packages, services, and git clones for this system: ./install.sh --packages"
