-- ─── Tactical HUD / Lead-Tech Command Deck ───────────────────────────────────
-- Features (zero extra plugins, reuses snacks.nvim + aerial.nvim):
--   <leader>rs / :SysInfo     Colorized system + workspace + LSP telemetry modal
--   <leader>rr / :RunCode     Smart project/file runner in floating HUD terminal
--   <leader>rf / :RunFile     Run current file explicitly in floating HUD terminal
--   <leader>rb / :BuildCheck  Quick typecheck / build in floating HUD terminal
--   <leader>rw / :WatchRun    Auto-rerun current file on save in bottom HUD split
--   <leader>rm / :MissionMenu Quick tactical command launcher
--   <leader>ro / :HudWinbar   Toggle live tactical winbar (path ▸ symbol │ E/W)

local M = {}

local _skip_ft = {
  ["neo-tree"] = true, ["aerial"] = true, ["trouble"] = true, ["qf"] = true,
  ["help"] = true, ["man"] = true, ["lazy"] = true, ["mason"] = true,
  ["oil"] = true, ["undotree"] = true, ["snacks_dashboard"] = true,
  ["snacks_terminal"] = true, ["snacks_picker_list"] = true,
  ["snacks_picker_input"] = true, ["snacks_picker_preview"] = true,
  ["noice"] = true, ["fidget"] = true, ["hud_sysinfo"] = true,
  ["checkhealth"] = true,
  ["DiffviewFiles"] = true, ["DiffviewFileHistory"] = true,
}

local _sysinfo_ns = vim.api.nvim_create_namespace("cyber_hud_sysinfo")
local _envmask_ns = vim.api.nvim_create_namespace("cyber_hud_envmask")
local _watch_term = nil

M.winbar_enabled = true
M.env_mask_enabled = false
M.watch_buf = nil
M.toggle_quiet = nil -- registered by config/keymaps.lua
M.restart_lsp = nil  -- registered by config/keymaps.lua

-- Helper: run a quick command synchronously and return trimmed output (or nil)
local function cmd_out(cmd)
  local res = vim.system(cmd, { text = true }):wait()
  if res.code ~= 0 then return nil end
  local s = vim.trim(res.stdout or "")
  return s ~= "" and s or nil
end

-- Helper: detect project root cleanly
local function project_root(buf)
  return vim.fs.root(buf or 0, { ".git", "go.mod", "Cargo.toml", "pyproject.toml", "package.json" })
    or vim.fn.getcwd()
end

-- Helper: detect treesitter syntax error so Watch Mode skips half-typed saves
local function has_syntax_error(buf)
  local ok, parser = pcall(vim.treesitter.get_parser, buf)
  if not ok or not parser then return false end
  local ok_p, trees = pcall(parser.parse, parser)
  if not ok_p or not trees or not trees[1] then return false end
  return trees[1]:root():has_error()
end

-- Ensure fallback highlight groups exist even when switching away from cyberdream
local function ensure_hud_highlights()
  local fallbacks = {
    CyberHudTitleBox = { link = "Title" },
    CyberHudOk       = { link = "DiagnosticOk" },
    CyberHudSection  = { link = "DiagnosticWarn" },
    CyberHudLabel    = { link = "Comment" },
    CyberHudKey      = { link = "Special" },
  }
  for name, spec in pairs(fallbacks) do
    local cur = vim.api.nvim_get_hl(0, { name = name })
    if next(cur) == nil then
      vim.api.nvim_set_hl(0, name, spec)
    end
  end
end

-- ─── Live Tactical Winbar ────────────────────────────────────────────────────
function M.winbar()
  local buf = vim.api.nvim_get_current_buf()
  if not M.winbar_enabled or vim.bo[buf].buftype ~= "" or _skip_ft[vim.bo[buf].filetype] then
    return ""
  end

  local name = vim.api.nvim_buf_get_name(buf)
  if name == "" then return "" end
  local rel = vim.fn.fnamemodify(name, ":.")
  if #rel > 48 then
    rel = "…" .. rel:sub(-47)
  end
  local mod = vim.bo[buf].modified and " %#CyberHudWarn#●%*" or ""

  -- Symbol breadcrumb from aerial (lazy-loaded on first LspAttach)
  local crumb = ""
  local aerial = package.loaded["aerial"]
  if aerial then
    local ok, loc = pcall(aerial.get_location, false)
    if ok and type(loc) == "table" and #loc > 0 then
      local parts = {}
      local start = math.max(1, #loc - 2)
      for i = start, #loc do
        if loc[i] and loc[i].name then
          parts[#parts + 1] = loc[i].name
        end
      end
      if #parts > 0 then
        crumb = "  %#CyberHudSep#▸%* %#CyberHudSymbol#" .. table.concat(parts, " ▸ "):gsub("%%", "%%%%") .. "%*"
      end
    end
  end

  -- Compact live diagnostics count for current buffer
  local counts = vim.diagnostic.count(buf)
  local errs = counts[vim.diagnostic.severity.ERROR] or 0
  local warns = counts[vim.diagnostic.severity.WARN] or 0
  local err_hl = errs > 0 and "CyberHudErr" or "CyberHudDim"
  local warn_hl = warns > 0 and "CyberHudWarn" or "CyberHudDim"
  local status = string.format(
    "%%#%s#E:%d%%* %%#%s#W:%d%%*",
    err_hl, errs, warn_hl, warns
  )

  return string.format(
    "%%#CyberHudAccent#◈%%* %%#CyberHudPath#%s%%*%s%s%%=%%#CyberHudSep#│%%* %s ",
    rel:gsub("%%", "%%%%"),
    mod,
    crumb,
    status
  )
end

local function update_winbar(win)
  win = win or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) then return end
  local buf = vim.api.nvim_win_get_buf(win)
  if not M.winbar_enabled or vim.bo[buf].buftype ~= "" or _skip_ft[vim.bo[buf].filetype] then
    vim.wo[win].winbar = ""
  else
    vim.wo[win].winbar = "%!v:lua.require('config.hud').winbar()"
  end
end

function M.toggle_winbar()
  M.winbar_enabled = not M.winbar_enabled
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    update_winbar(win)
  end
  vim.notify("Tactical Winbar " .. (M.winbar_enabled and "ONLINE" or "OFFLINE"), vim.log.levels.INFO)
end

-- ─── Command Resolution ──────────────────────────────────────────────────────
local function python_bin(root)
  local venv = os.getenv("VIRTUAL_ENV") or os.getenv("CONDA_PREFIX")
  if venv and vim.fn.executable(venv .. "/bin/python") == 1 then
    return venv .. "/bin/python"
  end
  local local_venv = root .. "/.venv/bin/python"
  if vim.fn.executable(local_venv) == 1 then
    return local_venv
  end
  return "python3"
end

local function resolve_run(buf, file_only)
  local file = vim.api.nvim_buf_get_name(buf)
  if file == "" then return nil, "No file to run" end

  local ft = vim.bo[buf].filetype
  local root = project_root(buf)
  local qfile = vim.fn.shellescape(file)
  local rel = vim.fn.fnamemodify(file, ":t")
  local cmd, title, cwd = nil, "RUN // " .. rel, root

  if ft == "go" then
    if not file_only and vim.fn.filereadable(root .. "/go.mod") == 1 then
      cmd = "go run ."
      title = "RUN // go run . (" .. vim.fn.fnamemodify(root, ":t") .. ")"
    else
      cwd = vim.fn.fnamemodify(file, ":h")
      cmd = "go run " .. qfile
    end
  elseif ft == "python" then
    cmd = vim.fn.shellescape(python_bin(root)) .. " " .. qfile
  elseif ft == "javascript" or ft == "javascriptreact" then
    cmd = "node " .. qfile
  elseif ft == "typescript" or ft == "typescriptreact" then
    if vim.fn.executable("bun") == 1 then
      cmd = "bun run " .. qfile
    elseif vim.fn.executable("tsx") == 1 then
      cmd = "tsx " .. qfile
    elseif vim.fn.executable("ts-node") == 1 then
      cmd = "ts-node " .. qfile
    else
      cmd = "node " .. qfile
    end
  elseif ft == "rust" then
    if not file_only and vim.fn.filereadable(root .. "/Cargo.toml") == 1 then
      if vim.fn.executable("cargo") ~= 1 then
        return nil, "Rust toolchain not installed (install via rustup)"
      end
      cmd = "cargo run"
      title = "RUN // cargo run"
    else
      if vim.fn.executable("rustc") ~= 1 then
        return nil, "Rust compiler (rustc) not installed (install via rustup)"
      end
      local out = vim.fn.shellescape("/tmp/" .. vim.fn.fnamemodify(file, ":t:r"))
      cmd = "rustc " .. qfile .. " -o " .. out .. " && " .. out
    end
  elseif ft == "c" or ft == "cpp" then
    local cc = ft == "cpp" and "c++ -std=c++20 -Wall -Wextra" or "cc -std=c17 -Wall -Wextra"
    local out = vim.fn.shellescape("/tmp/" .. vim.fn.fnamemodify(file, ":t:r"))
    cmd = cc .. " " .. qfile .. " -o " .. out .. " && " .. out
  elseif ft == "sh" or ft == "bash" then
    cmd = "bash " .. qfile
  elseif ft == "lua" then
    cmd = "lua " .. qfile
  else
    return nil, "No runner configured for filetype: " .. ft
  end

  return { cmd = cmd, title = title, cwd = cwd }
end

local function wrap_command(title, shell_cmd, wait_enter)
  local tail = wait_enter
    and "printf '  ·  press Enter to close'; read -r _"
    or "printf '  ·  watching saves (<leader>rw to stop)\\n'"
  return string.format(
    "printf '\\033[1;36m◈ %s\\033[0m\\n\\033[90m────────────────────────────────────────────\\033[0m\\n'; %s; _ec=$?; printf '\\n\\033[90m────────────────────────────────────────────\\033[0m\\n'; if [ $_ec -eq 0 ]; then printf '\\033[1;32m✔ EXIT 0\\033[0m'; else printf '\\033[1;31m✖ EXIT %%d\\033[0m' $_ec; fi; %s",
    title:gsub("'", "'\\''"),
    shell_cmd,
    tail
  )
end

-- ─── Tactical Float Runner ───────────────────────────────────────────────────
local function run_in_hud(title, shell_cmd, cwd)
  Snacks.terminal.open({ "sh", "-c", wrap_command(title, shell_cmd, true) }, {
    cwd = cwd,
    interactive = false,
    auto_close = false,
    win = {
      position = "float",
      border = "single",
      width = 0.78,
      height = 0.65,
      title = " ◈ " .. title .. " ",
      title_pos = "center",
    },
  })
end

function M.run(file_only)
  local buf = vim.api.nvim_get_current_buf()
  local spec, err = resolve_run(buf, file_only)
  if not spec then
    vim.notify(err, vim.log.levels.WARN)
    return
  end
  if vim.bo[buf].modified then
    vim.cmd("silent write")
  end
  run_in_hud(spec.title, spec.cmd, spec.cwd)
end

function M.build_check()
  local buf = vim.api.nvim_get_current_buf()
  local file = vim.api.nvim_buf_get_name(buf)
  if vim.bo[buf].modified and file ~= "" then
    vim.cmd("silent write")
  end
  local ft = vim.bo[buf].filetype
  local root = project_root(buf)
  local qfile = vim.fn.shellescape(file)
  local cmd, title

  if ft == "go" then
    cmd = "go vet ./... && go build ./..."
    title = "CHECK // go vet && build"
  elseif ft == "rust" then
    if vim.fn.executable("cargo") ~= 1 then
      vim.notify("Rust toolchain not installed (install via rustup)", vim.log.levels.WARN)
      return
    end
    cmd = "cargo check"
    title = "CHECK // cargo check"
  elseif ft == "typescript" or ft == "typescriptreact"
    or ((ft == "javascript" or ft == "javascriptreact") and vim.fn.filereadable(root .. "/tsconfig.json") == 1) then
    local exec_cmd = "npx"
    if vim.fn.filereadable(root .. "/bun.lockb") == 1 or vim.fn.filereadable(root .. "/bun.lock") == 1 then
      exec_cmd = "bunx"
    elseif vim.fn.filereadable(root .. "/pnpm-lock.yaml") == 1 then
      exec_cmd = "pnpm exec"
    elseif vim.fn.filereadable(root .. "/yarn.lock") == 1 then
      exec_cmd = "yarn"
    end
    cmd = exec_cmd .. " tsc --noEmit"
    title = "CHECK // " .. exec_cmd .. " tsc --noEmit"
  elseif ft == "python" and file ~= "" then
    if vim.fn.executable("ruff") == 1 then
      cmd = "ruff check " .. qfile
      title = "CHECK // ruff check"
    else
      cmd = vim.fn.shellescape(python_bin(root)) .. " -m py_compile " .. qfile
      title = "CHECK // py_compile"
    end
  elseif (ft == "c" or ft == "cpp") and file ~= "" then
    local cc = ft == "cpp" and "c++ -std=c++20" or "cc -std=c17"
    cmd = cc .. " -fsyntax-only -Wall -Wextra " .. qfile
    title = "CHECK // " .. (ft == "cpp" and "c++20" or "c17") .. " syntax"
  else
    vim.notify("No build check configured for filetype: " .. ft, vim.log.levels.WARN)
    return
  end

  run_in_hud(title, cmd, root)
end

-- ─── Auto-Run Watch Mode (<leader>rw / :WatchRun) ────────────────────────────
local function close_watch_term()
  if _watch_term and _watch_term.valid and _watch_term:valid() then
    pcall(function() _watch_term:close() end)
  end
  _watch_term = nil
end

local function trigger_watch(buf)
  if not vim.api.nvim_buf_is_valid(buf) or has_syntax_error(buf) then return end
  local spec = resolve_run(buf, true)
  if not spec then return end
  close_watch_term()
  local prev_win = vim.api.nvim_get_current_win()
  _watch_term = Snacks.terminal.open({ "sh", "-c", wrap_command("WATCH // " .. spec.title, spec.cmd, false) }, {
    cwd = spec.cwd,
    interactive = false,
    auto_close = false,
    win = {
      position = "bottom",
      border = "single",
      height = 0.28,
      enter = false,
      title = " ◉ WATCH // " .. vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":t") .. " ",
      title_pos = "center",
    },
  })
  if vim.api.nvim_win_is_valid(prev_win) then
    vim.api.nvim_set_current_win(prev_win)
  end
end

function M.toggle_watch()
  local buf = vim.api.nvim_get_current_buf()
  local group = vim.api.nvim_create_augroup("cyber_hud_watch", { clear = true })

  if M.watch_buf == buf then
    M.watch_buf = nil
    close_watch_term()
    vim.notify("Watch Mode OFFLINE", vim.log.levels.INFO)
    return
  end

  local spec, err = resolve_run(buf, true)
  if not spec then
    vim.notify(err, vim.log.levels.WARN)
    return
  end

  M.watch_buf = buf
  vim.api.nvim_create_autocmd("BufWritePost", {
    group = group,
    buffer = buf,
    callback = function() trigger_watch(buf) end,
  })
  vim.api.nvim_create_autocmd("BufWipeout", {
    group = group,
    buffer = buf,
    callback = function()
      if M.watch_buf == buf then
        M.watch_buf = nil
        close_watch_term()
      end
    end,
  })
  vim.notify("Watch Mode ONLINE: " .. vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":t"), vim.log.levels.INFO)
  trigger_watch(buf)
end

-- ─── .env Secret Masking (<leader>uE) ────────────────────────────────────────
local function is_env_buf(buf)
  local name = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":t")
  return name == ".env" or name:match("^%.env%.") ~= nil
end

local function apply_env_mask(buf)
  if not vim.api.nvim_buf_is_valid(buf) then return end
  vim.api.nvim_buf_clear_namespace(buf, _envmask_ns, 0, -1)
  if not M.env_mask_enabled or not is_env_buf(buf) then return end
  local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  for i, line in ipairs(lines) do
    if not line:match("^%s*#") then
      local s, e = line:find("^%s*[%w_]+%s*=%s*()")
      if s and e and e <= #line then
        local val = line:sub(e)
        if val ~= "" then
          local mask = ("•"):rep(math.min(#val, 16))
          vim.api.nvim_buf_set_extmark(buf, _envmask_ns, i - 1, e - 1, {
            end_col = #line,
            virt_text = { { mask, "CyberHudLabel" } },
            virt_text_pos = "inline",
            conceal = "",
          })
        end
      end
    end
  end
  for _, win in ipairs(vim.fn.win_findbuf(buf)) do
    vim.wo[win].conceallevel = 2
  end
end

function M.toggle_env_mask(on)
  if on == nil then on = not M.env_mask_enabled end
  M.env_mask_enabled = on
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.api.nvim_buf_is_loaded(buf) and is_env_buf(buf) then
      apply_env_mask(buf)
      if not on then
        for _, win in ipairs(vim.fn.win_findbuf(buf)) do
          vim.wo[win].conceallevel = 0
        end
      end
    end
  end
  vim.notify(".env Secret Mask " .. (on and "ONLINE (values hidden)" or "OFFLINE"), vim.log.levels.INFO)
end

-- ─── AI Context & Diagnostics Copy (<leader>yc / <leader>yd) ─────────────────
function M.copy_context(visual)
  local buf = vim.api.nvim_get_current_buf()
  local rel = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":.")
  if rel == "" then rel = "buffer" end
  local ft = vim.bo[buf].filetype or ""
  local sline, eline
  if visual then
    sline, eline = vim.fn.line("v"), vim.fn.line(".")
    if sline > eline then sline, eline = eline, sline end
  else
    sline, eline = 1, vim.api.nvim_buf_line_count(buf)
  end
  local lines = vim.api.nvim_buf_get_lines(buf, sline - 1, eline, false)
  local header = string.format("%s:%d-%d", rel, sline, eline)
  local block = header .. "\n```" .. ft .. "\n" .. table.concat(lines, "\n") .. "\n```"
  vim.fn.setreg("+", block)
  if visual then
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false)
  end
  vim.notify("Copied context: " .. header .. " (" .. #lines .. " lines)", vim.log.levels.INFO)
end

function M.copy_diagnostics()
  local buf = vim.api.nvim_get_current_buf()
  local diags = vim.diagnostic.get(buf)
  if #diags == 0 then
    vim.notify("No diagnostics in current buffer", vim.log.levels.INFO)
    return
  end
  local rel = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(buf), ":.")
  local sev_name = {
    [vim.diagnostic.severity.ERROR] = "ERROR",
    [vim.diagnostic.severity.WARN]  = "WARN",
    [vim.diagnostic.severity.INFO]  = "INFO",
    [vim.diagnostic.severity.HINT]  = "HINT",
  }
  local out = {}
  for _, d in ipairs(diags) do
    local msg = (d.message or ""):gsub("\n", " ")
    out[#out + 1] = string.format(
      "%s:%d:%d [%s] %s: %s",
      rel, (d.lnum or 0) + 1, (d.col or 0) + 1,
      sev_name[d.severity] or "INFO",
      d.source or "lsp",
      msg
    )
  end
  vim.fn.setreg("+", table.concat(out, "\n"))
  vim.notify("Copied " .. #out .. " diagnostic(s) for AI", vim.log.levels.INFO)
end

-- ─── Pretty-format JSON via jq (<leader>rj) ──────────────────────────────────
function M.format_json(visual)
  if vim.fn.executable("jq") ~= 1 then
    vim.notify("jq not found on PATH", vim.log.levels.WARN)
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  local sline, eline
  if visual then
    sline, eline = vim.fn.line("v"), vim.fn.line(".")
    if sline > eline then sline, eline = eline, sline end
  else
    sline, eline = 1, vim.api.nvim_buf_line_count(buf)
  end
  local input = table.concat(vim.api.nvim_buf_get_lines(buf, sline - 1, eline, false), "\n")
  local res = vim.system({ "jq", "." }, { stdin = input, text = true }):wait()
  if res.code ~= 0 then
    vim.notify("jq failed: " .. vim.trim(res.stderr or "invalid JSON"), vim.log.levels.ERROR)
    return
  end
  local formatted = vim.split(vim.trim(res.stdout or ""), "\n", { plain = true })
  vim.api.nvim_buf_set_lines(buf, sline - 1, eline, false, formatted)
  if visual then
    vim.api.nvim_feedkeys(vim.keycode("<Esc>"), "n", false)
  end
  vim.notify("Formatted JSON with jq (" .. #formatted .. " lines)", vim.log.levels.INFO)
end

-- ─── HTTP / LLM Scratch Deck (<leader>rH / :HttpScratch) ─────────────────────
function M.open_http_scratch()
  local dir = vim.fn.stdpath("data") .. "/http-scratch"
  vim.fn.mkdir(dir, "p")
  local path = dir .. "/scratch.http"
  if vim.fn.filereadable(path) == 0 then
    vim.fn.writefile({
      "### FastAPI / Local Backend Health Check",
      "GET http://localhost:8000/health",
      "Accept: application/json",
      "",
      "### Ollama Local Model Tags",
      "GET http://localhost:11434/api/tags",
      "Accept: application/json",
      "",
      "### Ollama Chat Completion (adjust model name)",
      "POST http://localhost:11434/api/generate",
      "Content-Type: application/json",
      "",
      "{",
      '  "model": "llama3.2",',
      '  "prompt": "Reply with OK if online.",',
      '  "stream": false',
      "}",
    }, path)
  end
  vim.cmd("edit " .. vim.fn.fnameescape(path))
  vim.bo.filetype = "http"
  vim.notify("HTTP Scratch Deck ready (<leader>Rs to send request)", vim.log.levels.INFO)
end

-- ─── Stack Telemetry (Async Docker + Ollama + dotenv, zero UI blocking) ───────
local function fetch_stack_telemetry_async(on_done)
  local dotenv_ok, dotenv = pcall(require, "config.dotenv")
  local results = {
    env_count = (dotenv_ok and dotenv.count) or 0,
    docker = vim.fn.executable("docker") == 1 and "checking..." or "n/a",
    ollama = vim.fn.executable("ollama") == 1 and "checking..." or "n/a",
  }

  local pending = 0
  local function finish()
    pending = pending - 1
    if pending == 0 then
      vim.schedule(function()
        on_done(results)
      end)
    end
  end

  if vim.fn.executable("docker") == 1 then
    pending = pending + 1
    vim.system({ "docker", "ps", "-q" }, { text = true }, function(obj)
      if obj.code == 0 and obj.stdout then
        local lines = vim.split(vim.trim(obj.stdout), "\n", { trimempty = true })
        results.docker = tostring(#lines) .. " running"
      else
        results.docker = "0 (daemon idle)"
      end
      finish()
    end)
  end

  if vim.fn.executable("ollama") == 1 then
    pending = pending + 1
    vim.system({ "ollama", "ps" }, { text = true }, function(obj)
      if obj.code == 0 and obj.stdout then
        local lines = vim.split(vim.trim(obj.stdout), "\n", { trimempty = true })
        if #lines > 1 then
          local names = {}
          for i = 2, #lines do
            local m = lines[i]:match("^(%S+)")
            if m then names[#names + 1] = m end
          end
          results.ollama = #names > 0 and table.concat(names, ", ") or (tostring(#lines - 1) .. " active")
        else
          results.ollama = "idle"
        end
      else
        results.ollama = "offline"
      end
      finish()
    end)
  end

  if pending == 0 then
    vim.schedule(function()
      on_done(results)
    end)
  end
end

-- ─── System Command Deck Modal (:SysInfo / <leader>rs) ──────────────────────
local function build_sysinfo_lines(source_buf, stack_override)
  local buf = (source_buf and vim.api.nvim_buf_is_valid(source_buf)) and source_buf or vim.api.nvim_get_current_buf()
  local root = project_root(buf)
  local proj = vim.fn.fnamemodify(root, ":t")
  local nv = vim.version()
  local uname = vim.uv.os_uname()
  local branch = cmd_out({ "git", "-C", root, "rev-parse", "--abbrev-ref", "HEAD" }) or "none"
  local git_status = cmd_out({ "git", "-C", root, "status", "--porcelain" })
  local dirty = 0
  if git_status then
    for _ in git_status:gmatch("[^\n]+") do dirty = dirty + 1 end
  end
  local last_commits = cmd_out({ "git", "-C", root, "log", "-n", "3", "--oneline" })

  local bc = vim.diagnostic.count(buf)
  local wc = vim.diagnostic.count()
  local clients = {}
  for _, c in ipairs(vim.lsp.get_clients({ bufnr = buf })) do
    clients[#clients + 1] = c.name
  end
  local lsp_str = #clients > 0 and table.concat(clients, ", ") or "none attached"

  local runtimes = {}
  if vim.fn.executable("go") == 1 then
    local v = cmd_out({ "go", "version" })
    if v then runtimes[#runtimes + 1] = v:match("go%d+%.%d+%.?%d*") or "go" end
  end
  if vim.fn.executable("node") == 1 then
    local v = cmd_out({ "node", "-v" })
    if v then runtimes[#runtimes + 1] = "node " .. v end
  end
  if vim.fn.executable("bun") == 1 then
    local v = cmd_out({ "bun", "-v" })
    if v then runtimes[#runtimes + 1] = "bun " .. v end
  end
  if vim.fn.executable("python3") == 1 then
    local v = cmd_out({ "python3", "--version" })
    if v then runtimes[#runtimes + 1] = v:lower() end
  end
  if vim.fn.executable("clang") == 1 then
    local v = cmd_out({ "clang", "--version" })
    if v then runtimes[#runtimes + 1] = v:match("version (%d+%.%d+%.?%d*)") and ("clang " .. v:match("version (%d+%.%d+%.?%d*)")) or "clang" end
  end
  if vim.fn.executable("rustc") == 1 then
    local v = cmd_out({ "rustc", "--version" })
    if v then runtimes[#runtimes + 1] = v:match("rustc (%d+%.%d+%.?%d*)") and ("rust " .. v:match("rustc (%d+%.%d+%.?%d*)")) or "rust" end
  end

  local rt_line1, rt_line2 = "n/a", nil
  if #runtimes > 0 then
    if #runtimes <= 3 then
      rt_line1 = table.concat(runtimes, "  ·  ")
    else
      local r1, r2 = {}, {}
      for idx, rv in ipairs(runtimes) do
        if idx <= 3 then r1[#r1 + 1] = rv else r2[#r2 + 1] = rv end
      end
      rt_line1 = table.concat(r1, "  ·  ")
      rt_line2 = table.concat(r2, "  ·  ")
    end
  end

  local lines = {
    "  ┌──────────────────────────────────────────────────────────┐",
    "  │  ◈ NEURAL.IDE // SYSTEM TELEMETRY                ONLINE  │",
    "  └──────────────────────────────────────────────────────────┘",
    "",
    "  [ SYSTEM ]",
    string.format("    HOST       %s  (%s %s)", uname.nodename or "local", uname.sysname or "", uname.machine or ""),
    string.format("    NEOVIM     v%d.%d.%d", nv.major, nv.minor, nv.patch),
    string.format("    TIME       %s", os.date("%Y-%m-%d %H:%M:%S")),
    string.format("    RUNTIMES   %s", rt_line1),
  }
  if rt_line2 then
    lines[#lines + 1] = string.format("               %s", rt_line2)
  end
  local venv = os.getenv("VIRTUAL_ENV") or os.getenv("CONDA_PREFIX")
  local venv_name = venv and vim.fn.fnamemodify(venv, ":t") or "none"
  local dotenv_ok, dotenv = pcall(require, "config.dotenv")
  local stack = stack_override or {
    env_count = (dotenv_ok and dotenv.count) or 0,
    docker = vim.fn.executable("docker") == 1 and "checking..." or "n/a",
    ollama = vim.fn.executable("ollama") == 1 and "checking..." or "n/a",
  }
  local ai_tools = {}
  for _, t in ipairs({ "uv", "ollama", "docker", "lazydocker", "mongosh" }) do
    if vim.fn.executable(t) == 1 then ai_tools[#ai_tools + 1] = t .. ":ok" end
  end
  local rust_status = vim.fn.executable("rustc") == 1 and "ok" or "missing (install rustup)"

  vim.list_extend(lines, {
    "",
    "  [ WORKSPACE ]",
    string.format("    PROJECT    %s", proj),
    string.format("    PATH       %s", root),
    string.format("    GIT        %s  (%d modified/untracked)", branch, dirty),
    "",
    "  [ AI / STACK ]",
    string.format("    VENV       %s", venv_name),
    string.format("    DOTENV     %d key(s) loaded", stack.env_count),
    string.format("    DOCKER     %s", stack.docker),
    string.format("    OLLAMA     %s", stack.ollama),
    string.format("    TOOLS      %s", #ai_tools > 0 and table.concat(ai_tools, "  ·  ") or "none"),
    string.format("    RUSTC      %s", rust_status),
    "",
    "  [ TELEMETRY ]",
    string.format("    LSP        %s", lsp_str),
    string.format("    BUF DIAG   E:%d  W:%d  I:%d  H:%d",
      bc[1] or 0, bc[2] or 0, bc[3] or 0, bc[4] or 0),
    string.format("    ALL DIAG   E:%d  W:%d  I:%d  H:%d",
      wc[1] or 0, wc[2] or 0, wc[3] or 0, wc[4] or 0),
    string.format("    WATCH      %s", M.watch_buf and vim.fn.fnamemodify(vim.api.nvim_buf_get_name(M.watch_buf), ":t") or "offline"),
    string.format("    BUFFER     %s  (%d lines, %s)",
      vim.bo[buf].filetype ~= "" and vim.bo[buf].filetype or "plain",
      vim.api.nvim_buf_line_count(buf),
      vim.bo[buf].fileencoding ~= "" and vim.bo[buf].fileencoding or "utf-8"),
  })

  if last_commits then
    lines[#lines + 1] = ""
    lines[#lines + 1] = "  [ RECENT COMMITS ]"
    for cl in last_commits:gmatch("[^\n]+") do
      lines[#lines + 1] = "    ▸ " .. cl:sub(1, 56)
    end
  end

  lines[#lines + 1] = ""
  lines[#lines + 1] = "  [ r ] refresh   [ q / Esc ] close"
  return lines
end

local function highlight_sysinfo(buf, lines)
  ensure_hud_highlights()
  vim.api.nvim_buf_clear_namespace(buf, _sysinfo_ns, 0, -1)

  local function mark(row, col, end_col, hl)
    vim.api.nvim_buf_set_extmark(buf, _sysinfo_ns, row, col, {
      end_col = end_col,
      hl_group = hl,
    })
  end

  for i, line in ipairs(lines) do
    local row = i - 1
    if i <= 3 then
      mark(row, 0, #line, "CyberHudTitleBox")
      local s, e = line:find("ONLINE")
      if s then mark(row, s - 1, e, "CyberHudOk") end
    elseif line:match("^  %[ [A-Z /]+ %]$") then
      mark(row, 2, #line, "CyberHudSection")
    elseif line:match("^    ▸ ") then
      local s, e = line:find("▸")
      if s then mark(row, s - 1, e, "CyberHudKey") end
    elseif line:match("^    [A-Z ]+%s%s") then
      mark(row, 4, 15, "CyberHudLabel")
      local es, ee, enum = line:find("E:(%d+)")
      if es then mark(row, es - 1, ee, tonumber(enum) > 0 and "CyberHudErr" or "CyberHudOk") end
      local ws, we, wnum = line:find("W:(%d+)")
      if ws then mark(row, ws - 1, we, tonumber(wnum) > 0 and "CyberHudSection" or "CyberHudLabel") end
      local os_, oe_ = line:find("offline$")
      if os_ then mark(row, os_ - 1, oe_, "CyberHudLabel") end
    elseif i == #lines then
      for s, e in line:gmatch("()%[.-%]()") do
        mark(row, s - 1, e - 1, "CyberHudKey")
      end
    end
  end
end

function M.sysinfo()
  local source_buf = vim.api.nvim_get_current_buf()
  local lines = build_sysinfo_lines(source_buf)
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].filetype = "hud_sysinfo"
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  highlight_sysinfo(buf, lines)
  vim.bo[buf].modifiable = false

  local width = 66
  local height = math.min(#lines + 1, vim.o.lines - 4)
  local win = vim.api.nvim_open_win(buf, true, {
    relative = "editor",
    width = width,
    height = height,
    row = math.floor((vim.o.lines - height) / 2),
    col = math.floor((vim.o.columns - width) / 2),
    style = "minimal",
    border = "single",
    title = " ◈ COMMAND DECK ",
    title_pos = "center",
  })
  vim.wo[win].winhl = "Normal:Normal,FloatBorder:FloatBorder,FloatTitle:FloatTitle"

  local function render(stack_override)
    if not vim.api.nvim_buf_is_valid(buf) then return end
    local updated = build_sysinfo_lines(source_buf, stack_override)
    vim.bo[buf].modifiable = true
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, updated)
    highlight_sysinfo(buf, updated)
    vim.bo[buf].modifiable = false
  end

  local function refresh()
    render()
    fetch_stack_telemetry_async(function(stack)
      render(stack)
    end)
  end

  local function close()
    if vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end

  vim.keymap.set("n", "q", close, { buffer = buf, nowait = true, silent = true })
  vim.keymap.set("n", "<Esc>", close, { buffer = buf, nowait = true, silent = true })
  vim.keymap.set("n", "r", refresh, { buffer = buf, nowait = true, silent = true })

  -- Populate Docker & Ollama telemetry asynchronously (never blocks modal open)
  fetch_stack_telemetry_async(function(stack)
    render(stack)
  end)
end

-- ─── Mission Menu / Quick Launcher (<leader>rm / :MissionMenu) ───────────────
function M.menu()
  local actions = {
    { label = "◈ Run Project / File      (<leader>rr)", run = function() M.run(false) end },
    { label = "◈ Run Current File        (<leader>rf)", run = function() M.run(true) end },
    { label = "◈ Build / Syntax Check    (<leader>rb)", run = M.build_check },
    { label = "◉ Toggle Watch Auto-Run   (<leader>rw)", run = M.toggle_watch },
    { label = "◈ Format JSON (jq)        (<leader>rj)", run = function() M.format_json(false) end },
    { label = "◈ HTTP / LLM Scratch Deck (<leader>rH)", run = M.open_http_scratch },
    { label = "◈ Overseer Task Deck      (<leader>rt)", run = function() vim.cmd("OverseerToggle") end },
    { label = "◈ Claude Code Bridge      (<leader>ac)", run = function() vim.cmd("ClaudeCode") end },
    { label = "◈ Lazydocker HUD          (<leader>Td)", run = function() Snacks.terminal("lazydocker", { win = { position = "float", border = "single", width = 0.9, height = 0.85 } }) end },
    { label = "◈ Mongosh HUD             (<leader>Tm)", run = function() Snacks.terminal("mongosh", { win = { position = "float", border = "single", width = 0.88, height = 0.8 } }) end },
    { label = "◈ System Command Deck     (<leader>rs)", run = M.sysinfo },
    { label = "▸ Copy AI Context Block   (<leader>yc)", run = function() M.copy_context(false) end },
    { label = "▸ Copy Diagnostics (AI)   (<leader>yd)", run = M.copy_diagnostics },
    { label = "▸ Toggle .env Mask        (<leader>uE)", run = function() M.toggle_env_mask() end },
    { label = "▸ Toggle Tactical Winbar  (<leader>ro)", run = M.toggle_winbar },
    { label = "▸ Toggle Quiet Mode       (<leader>uq)", run = function() if M.toggle_quiet then M.toggle_quiet() end end },
    { label = "▸ Toggle Scratchpad       (<leader>.)",  run = function() Snacks.scratch() end },
    { label = "▸ Restart LSP             (<leader>cL)", run = function() if M.restart_lsp then M.restart_lsp() end end },
    { label = "▸ Review Git Diff         (<leader>ga)", run = function() vim.cmd("DiffviewOpen") end },
    { label = "▸ Neogit Staging/Rebase   (<leader>gn)", run = function() vim.cmd("Neogit") end },
    { label = "▸ Neovim Servers (remote) (<leader>rS)", run = function() vim.cmd("FzfLua serverlist") end },
    { label = "▸ Detach Remote Session   (<leader>rD)", run = function() vim.cmd("detach!") end },
    { label = "▸ Multicursor Cheat Sheet (:help multicursor)", run = function()
      vim.notify("Native 0.13 Multicursor: Q toggle · zq{motion} place · ]C/[C jump · u atomic undo", vim.log.levels.INFO)
    end },
    { label = "▸ Search TODOs            (<leader>ft)", run = function() require("todo-comments.fzf").todo() end },
  }
  vim.ui.select(actions, {
    prompt = "◈ MISSION MENU",
    format_item = function(item) return item.label end,
  }, function(choice)
    if choice and choice.run then choice.run() end
  end)
end

-- ─── Setup ───────────────────────────────────────────────────────────────────
function M.setup()
  local group = vim.api.nvim_create_augroup("cyber_hud", { clear = true })
  vim.api.nvim_create_autocmd({ "BufEnter", "BufWinEnter", "FileType" }, {
    group = group,
    callback = function()
      update_winbar(vim.api.nvim_get_current_win())
    end,
  })
  vim.api.nvim_create_autocmd({ "BufEnter", "TextChanged", "TextChangedI" }, {
    group = group,
    callback = function(ev)
      if M.env_mask_enabled and is_env_buf(ev.buf) then
        apply_env_mask(ev.buf)
      end
    end,
  })
  -- Lazy-load aerial on first LspAttach so winbar breadcrumbs populate automatically
  vim.api.nvim_create_autocmd("LspAttach", {
    group = group,
    once = true,
    callback = function()
      if not package.loaded["aerial"] then
        pcall(function() require("lazy").load({ plugins = { "aerial.nvim" } }) end)
      end
    end,
  })
  update_winbar(vim.api.nvim_get_current_win())

  vim.api.nvim_create_user_command("SysInfo", M.sysinfo, { desc = "Open System Command Deck HUD" })
  vim.api.nvim_create_user_command("RunCode", function() M.run(false) end, { desc = "Run current project/file" })
  vim.api.nvim_create_user_command("RunFile", function() M.run(true) end, { desc = "Run current file" })
  vim.api.nvim_create_user_command("BuildCheck", M.build_check, { desc = "Run quick build/syntax check" })
  vim.api.nvim_create_user_command("WatchRun", M.toggle_watch, { desc = "Toggle auto-run watch mode" })
  vim.api.nvim_create_user_command("MissionMenu", M.menu, { desc = "Open tactical command launcher" })
  vim.api.nvim_create_user_command("HudWinbar", M.toggle_winbar, { desc = "Toggle tactical winbar" })
  vim.api.nvim_create_user_command("FormatJson", function() M.format_json(false) end, { desc = "Pretty-format JSON via jq" })
  vim.api.nvim_create_user_command("EnvMask", function() M.toggle_env_mask() end, { desc = "Toggle .env secret masking" })
  vim.api.nvim_create_user_command("HttpScratch", M.open_http_scratch, { desc = "Open HTTP/LLM scratch buffer" })
end

return M
