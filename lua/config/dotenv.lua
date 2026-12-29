-- Load the project's .env files into nvim's environment so every child process
-- (LSP servers, terminals, :!cmds, neotest, DAP) sees them — any language.
-- Later files win, real shell variables are never overridden (dotenv convention).
-- shortcut: no ${VAR} expansion or multiline values; add if a project needs it.
local M = {}

M.files = { ".env", ".env.local" }
M.count = 0 -- number of loaded keys (never expose values)
local loaded = {} -- keys we set, so switching projects does not leak variables

local function parse(line)
  line = line:gsub("^%s*export%s+", "")
  local k, v = line:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
  if not k then return end
  local q = v:match("^([\"'])")
  if q then
    v = v:match("^" .. q .. "(.-)" .. q) or v:sub(2)
  else
    v = v:gsub("%s+#.*$", "") -- strip trailing comment
  end
  return k, v
end

function M.load(dir)
  for k in pairs(loaded) do vim.uv.os_unsetenv(k) end
  loaded = {}
  local shell = vim.fn.environ()
  local count = 0
  for _, name in ipairs(M.files) do
    local f = io.open(dir .. "/" .. name, "r")
    if f then
      for line in f:lines() do
        if not line:match("^%s*#") then
          local k, v = parse(line)
          if k and (shell[k] == nil or loaded[k]) then
            vim.uv.os_setenv(k, v)
            loaded[k] = true
            count = count + 1
          end
        end
      end
      f:close()
    end
  end
  M.count = count
  return count -- never log values
end

function M.setup()
  local function reload()
    local ok, root = pcall(vim.fs.root, 0, { ".git", "package.json", "go.mod", "Cargo.toml", "pyproject.toml" })
    M.load((ok and root) or vim.fn.getcwd())
  end
  reload()
  vim.api.nvim_create_autocmd("DirChanged", { group = vim.api.nvim_create_augroup("dotenv", {}), callback = reload })
  vim.api.nvim_create_user_command("DotenvReload", function()
    reload()
    vim.notify("Reloaded env files")
  end, { desc = "Reload project env files into nvim's environment" })
end

return M
