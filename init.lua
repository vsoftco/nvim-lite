-------------------------------------------------------------------------------
-- Enable byte-code caching
-------------------------------------------------------------------------------
if vim.loader then
   vim.loader.enable()
end

-------------------------------------------------------------------------------
-- Plugins (vim.pack)
-------------------------------------------------------------------------------
local plugins = {
   -- Core
   { src = "https://github.com/saghen/blink.cmp", version = "v1" }, -- auto completion
   "https://github.com/ibhagwan/fzf-lua", -- fuzzy finding, requires fzf
   "https://github.com/nvim-lualine/lualine.nvim", -- status line
   "https://github.com/christoomey/vim-tmux-navigator", -- seamless navigation between Neovim and tmux panes
   "https://github.com/folke/which-key.nvim", -- keymap helper (shows available mappings in a popup)

   -- Colour schemes
   "https://github.com/rebelot/kanagawa.nvim", -- colour scheme

   -- LSP
   "https://github.com/mason-org/mason.nvim", -- installs formatters and linters, requires Node.js
   "https://github.com/mason-org/mason-lspconfig.nvim", -- installs and enables language servers
   "https://github.com/neovim/nvim-lspconfig", -- auto-configures language servers

   -- Formatting and linting
   "https://github.com/stevearc/conform.nvim", -- formatter
   "https://github.com/mfussenegger/nvim-lint", -- linter

   -- Misc.
   "https://github.com/lewis6991/gitsigns.nvim", -- inline git integration: hunks, blame, and gutter signs
   "https://github.com/hedyhli/outline.nvim", -- symbol outline (code structure / LSP-based)
   "https://github.com/windwp/nvim-autopairs", -- auto-closes and manages paired characters

   -- Enhances Neovim config development (Lua LSP, Neovim types, etc.)
   -- "https://github.com/folke/lazydev.nvim",
}

-------------------------------------------------------------------------------
-- Options
-------------------------------------------------------------------------------
vim.o.background = "dark"
vim.o.cursorline = true
vim.o.cursorlineopt = "both"
vim.o.exrc = true
vim.o.foldlevel = 99
vim.o.foldlevelstart = 99
vim.o.foldnestmax = 10
vim.o.hlsearch = true
vim.o.inccommand = "split"
-- special characters (eol = "⏎", space = "␣", etc.)
vim.o.listchars = "tab:>-,trail:⋅,nbsp:~,extends:>,precedes:<"
vim.o.list = true
vim.o.number = true
vim.o.relativenumber = true
vim.o.scrolloff = 8
vim.o.signcolumn = "yes:1"
vim.o.spell = true
vim.o.spelllang = "en_ca"
vim.o.splitbelow = true
vim.o.splitright = true
vim.o.termguicolors = true
vim.o.undofile = true
vim.o.updatetime = 250
vim.o.virtualedit = "block"
vim.o.winborder = "rounded"

vim.o.expandtab = true
vim.o.tabstop = 4
vim.o.shiftwidth = 0 -- follow tabstop
vim.o.softtabstop = -1 -- follow shiftwidth

vim.o.foldmethod = "expr"
vim.o.foldexpr = "v:lua.vim.treesitter.foldexpr()"

if vim.fn.executable("rg") == 1 then
   vim.o.grepprg = "rg --vimgrep --smart-case --hidden"
   vim.o.grepformat = "%f:%l:%c:%m"
end

vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

vim.diagnostic.config({
   virtual_text = {
      current_line = true,
   },
})

-------------------------------------------------------------------------------
-- vim.pack install/update hooks
-- https://neovim.io/doc/user/pack/#vim.pack-events
-------------------------------------------------------------------------------
---@type table<string, fun(ev: vim.api.keyset.create_autocmd.callback_args)>
local hooks = {
   ["blink.cmp"] = function(ev)
      -- Check if cargo is available
      if vim.fn.executable("cargo") ~= 1 then
         vim.notify(
            "[blink.cmp] cargo not found -> Lua fallback (no native fuzzy matching)",
            vim.log.levels.INFO,
            { title = "blink.cmp" }
         )
         return
      end
      vim.notify(
         "[blink.cmp] Compiling Rust binary...",
         vim.log.levels.INFO,
         { title = "blink.cmp" }
      )
      -- Run the build command inside the plugin directory
      vim.system(
         { "cargo", "build", "--release" },
         { cwd = ev.data.path },
         function(obj)
            -- Callback runs off the main thread → schedule back to UI
            vim.schedule(function()
               if obj.code == 0 then
                  vim.notify(
                     "[blink.cmp] Build complete",
                     vim.log.levels.INFO,
                     { title = "blink.cmp" }
                  )
               else
                  vim.notify(
                     ("[blink.cmp] Build failed:\n%s"):format(
                        obj.stderr or "No error output"
                     ),
                     vim.log.levels.ERROR,
                     { title = "blink.cmp" }
                  )
               end
            end)
         end
      )
   end,
   -- Example: Add more hooks easily
   -- ["fzf-lua"] = function(ev) ... end,
}

---@param ev vim.api.keyset.create_autocmd.callback_args
local function run_pack_hooks(ev)
   local data = ev.data
   if not data then
      return
   end
   -- Only care about install/update
   local kind = data.kind
   if kind ~= "install" and kind ~= "update" then
      return
   end
   -- Safe access (no deep chaining)
   local spec = data.spec
   if not spec or not spec.name then
      return
   end
   local hook = hooks[spec.name]
   if hook then
      hook(ev)
   end
end

-- If hooks need to run on install, run this before `vim.pack.add()`
-- To act on install from lockfile, run before very first `vim.pack.add()`
local pack_grp = vim.api.nvim_create_augroup("PackHooks", { clear = true })
vim.api.nvim_create_autocmd("PackChanged", {
   group = pack_grp,
   desc = "Execute plugin-specific post-install/update hooks",
   callback = run_pack_hooks,
})

-- Install plugins
vim.pack.add(plugins, { confirm = false })

-- Enable native Undotree
vim.cmd.packadd("nvim.undotree")

-------------------------------------------------------------------------------
-- vim.pack custom commands
-------------------------------------------------------------------------------
vim.api.nvim_create_user_command("PackClean", function()
   local inactive_plugins = vim.iter(vim.pack.get())
      :filter(function(x)
         return not x.active
      end)
      :map(function(x)
         return x.spec.name
      end)
      :totable()

   if #inactive_plugins > 0 then
      vim.pack.del(inactive_plugins)
      vim.notify(
         ("Removed inactive plugins: %s"):format(
            table.concat(inactive_plugins, ", ")
         ),
         vim.log.levels.INFO,
         { title = "PackClean" }
      )
   else
      vim.notify(
         "No inactive plugins to remove",
         vim.log.levels.INFO,
         { title = "PackClean" }
      )
   end
end, {
   desc = "Remove inactive vim.pack plugins",
})

vim.api.nvim_create_user_command("PackSync", function()
   vim.pack.update(nil, { target = "lockfile" })
end, {
   desc = "Sync vim.pack plugins to lockfile (nvim-pack-lock.json)",
})

vim.api.nvim_create_user_command("PackUpdate", function()
   vim.pack.update()
end, {
   desc = "Update vim.pack plugins",
})

-------------------------------------------------------------------------------
-- Plugin configurations (in alphabetical order)
-------------------------------------------------------------------------------
-- blink.cmp
require("blink.cmp").setup({
   completion = {
      menu = {
         border = "rounded",
         draw = {
            columns = {
               { "label", "label_description", gap = 1 },
               { "kind_icon", "kind", "source_name", gap = 1 },
            },
         },
      },
      documentation = {
         auto_show = true,
         window = {
            border = "rounded",
            scrollbar = true,
            winhighlight = table.concat({
               "Normal:BlinkCmpMenu",
               "NormalFloat:BlinkCmpMenu",
               "FloatBorder:BlinkCmpMenuBorder",
               "CursorLine:BlinkCmpDocCursorLine",
               "Search:None",
            }, ","),
         },
      },
   },
   fuzzy = {
      implementation = vim.fn.executable("cargo") == 1 and "prefer_rust"
         or "lua",
   },
   keymap = { ["<CR>"] = { "accept", "fallback" } },
   signature = {
      enabled = true,
      window = { border = "rounded" },
   },
   cmdline = { completion = { menu = { auto_show = true } } },
})
vim.keymap.set("n", "<leader>bc", function()
   vim.b.completion = not (vim.b.completion ~= false)
   vim.notify(
      ("Blink completion (buffer): %s"):format(vim.b.completion),
      vim.log.levels.INFO,
      { title = "Blink completion toggle (buffer)" }
   )
end, {
   desc = "Blink completion toggle (buffer)",
   silent = true,
})

-- conform.nvim
require("conform").setup({
   formatters_by_ft = {
      cmake = { "cmakelang" },
      go = { "golines", "gofumpt", "goimports" },
      javascript = { "prettier" },
      json = { "prettier" },
      lua = { "stylua" },
      markdown = { "prettier" },
      python = { "black" },
      sh = { "shfmt" },
      typescript = { "prettier" },
   },
   format_on_save = {
      timeout_ms = 500,
      lsp_fallback = true, -- use LSP if no formatter
   },
})
vim.keymap.set("n", "<leader>fm", function()
   require("conform").format()
end, { desc = "Format buffer (conform.nvim)", silent = true })

-- fzf-lua
local fzf = require("fzf-lua")
fzf.setup({
   keymap = {
      fzf = {
         -- Map <C-q> to select all items and press enter
         ["ctrl-q"] = "select-all+accept",
      },
   },
})
fzf.register_ui_select()
--- Returns a list of file paths for all currently listed and readable open buffers
---@return string[] A table containing the file paths of valid open buffers
local function get_buffer_paths()
   local search_paths = {}
   for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
      -- Check if the buffer is listed (open in bufferline/manager)
      if vim.fn.buflisted(bufnr) == 1 then
         local name = vim.api.nvim_buf_get_name(bufnr)
         -- Ensure it has a name and the file actually exists on disk
         if name ~= "" and vim.fn.filereadable(name) == 1 then
            table.insert(search_paths, name)
         end
      end
   end
   return search_paths
end
vim.keymap.set(
   "n",
   "<leader>fa",
   "<cmd> FzfLua files follow=true no_ignore=true hidden=true <CR>",
   { desc = "FzfLua all files" }
)
vim.keymap.set(
   "n",
   "<leader>fb",
   "<cmd> FzfLua buffers <CR>",
   { desc = "FzfLua buffers" }
)
vim.keymap.set(
   "n",
   "<leader>fc",
   "<cmd> FzfLua git_commits <CR>",
   { desc = "FzfLua Git commits" }
)
vim.keymap.set(
   "n",
   "<leader>fC",
   "<cmd> FzfLua git_bcommits <CR>",
   { desc = "FzfLua Git buffer commits" }
)
vim.keymap.set(
   "n",
   "<leader>fe",
   "<cmd> FzfLua oldfiles <CR>",
   { desc = "FzfLua recent files" }
)
vim.keymap.set(
   "n",
   "<leader>ff",
   "<cmd> FzfLua files <CR>",
   { desc = "FzfLua files" }
)
vim.keymap.set(
   "n",
   "<leader>fg",
   "<cmd> FzfLua live_grep <CR>",
   { desc = "FzfLua live grep" }
)
vim.keymap.set("n", "<leader>fG", function()
   local search_paths = get_buffer_paths()
   if #search_paths == 0 then
      vim.notify("No open file buffers found to live grep", vim.log.levels.WARN)
      return
   end
   require("fzf-lua").live_grep({
      search_paths = search_paths,
   })
end, { desc = "FzfLua live grep open buffers" })
vim.keymap.set(
   "n",
   "<leader>fh",
   "<cmd> FzfLua helptags <CR>",
   { desc = "FzfLua help tags" }
)
vim.keymap.set(
   "n",
   "<leader>fi",
   "<cmd> FzfLua git_files <CR>",
   { desc = "FzfLua Git files" }
)
vim.keymap.set(
   "n",
   "<leader>fn",
   "<cmd> lua require('fzf-lua').files({ cwd = vim.fn.stdpath('config') }) <CR>",
   { desc = "FzfLua nvim config files" }
)
vim.keymap.set(
   "n",
   "<leader>fo",
   "<cmd>FzfLua oldfiles<CR>",
   { desc = "FzfLua file history", silent = true }
)
vim.keymap.set(
   "n",
   "<leader>fr",
   "<cmd> FzfLua lsp_references <CR>",
   { desc = "FzfLua LSP references" }
)
vim.keymap.set(
   "n",
   "<leader>fs",
   "<cmd> FzfLua git_status <CR>",
   { desc = "FzfLua Git status" }
)
vim.keymap.set(
   "n",
   "<leader>fS",
   "<cmd> FzfLua grep_cword <CR>",
   { desc = "FzfLua grep string" }
)
vim.keymap.set("n", "<leader>fT", function()
   local search_paths = get_buffer_paths()
   if #search_paths == 0 then
      vim.notify("No open file buffers found to grep", vim.log.levels.WARN)
      return
   end
   require("fzf-lua").grep({
      search = vim.fn.expand("<cword>"),
      search_paths = search_paths,
   })
end, { desc = "FzfLua grep string open buffers" })
vim.keymap.set(
   "n",
   "<leader>fx",
   "<cmd>FzfLua diagnostics_workspace<CR>",
   { desc = "FzfLua diagnostics project", silent = true }
)
vim.keymap.set(
   "n",
   "<leader>fX",
   "<cmd>FzfLua diagnostics_document<CR>",
   { desc = "FzfLua diagnostics document", silent = true }
)
vim.keymap.set("n", "<leader>fy", function()
   require("fzf-lua").lsp_document_symbols()
end, { desc = "FzfLua LSP document symbols" })
vim.keymap.set(
   "n",
   "<leader>fz",
   "<cmd> FzfLua blines <CR>",
   { desc = "FzfLua fuzzy find current buffer" }
)
vim.keymap.set(
   "n",
   "<leader>f'",
   "<cmd> FzfLua marks <CR>",
   { desc = "FzfLua marks" }
)

-- kanagawa.nvim
require("kanagawa").setup({
   -- Remove the background of LineNr, {Sign,Fold}Column and friends
   colors = { theme = { all = { ui = { bg_gutter = "none" } } } },
   -- Make end-of-buffer `~` markers visible
   overrides = function(colors)
      return {
         EndOfBuffer = { fg = colors.theme.ui.nontext },
      }
   end,
})

-- lualine.nvim
require("lualine").setup({})

-- mason.nvim
local formatters = {
   "black", -- Python
   "gofumpt", -- Go
   "goimports", -- Go
   "golines", -- Go
   "latexindent", -- Latex
   "prettier", -- Multiple languages
   "shfmt", -- Bash/sh
   "stylua", -- Lua
}
local linters = {
   "cmakelang", -- CMake
   "cmakelint", -- CMake
   "shellcheck", -- Bash/sh
}

--- Ensures the given Mason packages are installed, installing any missing ones
--- asynchronously
---@param tools string[]  -- List of Mason package names to ensure installed
local function ensure_mason_tools_installed(tools)
   local mr = require("mason-registry")
   mr.refresh(function()
      for _, tool in ipairs(tools) do
         local ok, pkg = pcall(mr.get_package, tool)
         if ok and not pkg:is_installed() then
            pkg:install()
         end
      end
   end)
end

require("mason").setup({
   ui = { border = "rounded" },
})
ensure_mason_tools_installed(formatters)
ensure_mason_tools_installed(linters)

-- mason-lspconfig.nvim
local language_servers = {
   "basedpyright",
   "bashls",
   "clangd",
   "cmake",
   "eslint",
   "gopls",
   "julials",
   "lua_ls",
   "marksman",
   "perlnavigator",
   "ruff",
   "rust_analyzer",
   "texlab",
   "tinymist",
   "tombi",
   "ts_ls",
   "vimls",
   "yamlls",
   "zls",
}
require("mason-lspconfig").setup({
   ensure_installed = language_servers,
   automatic_enable = {
      exclude = { "julials" },
   },
})
vim.lsp.enable("julials")

-- nvim-lint
require("lint").linters_by_ft = {
   bash = { "shellcheck" },
   cmake = { "cmakelint" },
}
local nvim_lint_grp = vim.api.nvim_create_augroup("Nvim-lint", { clear = true })
vim.api.nvim_create_autocmd({ "BufWritePost", "InsertLeave" }, {
   group = nvim_lint_grp,
   desc = "nvim-lint hooks",
   callback = function()
      -- try_lint without arguments runs the linters defined in `linters_by_ft`
      -- for the current filetype
      require("lint").try_lint()
      -- You can call `try_lint` with a linter name or a list of names to
      -- always run specific linters, independent of the `linters_by_ft`
      -- configuration
      -- require("lint").try_lint("cspell")
   end,
})

-- nvim-autopairs
require("nvim-autopairs").setup({
   fast_wrap = {},
   disable_filetype = { "vim" },
})

-- outline.nvim
require("outline").setup({
   keymaps = {
      -- Do not close with <Esc>; press q instead
      close = "q",
   },
})
vim.keymap.set("n", "<leader>so", function()
   vim.cmd.Outline({ bang = true })
end, { desc = "Outline toggle", silent = true })

-- vim-tmux-navigator
vim.g.tmux_navigator_no_mappings = 1
vim.keymap.set(
   { "n", "t" },
   "<C-h>",
   "<cmd>TmuxNavigateLeft<CR>",
   { desc = "Window left", silent = true }
)
vim.keymap.set(
   { "n", "t" },
   "<C-w>l",
   "<cmd>TmuxNavigateRight<CR>",
   { desc = "Window right", silent = true }
)
vim.keymap.set(
   { "n", "t" },
   "<C-j>",
   "<cmd>TmuxNavigateDown<CR>",
   { desc = "Window down", silent = true }
)
vim.keymap.set(
   { "n", "t" },
   "<C-k>",
   "<cmd>TmuxNavigateUp<CR>",
   { desc = "Window up", silent = true }
)
vim.keymap.set(
   { "n", "t" },
   "<C-\\>",
   "<cmd>TmuxNavigatePrevious<CR>",
   { desc = "Window previous", silent = true }
)

-------------------------------------------------------------------------------
-- Auto commands
-------------------------------------------------------------------------------
local generic_grp = vim.api.nvim_create_augroup("Generic", { clear = true })

-- Set SignColumn colour to background colour, aesthetically nicer
vim.api.nvim_create_autocmd({ "ColorScheme", "VimEnter" }, {
   group = generic_grp,
   pattern = { "*" },
   desc = "Set SignColumn color to background color",
   command = "hi! link SignColumn Normal",
})

-- Disable spell in terminal buffers
vim.api.nvim_create_autocmd("TermOpen", {
   group = generic_grp,
   desc = "Disable spell in terminal buffers",
   callback = function()
      vim.wo.spell = false
   end,
})

-- Highlights yanked text
vim.api.nvim_create_autocmd("TextYankPost", {
   group = generic_grp,
   pattern = { "*" },
   desc = "Highlights yanked text",
   callback = function()
      ---@diagnostic disable-next-line: deprecated
      (vim.hl.hl_op or vim.hl.on_yank)({ timeout = 200 })
   end,
})

local quickfix_grp = vim.api.nvim_create_augroup("Quickfix", { clear = true })

-- Open the quickfix window after quickfix commands when results are available
vim.api.nvim_create_autocmd("QuickFixCmdPost", {
   group = quickfix_grp,
   pattern = { "grep", "make", "vimgrep", "helpgrep" },
   desc = "Open quickfix window when results are available",
   command = "cwindow",
})

-- Open the location window after location-list commands when results are
-- available
vim.api.nvim_create_autocmd("QuickFixCmdPost", {
   group = quickfix_grp,
   pattern = { "lgrep", "lmake", "lvimgrep", "lhelpgrep" },
   desc = "Open location window when results are available",
   command = "lwindow",
})

-- -- Highlight cursor line only in the active window
-- vim.api.nvim_create_autocmd({ "WinEnter", "WinLeave" }, {
--    group = generic_grp,
--    desc = "Highlight cursor line in active window",
--    callback = function(ev)
--       vim.wo.cursorline = ev.event == "WinEnter"
--    end,
-- })

-- Highlight cursor line number only in the active window
vim.api.nvim_create_autocmd({ "WinEnter", "WinLeave" }, {
   group = generic_grp,
   desc = "Highlight cursor line number only in the active window",
   callback = function(ev)
      vim.wo.cursorlineopt = ev.event == "WinEnter" and "both" or "line"
   end,
})

-------------------------------------------------------------------------------
-- Generic keymaps
-------------------------------------------------------------------------------
vim.keymap.set("n", "<ESC>", "<cmd>nohlsearch<CR>", { silent = true })

vim.keymap.set(
   { "n", "x" },
   "<leader>d",
   '"+d',
   { desc = "Delete (cut) to system clipboard", silent = true }
)
vim.keymap.set(
   { "n", "x" },
   "<leader>p",
   '"+p',
   { desc = "Paste from system clipboard", silent = true }
)
vim.keymap.set(
   { "n", "x" },
   "<leader>y",
   '"+y',
   { desc = "Yank to system clipboard", silent = true }
)
vim.keymap.set(
   { "n", "x" },
   "<leader>_",
   '"_d',
   { desc = "Delete without yanking (black hole)", silent = true }
)

vim.keymap.set(
   "v",
   "<",
   "<gv",
   { desc = "Indent left (keep selection)", silent = true }
)
vim.keymap.set(
   "v",
   ">",
   ">gv",
   { desc = "Indent right (keep selection)", silent = true }
)

vim.keymap.set(
   "x",
   "p",
   '"_dP',
   { desc = "Paste without overwriting register", silent = true }
)

vim.keymap.set(
   { "n", "t" },
   "<Esc><Esc>",
   "<C-\\><C-n>",
   { desc = "Exit Terminal mode and return to Normal mode", silent = true }
)

vim.keymap.set("n", "<leader>e", function()
   if vim.fn.has("nvim-0.13") == 0 then
      vim.cmd("Lexplore 25")
      return
   end

   local wins = vim.api.nvim_tabpage_list_wins(0)
   for _, win in ipairs(wins) do
      local buf = vim.api.nvim_win_get_buf(win)
      if vim.bo[buf].filetype == "directory" then
         if #wins > 1 then
            vim.api.nvim_win_close(win, false)
         end
         return
      end
   end

   local dir = vim.fn.expand("%:p:h")
   if vim.fn.isdirectory(dir) == 0 then
      dir = vim.fn.getcwd()
   end

   local width = math.floor(vim.o.columns * 0.25)
   vim.cmd("topleft " .. width .. "vsplit " .. vim.fn.fnameescape(dir))
   vim.wo.winfixwidth = true
end, { desc = "Directory [e]xplorer toggle", silent = true })

vim.keymap.set("n", "<leader>u", function()
   require("undotree").open({
      command = "topleft 30vnew",
   })
end, { desc = "Undotree toggle", silent = true })

local lsp_grp = vim.api.nvim_create_augroup("LspKeymaps", { clear = true })
vim.api.nvim_create_autocmd("LspAttach", {
   group = lsp_grp,
   desc = "LSP keymaps",
   callback = function(ev)
      vim.keymap.set(
         "n",
         "gd",
         vim.lsp.buf.definition,
         { desc = "LSP go to definition", silent = true, buffer = ev.buf }
      )
      vim.keymap.set(
         "n",
         "gD",
         vim.lsp.buf.declaration,
         { desc = "LSP go to declaration", silent = true, buffer = ev.buf }
      )
      vim.keymap.set("n", "<leader>ih", function()
         local enabled = vim.lsp.inlay_hint.is_enabled()
         local new = not enabled
         vim.lsp.inlay_hint.enable(new)
         vim.notify(
            ("Inlay hints (global): %s"):format(new),
            vim.log.levels.INFO,
            { title = "Inlay hints toggle (global)" }
         )
      end, { desc = "Inlay hints toggle (global)", silent = true })
      vim.keymap.set("n", "<leader>iH", function()
         local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = ev.buf })
         local new = not enabled
         vim.lsp.inlay_hint.enable(new, { bufnr = ev.buf })
         vim.notify(
            ("Inlay hints (buffer): %s"):format(new),
            vim.log.levels.INFO,
            { title = "Inlay hints toggle (buffer)" }
         )
      end, {
         desc = "Inlay hints toggle (buffer)",
         silent = true,
         buffer = ev.buf,
      })
   end,
})

-------------------------------------------------------------------------------
-- UI
-------------------------------------------------------------------------------
-- Enable new experimental UI2
require("vim._core.ui2").enable({
   enable = true,
   msg = {
      targets = {
         confirm = "cmd", -- Confirm prompts (e.g., :quit with unsaved changes)
         [""] = "msg", -- General messages (echo)
         bufwrite = "msg", -- Buffer write messages
         echo = "msg", -- :echo output
         echoerr = "msg", -- :echoerr output
         echomsg = "msg", -- :echomsg output
         emsg = "msg", -- Error messages (goes to the new pager buffer)
      },
   },
})

-- Set colour scheme
vim.cmd.colorscheme("kanagawa")
