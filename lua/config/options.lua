-- Options are automatically loaded before lazy.nvim startup
-- Only genuine overrides from LazyVim defaults are listed here

local opt = vim.opt

-- Disable netrw (neo-tree is the file explorer)
vim.g.loaded_netrw = 1
vim.g.loaded_netrwPlugin = 1

-- Prefer repo (.git) root over nested LSP roots (e.g. go.mod / package.json)
-- so <leader>ff and <leader>/ search the full workspace while <leader>fp/<leader>sp stay package-scoped
vim.g.root_spec = { { ".git", "lua" }, "lsp", "cwd" }

opt.scrolloff    = 8       -- keep 8 lines visible above/below cursor
if vim.fn.exists("+scrolloffpad") == 1 then
  opt.scrolloffpad = 1     -- keep cursor centered even at end of file (Neovim 0.13)
end
opt.inccommand   = "split" -- show live substitution results in a split

-- Performance
opt.updatetime   = 200     -- faster CursorHold / LSP diagnostics
opt.timeoutlen   = 300     -- 300ms: snappy jk / multi-key response, which-key popup appears smoothly
-- Keep lsp.log from ballooning (re-enable with :lua vim.lsp.log.set_level("debug"))
vim.lsp.log.set_level(vim.log.levels.OFF)

-- UX & Formatting
opt.confirm      = true    -- ask "Save / Discard / Cancel?" on :q with unsaved changes
opt.swapfile     = false   -- rely on persistent undofile + git; avoids neo-tree E325 swap crashes
opt.undofile     = true    -- persistent undo across restarts / :restart
opt.undolevels   = 10000
opt.wrap         = false   -- keep code unwrapped; prose/markdown enable wrap in autocmds.lua
opt.linebreak    = true    -- wrap at word boundaries when wrap is enabled
opt.breakindent  = true    -- preserve indentation on wrapped lines
opt.shortmess:append("u")  -- silence undo/redo status echo (tiny-glimmer shows visual pulse)

-- Cleaner UI
opt.cmdheight    = 0       -- hide cmdline when not in use (noice.nvim handles messages)
if vim.fn.exists("+messagesopt") == 1 then
  opt.messagesopt = "wait:1500,history:500,progress:c"
end
opt.pumheight    = 10      -- cap autocomplete menu at 10 items
opt.cursorline   = true    -- crisp tactical highlight on active line
opt.winborder    = "single" -- razor-sharp HUD frames on floating windows

-- File navigation (lets gf find .ts, .py, .go files by extension)
opt.suffixesadd:append({ ".js", ".ts", ".jsx", ".tsx", ".py", ".go" })

-- Full-stack & AI filetypes (LLM eval logs, MDX docs, env templates)
vim.filetype.add({
  extension = {
    jsonl  = "json",
    ndjson = "json",
    mdx    = "markdown.mdx",
  },
  filename = {
    [".env.example"] = "sh",
    [".env.local"]   = "sh",
  },
})

-- Folds — nvim-ufo handles the actual folding; these set the initial state
opt.fillchars    = { eob = " ", fold = "·", vert = "│", horiz = "─" }
opt.foldcolumn   = "0"     -- no gutter fold column (ufo shows fold counts via virtual text)
opt.foldlevel    = 99      -- open all folds by default
opt.foldlevelstart = 99
opt.foldenable   = true

-- Statuscolumn — line numbers; gitsigns/folds use the sign column
opt.statuscolumn = "%=%l "
