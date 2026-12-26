-- statusline CRT (wersja mostowa); motyw ładuje init.lua
-- Kolory i mapa trybów pochodzą z adaptera, tu są tylko etykiety i układ.

local crt = require("retrocrt")
local p = crt.palette

-- Układ jak w pasku tmux (adapters/tmux/power.conf): tryb, plik na VISUAL_BG, typ
-- i kodowanie na BACKGROUND_ALT, z prawej pozycja. Strzałki to znaki Powerline
-- (Kitty i foot rysują je same); dla płaskich bloków ustaw wszystkie na "".
local right = vim.fn.nr2char(0xe0b0)
local thin = vim.fn.nr2char(0xe0b1)
local left = vim.fn.nr2char(0xe0b2)

local labels = {
  n = "NORMAL",
  i = "INSERT",
  v = "VISUAL",
  V = "VISUAL",
  ["\22"] = "VISUAL",
  s = "SELECT",
  S = "SELECT",
  ["\19"] = "SELECT",
  R = "REPLACE",
  c = "CMD",
  t = "TERMINAL",
  r = "PROMPT",
  ["!"] = "SHELL",
}

local function mode_pill(mode)
  vim.api.nvim_set_hl(0, "RetroMode", { fg = p.BACKGROUND, bg = crt.mode_color(mode), bold = true })
  vim.api.nvim_set_hl(0, "RetroModeSep", { fg = crt.mode_color(mode), bg = p.VISUAL_BG })
end

-- :colorscheme czyści grupy, więc ustawiamy je przy starcie i po każdej zmianie motywu
local function highlights()
  mode_pill(vim.fn.mode())
  vim.api.nvim_set_hl(0, "RetroFile", { fg = p.FOREGROUND, bg = p.VISUAL_BG })
  vim.api.nvim_set_hl(0, "RetroFileSep", { fg = p.VISUAL_BG, bg = p.BACKGROUND_ALT })
  vim.api.nvim_set_hl(0, "RetroInfo", { fg = p.DIM, bg = p.BACKGROUND_ALT })
  vim.api.nvim_set_hl(0, "RetroInfoSep", { fg = p.BACKGROUND_ALT, bg = p.BACKGROUND })
  vim.api.nvim_set_hl(0, "RetroPosSep", { fg = p.VISUAL_BG, bg = p.BACKGROUND })
  vim.api.nvim_set_hl(0, "RetroRightSep", { fg = p.CYAN, bg = p.VISUAL_BG })
  vim.api.nvim_set_hl(0, "RetroRight", { fg = p.BACKGROUND, bg = p.CYAN, bold = true })
end
highlights()

-- statusline woła funkcję globalną (najprostszy pewny sposób)
function _G.RetroNvimMode()
  local m = vim.fn.mode()
  mode_pill(m)
  return labels[m] or m
end

-- odstępy stoją poza %{}, bo Neovim obcina spację na początku wyniku
vim.opt.statusline = table.concat({
  "%#RetroMode# %{v:lua.RetroNvimMode()} %#RetroModeSep#" .. right,
  "%#RetroFile# %<%f%( %m%r%) %#RetroFileSep#" .. right,
  "%#RetroInfo#%( %y " .. thin .. "%)",
  " %{&fileencoding!=''?&fileencoding:&encoding} %#RetroInfoSep#" .. right,
  "%=",
  "%#RetroPosSep#" .. left .. "%#RetroFile# %p%% %l:%c ",
  "%#RetroRightSep#" .. left .. "%#RetroRight# NVIM ",
})

local group = vim.api.nvim_create_augroup("RetroStatus", { clear = true })
vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = highlights })
vim.api.nvim_create_autocmd({ "ModeChanged", "VimEnter", "ColorScheme" }, {
  group = group,
  callback = function()
    vim.cmd("redrawstatus")
  end,
})
