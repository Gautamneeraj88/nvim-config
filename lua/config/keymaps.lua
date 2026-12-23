-- Keymaps are automatically loaded on the VeryLazy event
-- LazyVim already sets up many useful keymaps — these are additions/overrides.
-- Press <leader> (Space) and wait to see all available keymaps via which-key.

local map = vim.keymap.set

-- ─── Editing ─────────────────────────────────────────────────────────────────

-- jk to exit insert mode (faster than reaching for Escape)
map("i", "jk", "<ESC>", { desc = "Exit insert mode" })

-- Save with Ctrl+S (works in normal, insert, visual)
map({ "n", "i", "v" }, "<C-s>", "<cmd>w<cr><esc>", { desc = "Save file" })

-- Move selected lines up/down with Alt+j/k
map("v", "<A-j>", ":m '>+1<CR>gv=gv", { silent = true, desc = "Move selection down" })
map("v", "<A-k>", ":m '<-2<CR>gv=gv", { silent = true, desc = "Move selection up" })
map("n", "<A-j>", "<cmd>m .+1<cr>==", { desc = "Move line down" })
map("n", "<A-k>", "<cmd>m .-2<cr>==", { desc = "Move line up" })

-- Stay in visual mode when indenting
map("v", "<", "<gv", { desc = "Indent left" })
map("v", ">", ">gv", { desc = "Indent right" })

-- Select all
map("n", "<leader>A", "gg<S-v>G", { desc = "Select all" })

-- Core 3-key buffer workflow (replaces 12+ tab-management binds)
map("n", "<leader>bb", "<cmd>FzfLua buffers sort_mru=true sort_lastused=true<cr>", { desc = "Buffers (MRU)" })
map("n", "<leader>bd", function() Snacks.bufdelete() end, { desc = "Delete Buffer" })
map("n", "<leader>bo", function() Snacks.bufdelete.other() end, { desc = "Close other buffers" })

-- Monorepo package-scoped file search & grep (nearest package manifest)
local function find_package_root()
  local markers = {
    "package.json", "go.mod", "Cargo.toml", "pyproject.toml",
    "pubspec.yaml", "build.gradle.kts", "Package.swift",
    ".git",
  }
  return vim.fs.root(0, markers) or vim.uv.cwd()
end
map("n", "<leader>fp", function()
  require("fzf-lua").files({ cwd = find_package_root() })
end, { desc = "Find Files (Current Package)" })
map("n", "<leader>sp", function()
  require("fzf-lua").live_grep({ cwd = find_package_root() })
end, { desc = "Grep (Current Package)" })
map("n", "<leader>fC", function()
  local root = find_package_root()
  if root then
    vim.cmd.bcd(vim.fn.fnameescape(root))
    vim.notify("Buffer cwd → " .. root, vim.log.levels.INFO)
  end
end, { desc = "Set Buffer CWD (:bcd) to Package Root" })

-- Stacked PR / GitHub status float
map("n", "<leader>gp", function()
  if vim.fn.executable("gh") ~= 1 then
    vim.notify("gh CLI not installed", vim.log.levels.WARN)
    return
  end
  Snacks.terminal("gh pr status", {
    win = { position = "float", border = "single", width = 0.82, height = 0.72, title = " ◈ GITHUB PR STATUS ", title_pos = "center" },
  })
end, { desc = "GitHub PR Status" })

-- ─── Navigation ──────────────────────────────────────────────────────────────

-- Window resize (<leader>w + arrow-like keys, step of 5)
map("n", "<leader>w=", "<C-w>=", { desc = "Equalize window sizes" })
map("n", "<leader>w+", "<cmd>resize +5<cr>",          { desc = "Increase window height" })
map("n", "<leader>w-", "<cmd>resize -5<cr>",          { desc = "Decrease window height" })
map("n", "<leader>w>", "<cmd>vertical resize +5<cr>", { desc = "Increase window width" })
map("n", "<leader>w<", "<cmd>vertical resize -5<cr>", { desc = "Decrease window width" })

-- Mouse wheel scrolls the viewport, cursor stays put (VSCode behaviour).
-- "3<C-e>" not "<C-e><C-e><C-e>" — one command, one smooth-scroll animation.
-- Runs in the window under the mouse (getmousepos), not the focused one, so
-- scrolling over one split never moves the other. :normal! also keeps insert
-- mode from typing the keys into the buffer.
local function wheel(keys)
  return function()
    local win = vim.fn.getmousepos().winid
    if win == 0 then win = vim.api.nvim_get_current_win() end
    vim.api.nvim_win_call(win, function() vim.cmd("normal! " .. keys) end)
  end
end
map({ "n", "v", "i" }, "<ScrollWheelDown>", wheel("3\5"),  { silent = true })
map({ "n", "v", "i" }, "<ScrollWheelUp>",   wheel("3\25"), { silent = true })

-- ─── Word Search ──────────────────────────────────────────────────────────────

-- Next/previous occurrence of the word under the cursor (vim-native * / #).
-- <leader>gl is taken by LazyVim's Git Log, so the bare <g>l prefix is used here.
map("n", "gl", "*", { desc = "Next word occurrence" })
map("n", "gL", "#", { desc = "Previous word occurrence" })

-- ─── Terminal ─────────────────────────────────────────────────────────────────

-- Single-Esc exit for snacks terminals lives in plugins/terminal.lua (styles.terminal.keys)


-- ─── LSP ──────────────────────────────────────────────────────────────────────

-- Restart all LSP servers attached to the current buffer using vim.lsp.enable
-- so unsaved buffers stay untouched (no :edit reload needed).
local function restart_lsp()
  local clients = vim.lsp.get_clients({ bufnr = 0 })
  if #clients == 0 then
    vim.notify("No active LSP clients", vim.log.levels.WARN)
    return
  end
  local names, seen = {}, {}
  local enabled = vim.lsp._enabled_configs or {}
  for _, c in ipairs(clients) do
    if not seen[c.name] and enabled[c.name] then
      seen[c.name] = true
      names[#names + 1] = c.name
    end
  end
  if #names == 0 then
    vim.notify("No vim.lsp.enable-managed servers to restart (e.g. use :RustLsp for rust-analyzer)", vim.log.levels.WARN)
    return
  end
  vim.lsp.enable(names, false)
  vim.defer_fn(function()
    vim.lsp.enable(names, true)
    vim.notify("Restarted LSP: " .. table.concat(names, ", "), vim.log.levels.INFO)
  end, 300)
end
map("n", "<leader>cL", restart_lsp, { desc = "Restart LSP" })

-- ─── Copy code references (for pasting into Claude Code / PRs / chat) ─────────
-- Normal: path:line   Visual: path:start-end   — path relative to cwd.
map("n", "<leader>yp", function()
  local ref = vim.fn.expand("%:.") .. ":" .. vim.fn.line(".")
  vim.fn.setreg("+", ref)
  vim.notify("Copied " .. ref)
end, { desc = "Copy path:line" })
map("x", "<leader>yp", function()
  local a, b = vim.fn.line("v"), vim.fn.line(".")
  if a > b then a, b = b, a end
  local ref = vim.fn.expand("%:.") .. ":" .. a .. (a ~= b and ("-" .. b) or "")
  vim.fn.setreg("+", ref)
  vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false)
  vim.notify("Copied " .. ref)
end, { desc = "Copy path:start-end" })

-- AI context copy (fenced Markdown block with path:start-end + filetype)
map("n", "<leader>yc", function() require("config.hud").copy_context(false) end, { desc = "Copy buffer as AI context" })
map("x", "<leader>yc", function() require("config.hud").copy_context(true) end,  { desc = "Copy selection as AI context" })
map("n", "<leader>yd", function() require("config.hud").copy_diagnostics() end,  { desc = "Copy buffer diagnostics (AI)" })

-- ─── Quiet mode — hide inline hints while writing ─────────────────────────────
-- One toggle for inline blame, LSP inlay hints, completion ghost text, and
-- diagnostic virtual text. Ghost text reads vim.g.quiet_mode (plugins/coding.lua).
local _saved_vt = nil
local quiet_toggle = Snacks.toggle.new({
  name = "Quiet Mode",
  get = function() return vim.g.quiet_mode == true end,
  set = function(on)
    vim.g.quiet_mode = on
    vim.lsp.inlay_hint.enable(not on)
    if on then
      local vt = vim.diagnostic.config().virtual_text
      if vt ~= false then _saved_vt = vt end
      vim.diagnostic.config({ virtual_text = false })
    else
      vim.diagnostic.config({ virtual_text = _saved_vt ~= nil and _saved_vt or true })
    end
    local ok, gs = pcall(require, "gitsigns")
    if ok then gs.toggle_current_line_blame(not on) end
  end,
})
quiet_toggle:map("<leader>uq")

-- Granular buffer-local LSP inlay-hint toggle (independent of full Quiet Mode)
Snacks.toggle.new({
  name = "Inlay Hints (buffer)",
  get = function() return vim.lsp.inlay_hint.is_enabled({ bufnr = 0 }) end,
  set = function(on) vim.lsp.inlay_hint.enable(on, { bufnr = 0 }) end,
}):map("<leader>uh")

-- .env secret value masking toggle (visual only — never alters disk)
Snacks.toggle.new({
  name = ".env Secret Mask",
  get = function() return require("config.hud").env_mask_enabled == true end,
  set = function(on) require("config.hud").toggle_env_mask(on) end,
}):map("<leader>uE")

-- Wire direct callbacks for hud.lua Mission Menu (avoids feedkeys)
do
  local hud = require("config.hud")
  hud.toggle_quiet = function() quiet_toggle:toggle() end
  hud.restart_lsp = restart_lsp
end

-- Floating TUI launchers under <leader>T (avoids colliding with neotest's <leader>td)
map("n", "<leader>Td", function()
  if vim.fn.executable("lazydocker") ~= 1 then
    vim.notify("lazydocker not installed (run: brew install lazydocker)", vim.log.levels.WARN)
    return
  end
  Snacks.terminal("lazydocker", {
    win = { position = "float", border = "single", width = 0.9, height = 0.85, title = " ◈ LAZYDOCKER ", title_pos = "center" },
  })
end, { desc = "Lazydocker (float HUD)" })
map("n", "<leader>Tm", function()
  if vim.fn.executable("mongosh") ~= 1 then
    vim.notify("mongosh not installed", vim.log.levels.WARN)
    return
  end
  Snacks.terminal("mongosh", {
    win = { position = "float", border = "single", width = 0.88, height = 0.8, title = " ◈ MONGOSH ", title_pos = "center" },
  })
end, { desc = "Mongosh (float HUD)" })

-- ─── Run / Tactical HUD ──────────────────────────────────────────────────────
map("n", "<leader>rr", function() require("config.hud").run(false) end,       { desc = "Run project/file (HUD)" })
map("n", "<leader>rf", function() require("config.hud").run(true) end,        { desc = "Run current file (HUD)" })
map("n", "<leader>rb", function() require("config.hud").build_check() end,    { desc = "Build / syntax check" })
map("n", "<leader>rw", function() require("config.hud").toggle_watch() end,   { desc = "Toggle Watch Auto-Run" })
map("n", "<leader>rj", function() require("config.hud").format_json(false) end, { desc = "Format JSON (jq)" })
map("x", "<leader>rj", function() require("config.hud").format_json(true) end,  { desc = "Format selection JSON (jq)" })
map("n", "<leader>rH", function() require("config.hud").open_http_scratch() end, { desc = "HTTP/LLM scratch deck" })
map("n", "<leader>rm", function() require("config.hud").menu() end,           { desc = "Mission Menu (HUD)" })
map("n", "<leader>rs", function() require("config.hud").sysinfo() end,        { desc = "System Command Deck" })
map("n", "<leader>ro", function() require("config.hud").toggle_winbar() end,  { desc = "Toggle tactical winbar" })

-- ─── Native Remote Session Discovery (:connect / :detach!) ───────────────────
map("n", "<leader>fS", "<cmd>FzfLua serverlist<cr>", { desc = "Neovim Servers (remote/local)" })
map("n", "<leader>rS", "<cmd>FzfLua serverlist<cr>", { desc = "Remote / Server List" })
map("n", "<leader>rD", "<cmd>detach!<cr>",           { desc = "Detach Session (:detach!)" })

-- ─── Which-key group labels ───────────────────────────────────────────────────
-- Labels for custom <leader> prefixes so they show up named in the which-key popup.
-- LazyVim already registers labels for its own groups (f, b, c, g, q, s, u, w, x…).
vim.schedule(function()
  local ok, wk = pcall(require, "which-key")
  if not ok then return end
  wk.add({
    { "<leader>T",  group = "Terminal" },
    { "<leader>R",  group = "Refactor / HTTP" },
    { "<leader>r",  group = "Run / HUD" },
    { "<leader>h",  group = "Harpoon" },
    { "<leader>F",  group = "Flutter" },
    { "<leader>a",  group = "AI / Argument" },
    { "<leader>gd", group = "Diff" },
    { "<leader>y",  group = "Copy reference" },
  })
end)

local _wk_ft_group = vim.api.nvim_create_augroup("which_key_ft_groups", { clear = true })

-- <leader>p group only registered in Python buffers (iron.nvim keys are also ft-local)
vim.api.nvim_create_autocmd("FileType", {
  group = _wk_ft_group,
  pattern = "python",
  callback = function()
    local ok, wk = pcall(require, "which-key")
    if not ok then return end
    wk.add({ { "<leader>p", group = "Python REPL", buffer = 0 } })
  end,
})

-- <leader>j group only registered in JS/TS buffers
vim.api.nvim_create_autocmd("FileType", {
  group = _wk_ft_group,
  pattern = { "javascript", "typescript", "javascriptreact", "typescriptreact" },
  callback = function()
    local ok, wk = pcall(require, "which-key")
    if not ok then return end
    wk.add({ { "<leader>j", group = "Node REPL", buffer = 0 } })
  end,
})

-- <leader>m group only registered in Markdown buffers
vim.api.nvim_create_autocmd("FileType", {
  group = _wk_ft_group,
  pattern = { "markdown" },
  callback = function()
    local ok, wk = pcall(require, "which-key")
    if not ok then return end
    wk.add({ { "<leader>m", group = "Markdown", buffer = 0 } })
  end,
})

-- ─── Remove dead profiler keys from LazyVim defaults ──────────────────────────
pcall(vim.keymap.del, "n", "<leader>dpp")
pcall(vim.keymap.del, "n", "<leader>dph")


