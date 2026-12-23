-- ─── Neo-tree explorer helpers ───────────────────────────────────────────────
-- Defined at module level so keymaps.lua and the FileType autocmd can share them.

-- Update edgy's left panel width (persists across layout redraws).
-- Falls back to a direct window resize when edgy is not active.
local function neo_resize(delta)
  local ok, cfg = pcall(require, "edgy.config")
  if ok and cfg.layout and cfg.layout.left then
    cfg.layout.left.size = math.max(20, cfg.layout.left.size + delta)
    require("edgy.layout").update()
    return
  end
  vim.cmd("vertical resize " .. math.max(20, vim.fn.winwidth(0) + delta))
end

return {
  -- ─── Neoconf — project-local LSP / Neovim settings ───────────────────────────
  -- Drop a .neoconf.json at the project root to override LSP settings per-project.
  -- Example: set typeCheckingMode=strict for one repo, off for another.
  -- Also teaches luals about Neovim's Lua API when editing this config.
  {
    "folke/neoconf.nvim",
    cmd   = "Neoconf",
    opts  = { global_settings = "neoconf.json" },
    -- Must be set up before nvim-lspconfig so it can hook on_new_config for each server
    config = function(_, opts) require("neoconf").setup(opts) end,
  },
  -- Wire neoconf as a dependency so it's guaranteed to load first
  {
    "neovim/nvim-lspconfig",
    dependencies = { "folke/neoconf.nvim" },
  },


  -- ─── TODO Comments — custom colors only, everything else default ─────────────
  {
    "folke/todo-comments.nvim",
    opts = {
      keywords = {
        TODO  = { color = "#7E9CD8" }, -- kanagawa crystalBlue
        FIXME = { color = "#E82424" }, -- kanagawa samuraiRed
        NOTE  = { color = "#98BB6C", alt = { "INFORMATION" } }, -- kanagawa springGreen
        HACK  = { color = "#E6C384" }, -- kanagawa carpYellow
        WARN  = { color = "#FF9E3B" }, -- kanagawa roninYellow
        PERF  = { color = "#957FB8" }, -- kanagawa oniViolet
        TEST  = { color = "#7AA89F" }, -- kanagawa waveAqua2
        INFO  = { color = "#6A9589" }, -- kanagawa waveAqua1
      },
    },
  },

  -- Diagnostics config lives under neovim/nvim-lspconfig in lua/plugins/lsp.lua
  -- (LazyVim ignores opts.diagnostics on the LazyVim/LazyVim spec).

  -- ─── Inline Git Blame (GitLens-style) & Hunk Navigation ───────────────────
  {
    "lewis6991/gitsigns.nvim",
    opts = {
      current_line_blame = true, -- show blame at end of current line
      current_line_blame_opts = {
        delay = 500,
        virt_text_pos = "eol",
      },
      current_line_blame_formatter = "  <author>, <author_time:%d %b %Y> · <subject>",
    },
    keys = {
      { "]g", function() require("gitsigns").nav_hunk("next") end, desc = "Next Git Hunk" },
      { "[g", function() require("gitsigns").nav_hunk("prev") end, desc = "Prev Git Hunk" },
    },
  },

  -- ─── File Explorer (neo-tree only, no double explorer) ───────────────────────
  -- <leader>e / <leader>o are registered in keymaps.lua (VeryLazy + LazyLoad re-apply).
  -- > / < resize keys are set in opts.window.mappings AND in a FileType autocmd
  -- so they work regardless of load order.
  {
    "nvim-neo-tree/neo-tree.nvim",
    opts = function(_, opts)
      -- Use nui.nvim floating popups for create/rename input and delete confirm
      opts.use_popups_for_input = true
      opts.popup_border_style   = "single"

      opts.filesystem = vim.tbl_deep_extend("force", opts.filesystem or {}, {
        filtered_items = {
          visible       = true,
          hide_dotfiles = false,
          hide_gitignored = true,
        },
        follow_current_file = { enabled = true },
      })
      opts.window = vim.tbl_deep_extend("force", opts.window or {}, {
        width = 40,
        mappings = {
          ["<space>"] = "none",
          [">"]       = function() neo_resize(5) end,
          ["<"]       = function() neo_resize(-5) end,
        },
      })
      return opts
    end,
    config = function(_, opts)
      -- Standard neo-tree setup (mirrors LazyVim's config + our opts)
      local function on_move(data)
        Snacks.rename.on_rename_file(data.source, data.destination)
      end
      local events = require("neo-tree.events")
      opts.event_handlers = opts.event_handlers or {}
      vim.list_extend(opts.event_handlers, {
        { event = events.FILE_MOVED,   handler = on_move },
        { event = events.FILE_RENAMED, handler = on_move },
      })
      require("neo-tree").setup(opts)

      -- Belt-and-suspenders: also register > / < as buffer-local keymaps
      -- every time a neo-tree buffer opens, so they survive any opts ordering.
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "neo-tree",
        callback = function()
          local buf = vim.api.nvim_get_current_buf()
          vim.keymap.set("n", ">", function() neo_resize(5) end,
            { buffer = buf, nowait = true, silent = true, desc = "Widen explorer" })
          vim.keymap.set("n", "<", function() neo_resize(-5) end,
            { buffer = buf, nowait = true, silent = true, desc = "Narrow explorer" })
        end,
      })

      vim.api.nvim_create_autocmd("TermClose", {
        pattern = "*lazygit",
        callback = function()
          if package.loaded["neo-tree.sources.git_status"] then
            require("neo-tree.sources.git_status").refresh()
          end
        end,
      })
    end,
  },

  -- Disable snacks.explorer (neo-tree is used instead) and snacks.words
  -- (vim-illuminate already handles word highlighting with LSP+treesitter fallback)
  -- Also lower the big-file threshold — LazyVim default is 1.5MB which is too high;
  -- at 200KB files start causing noticeable lag with treesitter and LSP features
  {
    "folke/snacks.nvim",
    keys = {
      { "<leader>dps", false },
    },
    opts = function(_, opts)
      -- Keep tighter 200KB threshold (plus line_length=1000 for wide minified .jsonl dumps)
      opts.bigfile  = { enabled = true, notify = true, size = 200 * 1024, line_length = 1000 }
      opts.explorer = { enabled = false }
      opts.words    = { enabled = false }
      opts.profiler = { enabled = false }
      opts.indent   = {
        enabled = true,
        char = "│",
        hl = "SnacksIndent",
        scope = { enabled = true, char = "│", hl = "SnacksIndentScope" },
      }
      opts.dashboard = {
        preset = {
          header = "NEURAL.IDE // ONLINE",
          -- stylua: ignore
          keys = {
            { icon = "◈ ", key = "f", desc = "Scan Files",      action = ":lua Snacks.dashboard.pick('files')" },
            { icon = "◈ ", key = "r", desc = "Recent Logs",     action = ":lua Snacks.dashboard.pick('oldfiles')" },
            { icon = "◈ ", key = "p", desc = "Workspaces",      action = ":lua Snacks.picker.projects()" },
            { icon = "◈ ", key = "h", desc = "Pinned Buffers",  action = ":lua require('harpoon').ui:toggle_quick_menu(require('harpoon'):list())" },
            { icon = "◈ ", key = "g", desc = "Diff Matrix",     action = ":DiffviewOpen" },
            { icon = "◈ ", key = "c", desc = "System Config",   action = ":e $MYVIMRC" },
            { icon = "◈ ", key = "q", desc = "Disconnect",      action = ":qa" },
          },
        },
        sections = {
          -- Sci-fi HUD banner with live project + branch telemetry
          function()
            local banner = table.concat({
              "┌──────────────────────────────────────────────────────┐",
              "│  ███╗   ██╗███████╗ ██████╗ ██╗   ██╗██╗███╗   ███╗  │",
              "│  ████╗  ██║██╔════╝██╔═══██╗██║   ██║██║████╗ ████║  │",
              "│  ██╔██╗ ██║█████╗  ██║   ██║██║   ██║██║██╔████╔██║  │",
              "│  ██║╚██╗██║██╔══╝  ██║   ██║╚██╗ ██╔╝██║██║╚██╔╝██║  │",
              "│  ██║ ╚████║███████╗╚██████╔╝ ╚████╔╝ ██║██║ ╚═╝ ██║  │",
              "│  ╚═╝  ╚═══╝╚══════╝ ╚═════╝   ╚═══╝  ╚═╝╚═╝     ╚═╝  │",
              "└──────────────────────────────────────────────────────┘",
            }, "\n")
            local ok, telemetry = pcall(function()
              local cwd = vim.fn.getcwd()
              local project = vim.fn.fnamemodify(cwd, ":t")
              local branch = ""
              local f = io.open(cwd .. "/.git/HEAD", "r")
              if f then
                local head = f:read("*l") or ""
                f:close()
                branch = head:match("ref: refs/heads/(.+)") or head:sub(1, 7)
              end
              local parts = { "[ NEURAL.IDE // ONLINE ]", "DIR:" .. project }
              if branch ~= "" then parts[#parts + 1] = "GIT:" .. branch end
              parts[#parts + 1] = os.date("%H:%M")
              return table.concat(parts, "  ◈  ")
            end)
            local header = banner .. "\n\n" .. (ok and telemetry or "[ NEURAL.IDE // ONLINE ]")
            return { header = header, align = "center", padding = 2 }
          end,
          { section = "keys", gap = 1, padding = 1 },
          { icon = "▸ ", title = "RECENT LOGS", section = "recent_files", indent = 2, padding = 1 },
          { section = "startup" },
        },
      }
      return opts
    end,
  },


  -- ─── Oil — edit filesystem as a buffer ───────────────────────────────────────
  -- Open parent dir with  -  and edit like text: rename, move (dd/p), bulk delete
  -- Writes happen only on :w — nothing is destructive until you save.
  -- neo-tree stays as the default explorer; oil handles bulk file operations.
  {
    "stevearc/oil.nvim",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    cmd = "Oil",
    keys = {
      { "-", function() require("oil").open_float() end, desc = "Open parent dir (oil)" },
    },
    opts = {
      default_file_explorer = false,          -- keep neo-tree as <leader>e
      columns = { "icon", "permissions", "size", "mtime" },
      delete_to_trash = true,                 -- safer than permanent delete
      skip_confirm_for_simple_edits = true,
      view_options = { show_hidden = true },
      float = { padding = 2, border = "single" },
      keymaps = {
        ["<CR>"] = "actions.select",
        ["-"]    = "actions.parent",
        ["_"]    = "actions.open_cwd",
        ["g."]   = "actions.toggle_hidden",
        ["gs"]   = "actions.change_sort",
        ["gx"]   = "actions.open_external",
        ["<C-c>"] = "actions.close",
        ["?"]    = "actions.show_help",
      },
    },
  },


}
