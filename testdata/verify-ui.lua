-- Run by verify.sh with dotfiles/nvim loaded; the exit code names the failed check.
local function fail(code, message)
  io.stderr:write(message .. "\n")
  os.exit(code)
end
local function bg(group)
  return vim.api.nvim_get_hl(0, { name = group, link = false }).bg
end

if vim.g.colors_name ~= "retrocrt" then
  fail(2, "colorscheme is not retrocrt")
end
-- :colorscheme clears every group; the bar has to come back.
vim.cmd("colorscheme retrocrt")
for _, group in ipairs({ "RetroMode", "RetroSep", "RetroInfo", "RetroDim", "RetroRight" }) do
  if not bg(group) then
    fail(3, group .. " is gone after :colorscheme")
  end
end

-- In every mode the pill has the color the theme gives StatusLine.
local seen = {}
vim.api.nvim_create_autocmd("ModeChanged", {
  callback = function()
    local label = vim.trim(RetroNvimMode())
    seen[label] = { bg("RetroMode"), bg("StatusLine") }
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
  if seen[label][1] ~= seen[label][2] then
    fail(5, string.format("%s: pill #%06x, theme #%06x", label, seen[label][1], seen[label][2]))
  end
end
vim.cmd("qa!")
