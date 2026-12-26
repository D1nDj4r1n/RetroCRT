-- Run by verify.sh with dotfiles/nvim loaded; the exit code names the failed check.
local function fail(code, message)
  io.stderr:write(message .. "\n")
  os.exit(code)
end
local function hl(group)
  return vim.api.nvim_get_hl(0, { name = group, link = false })
end
local function bg(group)
  return hl(group).bg
end

if vim.g.colors_name ~= "retrocrt" then
  fail(2, "colorscheme is not retrocrt")
end
-- :colorscheme clears every group; the bar has to come back.
vim.cmd("colorscheme retrocrt")
for _, group in ipairs({ "RetroMode", "RetroFile", "RetroInfo", "RetroRight" }) do
  if not bg(group) then
    fail(3, group .. " is gone after :colorscheme")
  end
end

-- As in tmux power, an arrow takes the color of the segment it closes, on the
-- surface of the next one; the bar itself is BACKGROUND.
for sep, join in pairs({
  RetroFileSep = { bg("RetroFile"), bg("RetroInfo") },
  RetroInfoSep = { bg("RetroInfo"), 0x0a0e14 },
  RetroPosSep = { bg("RetroFile"), 0x0a0e14 },
  RetroRightSep = { bg("RetroRight"), bg("RetroFile") },
}) do
  if join[1] == join[2] or hl(sep).fg ~= join[1] or hl(sep).bg ~= join[2] then
    fail(6, "arrow " .. sep .. " does not join its segments")
  end
end

-- The pill as drawn: a space on both sides of the label, then the arrow.
local drawn = vim.api.nvim_eval_statusline(vim.o.statusline, {}).str
if not vim.startswith(drawn, " NORMAL " .. vim.fn.nr2char(0xe0b0)) then
  fail(7, 'status line starts with "' .. drawn:sub(1, 12) .. '"')
end

-- In every mode the pill has the color the theme gives StatusLine.
local seen = {}
vim.api.nvim_create_autocmd("ModeChanged", {
  callback = function()
    local label = vim.trim(RetroNvimMode())
    seen[label] = { bg("RetroMode"), bg("StatusLine"), hl("RetroModeSep").fg }
  end,
})
local esc = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
local cr = vim.api.nvim_replace_termcodes("<CR>", true, false, true)
vim.cmd("enew!")
for _, keys in ipairs({ "iabc" .. esc, "vl" .. esc, "gh" .. esc, "0Rx" .. esc, ":let g:verify_cmd = 1" .. cr }) do
  vim.api.nvim_feedkeys(keys, "nx", false)
end
for _, label in ipairs({ "NORMAL", "INSERT", "VISUAL", "SELECT", "REPLACE", "CMD" }) do
  if not seen[label] then
    fail(4, "mode not seen: " .. label)
  end
  if seen[label][1] ~= seen[label][3] then
    fail(6, label .. ": the arrow is not in the color of the pill")
  end
  if seen[label][1] ~= seen[label][2] then
    fail(5, string.format("%s: pill #%06x, theme #%06x", label, seen[label][1], seen[label][2]))
  end
end
vim.cmd("qa!")
