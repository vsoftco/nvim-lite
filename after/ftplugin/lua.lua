-- Match indentation settings in .stylua.toml
vim.bo.tabstop = 3

-- Restore buffer-local options on filetype change
local undo = vim.b.undo_ftplugin
vim.b.undo_ftplugin = (undo and undo ~= "" and undo .. " | " or "")
   .. "setlocal tabstop<"
