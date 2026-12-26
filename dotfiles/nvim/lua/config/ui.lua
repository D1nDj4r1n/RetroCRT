-- statusline CRT (wersja mostowa); motyw ładuje init.lua
-- Kolory i mapa trybów pochodzą z adaptera, tu są tylko etykiety i układ.

local crt = require("retrocrt")
local p = crt.palette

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
end

-- :colorscheme czyści grupy, więc ustawiamy je przy starcie i po każdej zmianie motywu
local function highlights()
  mode_pill(vim.fn.mode())
  vim.api.nvim_set_hl(0, "RetroSep", { fg = p.CYAN, bg = p.BACKGROUND_ALT })
  vim.api.nvim_set_hl(0, "RetroInfo", { fg = p.FOREGROUND, bg = p.BACKGROUND_ALT })
  vim.api.nvim_set_hl(0, "RetroDim", { fg = p.DIM, bg = p.BACKGROUND_ALT })
  vim.api.nvim_set_hl(0, "RetroRight", { fg = p.BACKGROUND, bg = p.CYAN, bold = true })
end
highlights()

-- statusline woła funkcję globalną (najprostszy pewny sposób)
function _G.RetroNvimMode()
  local m = vim.fn.mode()
  mode_pill(m)
  return " " .. (labels[m] or m) .. " "
end

vim.opt.statusline = table.concat({
  "%#RetroMode#%{v:lua.RetroNvimMode()}",
  "%#RetroSep# │ ",
  "%#RetroInfo#%f",
  "%#RetroDim# %m%r",
  "%#RetroSep# │ ",
  "%#RetroDim#%y",
  "%#RetroSep# │ ",
  "%#RetroDim#%{&fileencoding!=''?&fileencoding:&encoding}",
  "%=",
  "%#RetroSep# │ ",
  "%#RetroInfo#%p%% %l:%c ",
  "%#RetroRight# NVIM ",
})

local group = vim.api.nvim_create_augroup("RetroStatus", { clear = true })
vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = highlights })
vim.api.nvim_create_autocmd({ "ModeChanged", "VimEnter", "ColorScheme" }, {
  group = group,
  callback = function()
    vim.cmd("redrawstatus")
  end,
})
