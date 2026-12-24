-- This file needs to have same structure as nvconfig.lua
-- https://github.com/NvChad/ui/blob/v3.0/lua/nvconfig.lua
-- Please read that file to know all available options :(

---@type ChadrcConfig
local M = {}

M.base46 = {
  theme = "embark",
  integrations = { "grug_far" },
}

M.ui = {
  statusline = {
    theme = "vscode_colored",
  },
  tabufline = {
    enabled = not vim.g.minimal,
    lazyload = false,
  },
}

M.nvdash = {
  load_on_startup = not vim.g.minimal,
  buttons = {
    { txt = "󰾩  Restore Session", keys = "r", cmd = ":lua Session.Load()" },
    { txt = "  Find File", keys = "f", cmd = ":lua Telescope.SearchNode()" },
    { txt = "  Recent Files", keys = "o", cmd = "Telescope oldfiles only_cwd=true" },
    { txt = "󰈭  Find Word", keys = "g", cmd = ":lua Telescope.Grep()" },
    { txt = "󱥚  Themes", keys = "t", cmd = ":lua NvChad.Themes()" },
    { txt = "  Mappings", keys = "m", cmd = "Telescope keymaps" },
    { txt = "─", hl = "NvDashFooter", no_gap = true, rep = true },
    {
      txt = function()
        local stats = require("lazy").stats()
        local ms = math.floor(stats.startuptime) .. " ms"
        return "  Loaded " .. stats.loaded .. "/" .. stats.count .. " plugins in " .. ms
      end,
      hl = "NvDashFooter",
      no_gap = true,
    },
    { txt = "─", hl = "NvDashFooter", no_gap = true, rep = true },
  },
}

if vim.fn.argc() > 0 then table.remove(M.nvdash.buttons, 1) end

M.term = {
  sizes = { sp = 0.5, vsp = 0.5, ["bo sp"] = 0.35, ["bo vsp"] = 0.35 },
}

M.cheatsheet = {
  theme = "simple",
}

-- NvChad cannot map the tombi LSP to its Mason package, so MasonInstallAll skips it
M.mason = {
  pkgs = { "tombi" },
}

return M
