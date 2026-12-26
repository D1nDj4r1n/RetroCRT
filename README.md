# retrocrt

Universal visual system for this workstation.

Not a product theme pack. Not Warehouse OS / WOS. One palette, semantic roles, small adapters.

Systems: **Void Linux** (the laptop) and **FreeBSD** (the PC, Forteca). WM: **Sway**. Terminal: **Kitty**. Nothing else is supported.

```text
                    retrocrt
                       │
              canonical semantics
                       │
       ┌───────────────┼───────────────┐
       │               │               │
      Vim           Neovim           Yazi
       │               │               │
       │            oil.nvim           │
       │                               │
       └──────────── Kitty ────────────┘
                       │        (foot: fallback, sway's default $term; Ghostty: optional)
                      tmux              (powerline status line: power.conf)
                       │
                      zsh
                       │
                  Starship              (prompt)
                       │
                     Sway               (HikaruWM: optional)
                       │
       mako · swaylock · swaynag · Waybar Blackwall (FreeBSD only)
```

## SYSTEMS

Both systems run the same adapters and dotfiles, and ship nearly the same versions (sway 1.12, tmux 3.8, Neovim 0.13, foot 1.29, Yazi 26.9, Starship 1.28). Only these differ:

| | Void Linux | FreeBSD |
| --- | --- | --- |
| machine | laptop | PC |
| bar | none: tmux shows battery, time, and date | Waybar, Projekt Blackwall (`dotfiles/waybar`; see WAYBAR) |
| packages | `xbps-install` (glibc or musl) | `pkg` |
| services | runit: `ln -s /etc/sv/<name> /var/service/` | rc: `sysrc <name>_enable=YES`, `service <name> start` |
| Sway default config to copy | `/etc/sway/config` | `/usr/local/etc/sway/config` |
| seat for Sway | `elogind` with `dbus`; `acpid` off, both handle the lid | `seatd` service + user in the `video` group |
| `XDG_RUNTIME_DIR` | set by elogind at login | set automatically since FreeBSD 14.1 |
| lock before sleep | `swayidle … before-sleep 'swaylock -f'` (elogind) | not available: swayidle is built without logind |
| GPU | `mesa-dri` | `drm-kmod` + `kld_list` (`i915kms`, `amdgpu`, `radeonkms`) |
| font: JetBrainsMono Nerd Font Mono | from the Nerd Fonts release into `~/.local/share/fonts` (xbps has it only with every other family) | `nerd-fonts-jetbrainsmono` |
| battery (tmux) | `/sys/class/power_supply/`: every type Battery that is not scope Device (mouse, gamepad); two batteries are one percentage | `sysctl hw.acpi.battery.*`; a PC without an ACPI battery has no such node |
| Vim system clipboard | `vim` has no `+clipboard`: the `wl-copy` fallback; `vim-x11` and `gvim` have it | console `vim`: the same fallback; `vim-gtk3` has it |

```sh
./install.sh --packages      # prints package, service, and git clone lines for this system
```

It prints, it does not run. Oh My Zsh, zsh-autosuggestions, zsh-syntax-highlighting, and oil.nvim come from `git clone` on both systems.

Start Sway from a console login with `dbus-run-session sway`: mako receives notifications over the session bus, and neither system starts one for you.

FreeBSD steps, from the Handbook's Wayland chapter: `sysrc seatd_enable=YES`, `service seatd start`, `pw groupmod video -m <user>`. For the Waybar temperature: `sysrc kld_list+=coretemp` (Intel) or `amdtemp` (AMD).

### Laptop or PC

tmux (both `retrocrt.conf` and `power.conf`) reads one option, in `~/.tmux.conf`, before or after the `source-file` lines:

| `@retrocrt_battery` | Machine | tmux |
| --- | --- | --- |
| `auto` (default) | any | battery shown only if the machine has one |
| `on` | laptop (Void) | always shown; `BAT --` in DIM if none is found |
| `off` | PC (FreeBSD) | never shown, the script is never run |

```tmux
set -g @retrocrt_battery on    # laptop
set -g @retrocrt_battery off   # PC
```

`auto` already does the right thing on both; `on` / `off` pin it. `./install.sh` says which one this machine looks like. The battery is only in tmux: the zsh prompt (Starship) does not show it, and on the laptop there is no bar.

Sway: copy the default config, change its terminal line to `set $term kitty` (the default is `foot`), `include` the retrocrt colors, turn the title bars off with `default_border pixel 2`, and delete (Void) or replace (FreeBSD) its `bar` block (see INSTALL).

## NAME

`retrocrt`

## PURPOSE

Shared CRT visual language for terminal, shell, editors, and terminal applications.

Philosophy: manual control, minimal dependencies, readable files, keyboard-first, TUI-oriented.

## PALETTE

Canonical source of truth: [`palette`](./palette)

| Name | HEX | Role |
| --- | --- | --- |
| BACKGROUND | `#0a0e14` | primary surface |
| BACKGROUND_ALT | `#121820` | panels, cursor line, inactive bars |
| FOREGROUND | `#c8d0d8` | normal text |
| DIM | `#5a6570` | comments, metadata, inactive |
| CYAN | `#00d4c8` | active, navigation, commands, NORMAL |
| AMBER | `#ffb020` | editable, attention, warnings, INSERT, strings |
| MAGENTA | `#e040a0` | selection, constants, types, VISUAL |
| GREEN | `#40c070` | success, functions, additions |
| RED | `#e05050` | error, failure, deletions |
| BLUE | `#4080c0` | numbers, informational |

Dominant identity: dark blue-black + cool gray + cyan + amber. Magenta is controlled. Purple is not the identity.

## DERIVED COLORS

Retained from the original Vim colorscheme:

| Name | HEX | Use |
| --- | --- | --- |
| VISUAL_BG | `#1e3a4c` | Visual, MatchParen |
| DIFF_ADD_BG | `#122018` | DiffAdd |
| DIFF_DELETE_BG | `#201212` | DiffDelete |
| DIFF_CHANGE_BG | `#201a10` | DiffChange |

Bright ANSI (same hues, mixed ~20% toward white):

| ANSI | HEX |
| --- | --- |
| bright-black | `#5a6570` (DIM) |
| bright-red | `#e67373` |
| bright-green | `#66cd8d` |
| bright-yellow | `#ffc04d` |
| bright-blue | `#6699cd` |
| bright-magenta | `#e666b3` |
| bright-cyan | `#33ddd3` |
| bright-white | `#d8e0e8` |

## ANSI MAPPING

| Slot | Color |
| --- | --- |
| black | BACKGROUND |
| red | RED |
| green | GREEN |
| yellow | AMBER |
| blue | BLUE |
| magenta | MAGENTA |
| cyan | CYAN |
| white | FOREGROUND |
| bright-black | DIM |
| bright-* | derived brights above |

## CRT STATUS LANGUAGE

| State | Color |
| --- | --- |
| NORMAL | CYAN |
| INSERT | AMBER |
| VISUAL, SELECT | MAGENTA |
| REPLACE | RED (destructive edit) |
| command line, terminal input, prompts | AMBER (input, like INSERT) |

Applied where a mode indicator exists (Vim/Neovim statusline, Yazi mode, Starship prompt character, tmux). Not forced onto applications without that concept.

tmux mapping:

| tmux | Role |
| --- | --- |
| active window / pane | NORMAL / CYAN |
| command prompt / messages | INSERT / AMBER |
| copy-mode selection | VISUAL / VISUAL_BG |
| pane in copy-mode | MAGENTA |
| activity | AMBER |
| bell | RED |
| battery healthy | GREEN |
| battery low | AMBER |
| battery critical | RED |
| date | BLUE |

tmux power mapping (`adapters/tmux/power.conf`, the default look; see TMUX POWER):

| tmux power | Role |
| --- | --- |
| mode pill NORMAL | NORMAL / CYAN |
| mode pill PREFIX, or a key table entered with `switch-client -T` (shown by name) | INSERT / AMBER |
| mode pill COPY (copy-mode), VIEW (view-mode, choose-tree, clock) | VISUAL / MAGENTA |
| mode pill SYNC (synchronize-panes) | AMBER |
| current window | mode color (focus shows the mode) |
| segments B, Y | VISUAL_BG (raised) |
| segments C, D, W, X; inactive windows | BACKGROUND_ALT |
| bar | BACKGROUND |
| segment Z (date) | BLUE |
| inactive window text | DIM |
| last window | CYAN text |
| activity / silence | AMBER text |
| bell | RED on DIFF_DELETE_BG (as an urgent Sway window) |
| battery (segment C) | GREEN / AMBER / RED |

Vim, Neovim (status lines in `dotfiles/`), and Yazi draw their bars from the same surfaces: mode pill, then `VISUAL_BG`, then `BACKGROUND_ALT` (not in Yazi), bar `BACKGROUND`, with Powerline arrows between them. The outer right pill is CYAN in Vim and Neovim, and the mode color in Yazi. In Yazi the hovered row and the tabs end in an arrow too.

Kitty mapping:

| Kitty | Role |
| --- | --- |
| cursor | NORMAL / CYAN |
| selection | VISUAL_BG |
| active tab | BACKGROUND on CYAN |
| inactive tab | DIM on BACKGROUND_ALT |
| tab bar | BACKGROUND (as tmux power) |
| active / inactive / bell border | CYAN / DIM / RED |
| visual bell | DIFF_DELETE_BG |
| URL | BLUE (as Underlined in Neovim) |
| marks 1 / 2 / 3 | AMBER / CYAN / MAGENTA (as tmux copy-mode match / current / mark) |

Waybar (FreeBSD) has its own palette and state classes; see WAYBAR.

Sway mapping:

| Sway | Role |
| --- | --- |
| focused window | NORMAL / CYAN |
| urgent | RED on DIFF_DELETE_BG |
| focused, on an unfocused output | DIM border |
| unfocused | BACKGROUND_ALT border, DIM text |
| mako normal | CYAN border |
| mako critical | RED |
| swaylock idle/typing ring | CYAN |
| swaylock verifying / caps | AMBER |
| swaylock wrong | RED |
| swaylock cleared | GREEN |
| swaynag error (config errors, default type) | RED border on DIFF_DELETE_BG |
| swaynag warning (exit question) | AMBER border on DIFF_CHANGE_BG |

HikaruWM mapping:

| Hikaru key | Role |
| --- | --- |
| `color-background` | BACKGROUND |
| `color-focused` | NORMAL / CYAN |
| `color-inactive` (view on an unfocused output) | DIM |
| `color-unfocused` (unfocused view, focused output) | BACKGROUND_ALT |
| `color-urgent` (urgent view, and focused view in a non-NORMAL mode) | INSERT / AMBER |
| mako | shared Sway/mako adapter (CYAN border, RED critical) |
| waylock idle / typing | BACKGROUND / CYAN |
| waylock wrong | RED |

## APPLICATION ADAPTERS

| Application | Adapter | Role |
| --- | --- | --- |
| Vim | `adapters/vim/colors/retrocrt.vim` | lightweight editor theme |
| Neovim | `adapters/nvim/` | IDE theme + oil.nvim + diagnostics |
| oil.nvim | groups in the Neovim adapter | in-editor explorer |
| Yazi | `adapters/yazi/theme.toml` | terminal file manager |
| Kitty | `adapters/kitty/retrocrt.conf` | main terminal: ANSI, cursor, selection, tabs, borders |
| Ghostty (optional) | `adapters/ghostty/retrocrt` | terminal ANSI/theme |
| foot | `adapters/foot/retrocrt` | fallback terminal (sway's default `$term`; `include=` file) |
| tmux | `adapters/tmux/retrocrt.conf` | status, panes, copy-mode, battery left, date right |
| tmux power | `adapters/tmux/power.conf` | powerline status line (default look): mode pill, sections, battery left, date right |
| zsh | `adapters/zsh/retrocrt.zsh` | syntax and suggestion colors |
| Starship | `adapters/starship/retrocrt.toml` | zsh prompt: powerline like tmux power, vi-mode character (see STARSHIP) |
| Sway | `adapters/sway/colors` | focused/unfocused/urgent window chrome |
| mako | `adapters/mako/config` | notifications |
| swaylock | `adapters/swaylock/config` | lock screen |
| swaynag | `adapters/swaynag/config` | nagbar: general, `[error]`, `[warning]` |
| HikaruWM (optional) | `adapters/hikaru/hikaru.conf.fragment` | `color-*` window border keys |
| waylock (Hikaru) | `adapters/hikaru/hikaru-lock.args` | lock screen flags |

Vim and Neovim stay distinct. Yazi and oil.nvim stay distinct.

## DOTFILES

Personal configs that use the adapters. Installed only with `./install.sh --dotfiles` (existing files are moved to `*.bak.<timestamp>`).

| File | Installed as |
| --- | --- |
| `dotfiles/vim/vimrc` | `~/.vimrc` |
| `dotfiles/nvim/init.lua` | `~/.config/nvim/init.lua` |
| `dotfiles/nvim/lua/config/`, `lua/plugins/` | `~/.config/nvim/lua/config`, `lua/plugins` |
| `dotfiles/nvim/after/ftplugin/` | `~/.config/nvim/after/ftplugin` |
| `dotfiles/zsh/zshrc` | `~/.zshrc` |
| `dotfiles/waybar/` (FreeBSD only) | `~/.config/waybar/`: `config.jsonc`, `modules/`, `menus/`, `scripts/`, `style.css`, `icons.jsonc` (with a Nerd Font) |

Portable on both systems:

- vimrc creates `~/.vim/undo` (Vim does not). Without `+clipboard`, unnamed yanks go to `wl-copy` under Sway; paste with Ctrl+Shift+V in Kitty. `ttimeoutlen=50`, as in Neovim: otherwise the mode pill lags a second behind Esc.
- The Vim and Neovim status lines are drawn like the tmux power bar: mode pill, file on `VISUAL_BG`, type and encoding on `BACKGROUND_ALT`, position on the right, with Powerline arrows between them. Both show the same labels, in the color the theme gives each mode (`verify.sh` compares them). For flat blocks, set the three separators at the top of the status line section to `''`.
- The cursor in Vim has the shapes Neovim uses: block in NORMAL, bar in INSERT, underline in REPLACE.
- Neovim `clipboard=unnamedplus` uses `wl-copy`/`wl-paste` (`wl-clipboard`).
- zshrc draws the prompt with Starship (`eval "$(starship init zsh)"`, last, after the vi-mode cursor widget so Starship wraps it). Without `starship` it prints what to install and falls back to a plain `~/path ❯` prompt. The battery is in the tmux bar, not in the prompt.
- zshrc takes its syntax and suggestion colors from `adapters/zsh/retrocrt.zsh`. It says what to do when Oh My Zsh or the colors are missing. `~/.local/bin` is added to `PATH` once, also in nested shells.

## TMUX POWER

`adapters/tmux/power.conf` is the powerline status line (the default look; leave its `source-file` line out for the flat bar of `retrocrt.conf`), modeled on [wfxr/tmux-power](https://github.com/wfxr/tmux-power) and rebuilt on this palette. It replaces only the status line; panes, messages, and copy-mode stay with `retrocrt.conf`.

```text
+------+---+---+---+-------- windows --------+---+---+---+---+
| MODE | B | C | D |  1:zsh   2:nvim  3:yazi  | W | X | Y | Z |
+------+---+---+---+-------------------------+---+---+---+---+
```

| | tmux-power | retrocrt power |
| --- | --- | --- |
| colors | 9 themes or any hex, gradient `g0`–`g4` | this palette only; no theme option |
| accent | one theme color | mode color: NORMAL CYAN, PREFIX AMBER, COPY MAGENTA, SYNC AMBER |
| prefix / copy indicator | tmux-prefix-highlight plugin | built-in mode pill (section A) |
| implementation | bash script via `run-shell` / TPM | static tmux formats, `source-file`, no script |
| options | set before loading | set before or after (read when the bar is drawn) |
| defaults | `user@host`, session; time, date | mode, session, battery; time, date |

Sections are tmux formats (`#S`, `#h`, `%H:%M`, `#(cmd)`); `''` hides one and the arrows close over it, and so does a section that renders empty (the battery on a PC, a `#(cmd)` with no output). A thin separator divides two shown segments on the same surface (C|D, W|X).

| Option | Default | Surface |
| --- | --- | --- |
| `@retrocrt_power_mode` | NORMAL / PREFIX / table name / COPY / VIEW / SYNC | mode color |
| `@retrocrt_battery` | `auto` (laptop `on`, PC `off`; see SYSTEMS) | |
| `@retrocrt_power_left_b` | `#S` | VISUAL_BG |
| `@retrocrt_power_left_c` | battery script, per `@retrocrt_battery` | BACKGROUND_ALT |
| `@retrocrt_power_left_d` | `''` | BACKGROUND_ALT |
| `@retrocrt_power_right_w` | `''` | BACKGROUND_ALT |
| `@retrocrt_power_right_x` | `''` | BACKGROUND_ALT |
| `@retrocrt_power_right_y` | `%H:%M` | VISUAL_BG |
| `@retrocrt_power_right_z` | `%Y-%m-%d` | BLUE |
| `@retrocrt_power_window` | `#I:#W#F` | window text |
| `@retrocrt_power_sep_right` / `_left` | U+E0B0 / U+E0B2; none without UTF-8 | |
| `@retrocrt_power_sep_right_thin` / `_left_thin` | U+E0B1 / U+E0B3; `\|` without UTF-8 | |

```tmux
# ~/.tmux.conf
source-file ~/.config/retrocrt/adapters/tmux/retrocrt.conf
source-file ~/.config/retrocrt/adapters/tmux/power.conf
set -g @retrocrt_power_left_d  '#{USER}@#h'       # host on the left, after the battery
set -g @retrocrt_power_right_x '#{pane_current_command}'
set -g @retrocrt_power_sep_right '' # flat blocks, no Nerd Font needed
set -g @retrocrt_power_sep_left  ''
```

Notes:

- A key table entered from the command line (`tmux switch-client -T name`) shows at the next redraw; from a key binding (`bind -n M-r switch-client -T resize`) it shows at once.
- TPM plugins that rewrite tokens such as `#{battery_percentage}` inside `status-left`/`status-right` do not see the tokens in the sections. Put the plugin's `#(script)` in the section instead.
- After `tmux source ~/.tmux.conf`, a section removed from your config keeps its last value until the server restarts (`set -o` keeps set values). Set it to `''` to hide it.
- A client that tmux does not see as UTF-8 gets flat blocks and `|` instead of `_` for every glyph. tmux decides from `LC_ALL` / `LC_CTYPE` / `LANG`, not from the terminal; `retrocrt.conf` also declares Kitty as UTF-8 (`terminal-features xterm-kitty:utf8`, read by tmux 3.8+, which both systems ship).

Flat bar instead of the powerline one? Check in tmux:

```sh
tmux show -gv @retrocrt_power_mode >/dev/null 2>&1 && echo power || echo flat
tmux display -p 'utf8=#{client_utf8} term=#{client_termname} tmux=#{version}'
```

| You see | Cause | Fix |
| --- | --- | --- |
| `flat` | `power.conf` is not sourced | add its `source-file` line after `retrocrt.conf`, then `tmux source ~/.tmux.conf` |
| `power`, `utf8=0` | tmux sees no UTF-8 | in Kitty: detach and attach again (features apply on attach); elsewhere: a UTF-8 `LANG` (Void: `/etc/locale.conf`) or `tmux -u` |
| `power`, `utf8=1`, boxes instead of arrows | no font has U+E0B0 (Kitty has it built in) | install the font package from `./install.sh --packages` |

## WAYBAR

FreeBSD only (Forteca, FreeBSD 15, sway); the Void laptop runs Sway without a bar. It is the everyday bar and the status display of Projekt Blackwall. Everything is a dotfile under `dotfiles/waybar/`, installed by `./install.sh --dotfiles` on FreeBSD (`RETROCRT_SYSTEM=freebsd` forces it elsewhere). The full guide (commands, file by file, test plan, checklist) is `dotfiles/waybar/README.md`.

```text
[ICE ZIELONY][BW][1 2 3][resize]        12:05        [em0 · wg][VPN --][ZFS][CPU 4%][MEM 31%][TMP 45°C][VOL 75%][pl][idle]
```

| Path | What |
| --- | --- |
| `config.jsonc` | bar, module order, `include` of the files below (Waybar 0.16 from ports: `include` since 0.9.8, `menu` since 0.10.4) |
| `icons.jsonc` | Nerd Font formats, included first; installed only when `fc-list` finds a Nerd Font, else text labels |
| `modules/{ice,sway,net,system}.jsonc` | module settings |
| `menus/{ice,blackwall}.xml` | right-click menus (GtkBuilder): ICE only raises protection; Blackwall: Slide |
| `style.css` | Blackwall palette, state classes `off zielony zolty czerwony czarny armed` |
| `scripts/` | POSIX sh modules and actions; no root (except Slide), no network, no `pgrep` |
| `iced-bar/` | `iced-bar` in C11: kqueue, Capsicum, `make test` |

| Module | Source on FreeBSD | Note |
| --- | --- | --- |
| `custom/ice` | `/var/run/iced/level`, `countdown` via `iced-bar` (kqueue) or `scripts/iced-bar.sh` (polls 5 s) | untrusted content: validated, JSON- and markup-escaped |
| `custom/blackwall` | `/var/run/jack/session` (existence only) | `BEYOND THE WALL`; Slide: `sudo -n jack slide`, then `swaylock -f` |
| `custom/link` | `ifconfig` (Ethernet, `wgmgmt`) | no `network` module: the port is built without libnl |
| `custom/vpn` | `vpnmgr-bar` (to be written; format in `scripts/vpn`) | `vpnmgr` itself is never called |
| `custom/zfs` | `zpool status -x`, every 60 s | no root |
| `custom/audio` | OSS `mixer(8)` | no PulseAudio, PipeWire, or sndiod |
| `custom/temp` | `sysctl dev.cpu.0.temperature` (`coretemp`/`amdtemp` in `kld_list`) or `hw.acpi.thermal` | Waybar's own `temperature` stops the bar when neither exists |
| `cpu`, `memory`, `clock`, `sway/*`, `idle_inhibitor` | built in (BSD code, sway IPC) | clock tooltip: UTC and ISO date |

Sway starts it. Keep the block on three lines: sway takes a line that ends in `}` as the end of a block and rejects a one-line version together with the whole config.

```text
bar {
    swaybar_command waybar
}
```

`pkill -USR2 -x waybar` reloads config and style without logging out.

## STARSHIP

`adapters/starship/retrocrt.toml` is the zsh prompt on both systems, installed as `~/.config/starship.toml`. Oh My Zsh is only there for its plugins (`ZSH_THEME=""`). The layout follows tmux power: blocks with arrows on the first line, the command on the second.

```text
[ OS user@host ]> ~/path >  > git main !1 +1 >          < py 3.13 < 4s < x 127
>
```

| Block | Role | Shown |
| --- | --- | --- |
| pill: OS icon (Void, FreeBSD) | BACKGROUND on CYAN | always |
| `user@host` in the pill | BACKGROUND on CYAN; root on RED | over SSH, or as root |
| directory | FOREGROUND on VISUAL_BG (read-only lock AMBER) | always; 3 levels, cut at the repo root |
| git | branch CYAN, changes AMBER, staged GREEN, deleted and conflicts RED, rebase/merge state AMBER, on BACKGROUND_ALT | in a repository |
| languages | BLUE on BACKGROUND_ALT (C, C++, Python, Node, Rust, Go, Lua) | when the directory is a project |
| duration | AMBER on VISUAL_BG | after a command longer than 2 s |
| exit code | BACKGROUND on RED, with the signal name (`130 INT`) | after a failed command |
| character `❯` / `❮` | INSERT AMBER, NORMAL CYAN, error RED | always |

A block with nothing to show disappears with its arrows (Starship conditional groups). zsh reports only insert and command mode to Starship, so VISUAL and REPLACE colors apply in fish only. Glyphs are written as TOML `\u` escapes; the file is ASCII. The OS icon is set for Void and FreeBSD. It is centered in the pill only if the font draws it one cell wide, as JetBrainsMono Nerd Font Mono does; the symbols-only fonts, also the one built into Kitty, draw it 1.6 cells wide.

## RULES

How a new application should consume retrocrt:

1. Identify semantic UI roles (background, text, active, warning, error, selection).
2. Map those roles to this palette. Do not invent hues.
3. Add a small adapter under `adapters/`.
4. Check contrast on BACKGROUND.
5. Document any deviation in this file.

Do not download a random marketplace theme.

If the application cannot use the full palette, map the closest roles and note the gap.

Known deviation: foot, like Ghostty, has a single background; `BACKGROUND_ALT` is unused and selection uses `VISUAL_BG`. The section is `[colors-dark]`: foot 1.28 removed the old `[colors]` and ignores a theme that still uses it.

Known deviation: swaynag merges its own type colors over the general part of its config, so the adapter repeats every color in `[error]` and `[warning]`.

Known deviation: Ghostty (optional) has a single background. `BACKGROUND_ALT` is not assigned to an ANSI slot. Selection uses `VISUAL_BG`.

Known deviation: Hikaru has one `color-urgent` key for both urgent views and non-NORMAL modes (resize), so it is AMBER, not RED as in Sway. Hikaru draws no bar or titlebar and `color-*` accepts only `#rrggbb`. A personal `~/.config/mako/config` replaces Hikaru's shipped mako layout entirely; the retrocrt mako adapter is colors only, so re-add font/size/anchor keys if needed. waylock has no config file, so its flags live in `hikaru-lock`; the adapter documents them but `install.sh` does not edit that script.

Known deviation: tmux power, and the Vim, Neovim, and Yazi bars, use `VISUAL_BG` as the raised segment surface (B, Y) as well as for selection; the palette has no other mid-tone between `BACKGROUND_ALT` and the accents. The bar itself is `BACKGROUND`, not `BACKGROUND_ALT` as in the flat `retrocrt.conf`. `GREEN` reaches it only through the battery. Separators are Powerline glyphs (Kitty and foot draw them themselves, other terminals need a Nerd Font); set them to `''` for flat blocks.

Known deviation: Sway window classes have no selection chrome. `MAGENTA` is unused there. wofi / fuzzel are not Sway's own programs; add them later as separate adapters.

Known deviation: the FreeBSD Waybar is part of Projekt Blackwall and uses that project's palette (`#0c0f13` background … ICE accent `#4fd6e0`), not the retrocrt hexes; `verify.sh` checks it holds exactly those ten colors. There is no retrocrt Waybar adapter.

## ANTI-DRIFT

- Change HEX in `palette` first, then adapters.
- Run `./verify.sh` after palette edits.
- Do not introduce synthwave / vaporwave / RGB gaming palettes.
- Do not recolor every file type just because a UI allows it.
- Do not replace `pack/retro` or any hand-managed Neovim packs with Lazy/Packer/vim-plug.
- Do not put fonts, padding, opacity, tmux keybinds, or Sway keybinds into adapters. (The Starship theme and tmux power are layouts by nature; they stay in their own files.)

## INSTALL

From this repository on the workstation:

```sh
./install.sh --packages      # print the package, service, and git clone lines; run them yourself
./install.sh                 # adapters only; --dry-run shows actions
./install.sh --dotfiles      # adapters + dotfiles/ (vimrc, zshrc, Neovim config; Waybar on FreeBSD)
./install.sh --hikaru-conf   # optional HikaruWM: set color-* in ~/.config/hikaru/hikaru.conf
```

POSIX sh with base utilities, the same on Void Linux and FreeBSD. No package installs. `--copy` instead of links also works after `--link`. Program configs follow `XDG_CONFIG_HOME`; `~/.config/retrocrt` stays there, because the tmux, zsh, and sway lines name it.

Checked with the program versions both systems ship, but not yet run on Void or FreeBSD themselves; package names, services, and paths come from the Void package templates and documentation, the FreeBSD ports tree, the Handbook, and `acpiio.h`.

Then add, if missing:

```text
# ~/.config/kitty/kitty.conf — main terminal on both systems
include themes/retrocrt.conf
font_family JetBrainsMono Nerd Font Mono
# colors, instead of the include: kitty +kitten themes, then retrocrt under User
```

```text
# ~/.config/sway/config — main WM; copy the default config first
# (Void /etc/sway/config, FreeBSD /usr/local/etc/sway/config)
set $term kitty
include ~/.config/retrocrt/adapters/sway/colors
default_border pixel 2
default_floating_border pixel 2
```

The two border lines replace the title bars with a thin border. Windows that are already open keep theirs until you reopen them or run `swaymsg '[all] border pixel 2'`.

The default config ends with a `bar { }` block. On the Void laptop delete it. On FreeBSD replace it with Waybar, on three lines:

```text
bar {
    swaybar_command waybar
}
```

```tmux
# ~/.tmux.conf — the same on Void Linux and FreeBSD
# set -g @retrocrt_battery on    # laptop; off on a PC; default auto
source-file ~/.config/retrocrt/adapters/tmux/retrocrt.conf
# powerline status line, after retrocrt.conf (leave out for the flat bar):
source-file ~/.config/retrocrt/adapters/tmux/power.conf
```

Without `--dotfiles`, also:

```vim
" ~/.vimrc
colorscheme retrocrt
```

```lua
-- ~/.config/nvim/init.lua
vim.cmd.colorscheme("retrocrt")
```

```zsh
# ~/.zshrc — after Oh My Zsh and zsh-syntax-highlighting (last plugin)
source ~/.config/retrocrt/adapters/zsh/retrocrt.zsh
eval "$(starship init zsh)"   # last line; theme: ~/.config/starship.toml
```

mako, swaylock, and swaynag load `~/.config/<app>/config` after `./install.sh`. mako needs a session bus: start Sway with `dbus-run-session sway`.

Required zsh order:

```text
plugins (including autosuggestions, vi-mode)
    ↓
source Oh My Zsh             ZSH_THEME="" (no theme)
    ↓
zsh-syntax-highlighting     LAST among plugins
    ↓
source retrocrt.zsh         color overlay
    ↓
zle-keymap-select widget    vi-mode cursor shape
    ↓
starship init zsh           LAST; wraps the widget, redraws the vi-mode character
```

`install.sh` does not touch fonts, `kitty.conf` (padding, opacity), `~/.tmux.conf` (prefix, keybinds, plugins), the Sway config (keybinds, outputs, input, gaps, wallpaper), or `pack/retro`.

## VALIDATE

```sh
./verify.sh
```

It needs only `sh` and `vim`; every other program is tested when it is installed (`SKIP` otherwise). It covers:

- palette and adapters: no color outside `palette`, in Vim and Neovim in every highlight group; themes are loaded by the programs themselves (`foot --check-config`, `kitty`, `starship`, `sway --validate`, `tmux`);
- `install.sh` in a throwaway `HOME` for Void and FreeBSD: links, copies, backups, dry run, `XDG_CONFIG_HOME`;
- the dotfiles from that `HOME`: status lines and mode colors, the `wl-copy` fallback, zshrc with and without Starship;
- the battery script against a fake Void sysfs and a fake FreeBSD `sysctl`, as a laptop and as a PC;
- the Waybar scripts against fake FreeBSD tools, sealed from the real ones. `VERIFY_SLOW=1` adds the `iced-bar` test suites (always on FreeBSD).

Manual checks:

```text
vim  -c 'colorscheme retrocrt'
nvim -c 'colorscheme retrocrt'
yazi
# Kitty: include themes/retrocrt.conf; cursor CYAN, active tab CYAN, selection VISUAL_BG
# zsh: open a prompt, try vi-mode, a valid command, a typo, a suggestion
# tmux: battery left (laptop), none (PC), date right; copy-mode MAGENTA
# tmux power: pill CYAN NORMAL; prefix AMBER PREFIX; copy-mode MAGENTA COPY; arrows close over empty sections
# sway: set $term kitty; include adapters/sway/colors; reload; $mod+Shift+e shows swaynag in AMBER
# mako: makoctl reload; notify-send test
# waybar (FreeBSD): see dotfiles/waybar/README.md (tests for every ICE state)
# swaylock / swaynag: configs in ~/.config/
# clipboard: yank in vim / nvim, paste in Kitty with Ctrl+Shift+V
```
