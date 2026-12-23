local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

-- Choose the Python LSP BEFORE the lang.python extra is imported — its module
-- captures this value at load time and enables only the chosen server, disabling
-- the others. Without this, LazyVim defaults to pyright and force-disables
-- basedpyright, so with pyright also turned off in lsp.lua NO Python LSP attaches.
vim.g.lazyvim_python_lsp = "basedpyright"
vim.g.lazyvim_explorer = "neo-tree"  -- v16 defaults to snacks_explorer; keep neo-tree

require("lazy").setup({
  spec = {
    -- LazyVim core — gives you file search, LSP, git, completion, etc. out of the box
    { "LazyVim/LazyVim", import = "lazyvim.plugins" },

    -- Languages you actually use
    { import = "lazyvim.plugins.extras.lang.typescript" }, -- TypeScript + JavaScript
    { import = "lazyvim.plugins.extras.lang.python" },
    { import = "lazyvim.plugins.extras.lang.go" },
    { import = "lazyvim.plugins.extras.lang.json" },
    { import = "lazyvim.plugins.extras.lang.clangd" }, -- C / C++ (clangd: LSP + inlay hints)
    { import = "lazyvim.plugins.extras.lang.rust" },   -- Rust (rustaceanvim + crates.nvim); needs rustup installed
    { import = "lazyvim.plugins.extras.linting.eslint" }, -- ESLint LSP for Next.js / Node / Express projects

    -- Web / devops stacks (LSP + treesitter + formatting wired by these extras)
    { import = "lazyvim.plugins.extras.lang.tailwind" }, -- Tailwind CSS: class completion + sorting
    { import = "lazyvim.plugins.extras.lang.yaml" },     -- yaml-language-server + schemas

    -- Prettier for TS/JS/CSS formatting
    { import = "lazyvim.plugins.extras.formatting.prettier" },

    -- Markdown support (rendering, LSP, formatting)
    { import = "lazyvim.plugins.extras.lang.markdown" },

    -- Debugging (nvim-dap + dap-ui) and test runner (neotest; adapters come from the lang extras)
    { import = "lazyvim.plugins.extras.dap.core" },
    { import = "lazyvim.plugins.extras.test.core" },

    -- Code outline panel (aerial)
    { import = "lazyvim.plugins.extras.editor.aerial" },

    -- Live rename preview
    { import = "lazyvim.plugins.extras.editor.inc-rename" },

    -- Use fzf-lua as the LazyVim picker (replaces snacks.picker for built-in keymaps)
    { import = "lazyvim.plugins.extras.editor.fzf" },

    -- Smarter increment/decrement — dates, booleans, enums, semver
    { import = "lazyvim.plugins.extras.editor.dial" },

    -- Dotfile management helpers (neovim config editing workflows)
    { import = "lazyvim.plugins.extras.util.dot" },

    -- Your personal tweaks (lua/plugins/)
    { import = "plugins" },

    -- Disable LazyVim defaults we don't want
    { "folke/flash.nvim",      enabled = false }, -- not used; keep nav simple
  },
  defaults = { lazy = true, version = false },
  install = { colorscheme = { "cyberdream", "tokyonight", "catppuccin", "rose-pine", "kanagawa" } },
  checker = { enabled = true, notify = false, frequency = 86400 }, -- check once per day, not every launch
  change_detection = { enabled = true, notify = false }, -- use :restart (ZR) instead of live reload popups
  performance = {
    rtp = {
      disabled_plugins = { "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin" },
    },
  },
})
