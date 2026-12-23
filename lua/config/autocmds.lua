-- Autocmds are automatically loaded on the VeryLazy event
-- LazyVim sets up good defaults — we only add what's specific to our workflow

-- Inlay hints default to linking `NonText`, which is nearly invisible in most
-- dark themes — so type/param hints look "missing". Re-link to Comment on
-- colorscheme change (cyberdream sets its own custom LspInlayHint override).
local function apply_inlay_hint_hl()
  if vim.g.colors_name == "cyberdream" then return end
  vim.api.nvim_set_hl(0, "LspInlayHint", { link = "Comment" })
end
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("inlay_hint_hl", { clear = true }),
  callback = apply_inlay_hint_hl,
})
apply_inlay_hint_hl()

-- ─── Pick up external edits (Claude Code, formatters, git) ────────────────────
-- LazyVim only runs :checktime on FocusGained/TermClose/TermLeave, which never
-- fires while you stay in Neovim and an agent edits files in another pane.
-- CursorHold (updatetime = 200ms) makes unmodified buffers reload almost live.
vim.api.nvim_create_autocmd({ "CursorHold", "BufEnter", "FocusGained" }, {
  group = vim.api.nvim_create_augroup("external_reload", { clear = true }),
  -- nested: let the reload fire BufReadPost/FileChangedShellPost, which the
  -- notice below and autosave's mtime tracking (plugins/autosave.lua) rely on.
  nested = true,
  callback = function(ev)
    if vim.fn.mode() == "c" or vim.bo[ev.buf].buftype ~= "" then return end
    vim.cmd("checktime " .. ev.buf)
  end,
})
vim.api.nvim_create_autocmd("FileChangedShellPost", {
  group = vim.api.nvim_create_augroup("external_reload_notify", { clear = true }),
  callback = function(ev)
    if vim.bo[ev.buf].modified then return end -- you kept your version; autosave.lua warns
    vim.notify(vim.fn.fnamemodify(ev.file, ":.") .. " reloaded (changed on disk)", vim.log.levels.INFO)
  end,
})

-- Session restore is manual via <leader>qs (restore) / <leader>ql (last session).
-- Auto-restore was removed because it blanks the welcome dashboard on startup.

-- Close man pages with q (LazyVim handles the other utility windows)
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("man_close_q", { clear = true }),
  pattern = { "man" },
  callback = function(event)
    vim.bo[event.buf].buflisted = false
    vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = event.buf, silent = true })
  end,
})

-- Spell check and prose settings for text files
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("prose_spell", { clear = true }),
  pattern = { "markdown", "text", "gitcommit", "gitrebase" },
  callback = function()
    vim.opt_local.wrap      = true
    vim.opt_local.linebreak = true       -- break at word boundaries
    vim.opt_local.spell     = true       -- spell check for prose
    vim.opt_local.spelllang = "en_us"
  end,
})

-- Scroll-past-EOF: when cursor is near the last line, increase scrolloff so
-- the last line stays centered with empty space below (VSCode scrollBeyondLastLine).
-- Cached per-window — only writes the option when the value actually changes,
-- avoiding redundant option assignments on every single cursor movement.
local _scrolloff_cache = {}
local _scrolloff_skip = {
  ["neo-tree"] = true, ["lazy"] = true, ["mason"] = true, ["help"] = true,
  ["aerial"] = true, ["trouble"] = true, ["qf"] = true,
  ["oil"] = true, ["undotree"] = true,
}
local _scrolloff_group = vim.api.nvim_create_augroup("scroll_beyond_eof", { clear = true })
vim.api.nvim_create_autocmd({ "CursorMoved" }, {
  group = _scrolloff_group,
  callback = function()
    if _scrolloff_skip[vim.bo.filetype] then return end
    local win    = vim.api.nvim_get_current_win()
    local last   = vim.api.nvim_buf_line_count(0)
    local cur    = vim.api.nvim_win_get_cursor(win)[1]
    local height = vim.api.nvim_win_get_height(win)
    local target = (last - cur < math.floor(height / 2)) and math.floor(height / 2) or 8
    if _scrolloff_cache[win] ~= target then
      _scrolloff_cache[win] = target
      vim.opt_local.scrolloff = target
    end
  end,
})
vim.api.nvim_create_autocmd("WinClosed", {
  group = _scrolloff_group,
  callback = function(ev) _scrolloff_cache[tonumber(ev.match)] = nil end,
})

-- Help gf (go to file) find TypeScript/JavaScript imports
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("js_ts_gf", { clear = true }),
  pattern = { "javascript", "typescript", "javascriptreact", "typescriptreact" },
  callback = function()
    vim.opt_local.path:prepend(".,src,node_modules")
    vim.opt_local.includeexpr = "substitute(v:fname, '^\\~/', '', '')"
  end,
})

-- Per-filetype virt-column guides (overrides the global 80,120 from visuals.lua)
-- Set via buffer variable that virt-column.nvim reads.
local _virtcol_group = vim.api.nvim_create_augroup("ft_virt_column", { clear = true })
vim.api.nvim_create_autocmd("FileType", {
  group = _virtcol_group,
  pattern = { "python" },
  callback = function() vim.b.virt_column_virtcolumn = "79,88" end, -- PEP 8 / Black
})
vim.api.nvim_create_autocmd("FileType", {
  group = _virtcol_group,
  pattern = { "go" },
  callback = function() vim.b.virt_column_virtcolumn = "100,120" end, -- Go community standard
})
vim.api.nvim_create_autocmd("FileType", {
  group = _virtcol_group,
  pattern = { "c", "cpp" },
  callback = function() vim.b.virt_column_virtcolumn = "80,100" end,
})
vim.api.nvim_create_autocmd("FileType", {
  group = _virtcol_group,
  pattern = { "rust" },
  callback = function() vim.b.virt_column_virtcolumn = "100" end, -- rustfmt default
})
vim.api.nvim_create_autocmd("FileType", {
  group = _virtcol_group,
  pattern = { "markdown", "text", "gitcommit" },
  callback = function() vim.b.virt_column_virtcolumn = "72,80" end, -- prose width conventions
})

-- ─── Format command (via Conform) ─────────────────────────────────────────────
vim.api.nvim_create_user_command("Format", function()
  local conform = require("conform")
  local buf = vim.api.nvim_get_current_buf()
  local formatters = conform.list_formatters(buf)
  local available = vim.tbl_filter(function(f) return f.available end, formatters)
  if #available == 0 then
    vim.notify("No formatter ran for " .. vim.bo[buf].filetype .. " (unavailable or syntax error)", vim.log.levels.WARN)
    return
  end
  conform.format({ bufnr = buf, lsp_format = "fallback" }, function(err, did_edit)
    if err then
      vim.notify("Format failed: " .. tostring(err), vim.log.levels.ERROR)
    elseif did_edit then
      vim.notify("Formatted with: " .. available[1].name, vim.log.levels.INFO)
    else
      vim.notify("Already formatted (" .. available[1].name .. ")", vim.log.levels.INFO)
    end
  end)
end, { desc = "Format current buffer" })

-- ─── ReloadConfig command ─────────────────────────────────────────────────────
-- Clears cached modules and re-requires them. init.lua/lazy bootstrap is NOT
-- re-run (it only runs once). After this, run :Lazy to refresh plugins.
vim.api.nvim_create_user_command("ReloadConfig", function()
  local config_dir = vim.fn.stdpath("config") .. "/lua"
  local count = 0

  -- Clear config modules (options, keymaps, autocmds)
  for _, f in ipairs(vim.fn.readdir(config_dir .. "/config")) do
    local mod = "config." .. f:gsub("%.lua$", "")
    package.loaded[mod] = nil
    count = count + 1
  end

  -- Clear plugin spec modules
  local plugins_dir = config_dir .. "/plugins"
  if vim.fn.isdirectory(plugins_dir) == 1 then
    for _, f in ipairs(vim.fn.readdir(plugins_dir)) do
      local mod = "plugins." .. f:gsub("%.lua$", "")
      package.loaded[mod] = nil
      count = count + 1
    end
  end

  -- Re-source the three core config modules
  pcall(require, "config.options")
  pcall(require, "config.keymaps")
  pcall(require, "config.autocmds")
  vim.notify("Reloaded " .. count .. " modules (run :Lazy sync for plugin changes)", vim.log.levels.INFO)
end, { desc = "Reload Neovim config" })

-- Pin persistent utility splits so :only only closes code windows (Neovim 0.13)
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("neural_winpinned", { clear = true }),
  pattern = { "OverseerList", "iron", "qf", "trouble", "flutterToolsOutline", "flutterToolsLog" },
  callback = function()
    if vim.fn.exists("+winpinned") == 1 then
      vim.wo.winpinned = true
    end
  end,
})

require("config.dotenv").setup()
require("config.hud").setup()

-- Neovim's Go ftplugin sets keywordprg to a `go doc` terminal (opens a tab and fails
-- on keywords like `return`). Use LSP hover instead, same as every other language.
vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("go_keywordprg", { clear = true }),
  pattern = "go",
  callback = function(ev) vim.bo[ev.buf].keywordprg = ":lua vim.lsp.buf.hover()" end,
})
