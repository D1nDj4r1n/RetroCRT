-- Run by verify.sh after :colorscheme retrocrt; the exit code names the failed check.
local function fail(code, message)
  io.stderr:write(message .. "\n")
  os.exit(code)
end

local function must(group, key, want, code)
  local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
  if hl[key] ~= want then
    fail(code, string.format("%s.%s got %s want #%06x", group, key, hl[key] and string.format("#%06x", hl[key]) or "nil", want))
  end
end

if vim.g.colors_name ~= "retrocrt" then
  os.exit(2)
end

must("Normal", "bg", 0x0a0e14, 3)
must("OilDir", "fg", 0x00d4c8, 4)
must("DiagnosticError", "fg", 0xe05050, 5)
must("Search", "bg", 0xffb020, 6)
must("PmenuSel", "bg", 0x00d4c8, 7)
must("String", "fg", 0xffb020, 8)
must("Comment", "fg", 0x5a6570, 9)
-- Treesitter roles as in Vim's syntax groups (capture names of Neovim >= 0.10)
must("@keyword.import", "fg", 0xe040a0, 10)
must("@keyword.exception", "fg", 0xe05050, 11)
must("@variable.member", "fg", 0x00d4c8, 12)

-- No group, Neovim's own defaults included, may use a color outside the palette.
-- Skipped: Neovim's internal debugging groups.
local palette = {}
for line in io.lines(vim.env.RETROCRT_PALETTE) do
  local hex = line:match("^[A-Z_]+=#(%x%x%x%x%x%x)$")
  if hex then
    palette[tonumber(hex, 16)] = true
  end
end
local off = {}
for name, def in pairs(vim.api.nvim_get_hl(0, {})) do
  if not name:match("^Nvim") and not name:match("^RedrawDebug") then
    for _, key in ipairs({ "fg", "bg", "sp" }) do
      if def[key] and not palette[def[key]] then
        off[#off + 1] = string.format("%s %s=#%06x", name, key, def[key])
      end
    end
  end
end
if #off > 0 then
  table.sort(off)
  fail(13, "outside the palette: " .. table.concat(off, ", "))
end

vim.cmd("qa")
