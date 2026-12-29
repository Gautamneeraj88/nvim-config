-- Sticky context header (nvim-treesitter-context) was removed: it crashed on
-- fast edits in TSX ("Invalid 'end_col': out of range" from its highlight copy,
-- an upstream race with no config knob) and config/hud.lua now provides a
-- lightweight live winbar (path ▸ symbol │ E/W).
return {
  -- ─── LSP Progress Indicator ──────────────────────────────────────────────
  -- Shows a spinner in the bottom-right while LSP is indexing/loading
  {
    "j-hui/fidget.nvim",
    event = "LspAttach",
    opts = {
      progress = {
        display = {
          render_limit = 4,
          done_ttl = 2,
          done_icon = "◈",
          progress_icon = { "dots" },
        },
      },
      notification = {
        override_vim_notify = false, -- let snacks/noice handle vim.notify
        window = { winblend = 0, border = "single" },
      },
    },
  },


  -- ─── Noice — clean bottom command line (true TUI style) ─────────────────────
  -- Keeps command-line and search at the bottom of the screen instead of
  -- a floating dialog in the center, preserving a clean terminal feel.
  {
    "folke/noice.nvim",
    opts = function(_, opts)
      -- Filter noisy one-line messages that don't need notification treatment
      opts.routes = vim.list_extend(opts.routes or {}, {
        { filter = { event = "msg_show", find = "written" },          opts = { skip = true } },
        { filter = { event = "msg_show", find = "%d+ lines? yanked" }, opts = { skip = true } },
        { filter = { event = "msg_show", find = "search hit" },        opts = { skip = true } },
        { filter = { event = "msg_show", find = "Already at" },        opts = { skip = true } },
        { filter = { event = "msg_show", find = "%d+ fewer lines" },   opts = { skip = true } },
        { filter = { event = "msg_show", find = "%d+ more lines" },    opts = { skip = true } },
        { filter = { event = "msg_show", find = "%d+ lines" },         opts = { skip = true } },
      })

      opts.presets = vim.tbl_deep_extend("force", opts.presets or {}, {
        bottom_search = true,
        command_palette = true,
      })

      -- Tactical centered command palette + docked completion list (stays clear of tmux bar)
      opts.cmdline = {
        enabled = true,
        view = "cmdline_popup",
        format = {
          cmdline     = { pattern = "^:", icon = "◈ ", lang = "vim" },
          search_down = { kind = "search", pattern = "^/", icon = "⌕ ⌄ ", lang = "regex" },
          search_up   = { kind = "search", pattern = "^%?", icon = "⌕ ⌃ ", lang = "regex" },
          filter      = { pattern = "^:%s*!", icon = "⚡ ", lang = "bash" },
          lua         = { pattern = { "^:%s*lua%s+", "^:%s*lua%s*=%s*", "^:%s*=%s*" }, icon = "λ ", lang = "lua" },
          help        = { pattern = "^:%s*he?l?p?%s+", icon = "󰋖 " },
        },
      }
      opts.views = vim.tbl_deep_extend("force", opts.views or {}, {
        cmdline_popup = {
          position = { row = 5, col = "50%" },
          size = { width = 64, height = "auto" },
          border = { style = "single", padding = { 0, 1 } },
          win_options = {
            winhighlight = "Normal:NoiceCmdlinePopup,FloatBorder:NoiceCmdlinePopupBorder,FloatTitle:NoiceCmdlinePopupTitle",
          },
        },
        cmdline_popupmenu = {
          relative = "editor",
          position = { row = 8, col = "50%" },
          size = { width = 64, height = "auto", max_height = 12 },
          border = { style = "single", padding = { 0, 1 } },
          win_options = {
            winhighlight = "Normal:NoicePopupmenu,FloatBorder:NoicePopupmenuBorder,CursorLine:NoicePopupmenuSelected,PmenuMatch:NoicePopupmenuMatch",
          },
        },
      })

      opts.lsp = opts.lsp or {}
      -- fidget.nvim already renders bottom-right LSP progress spinners;
      -- disable noice's duplicate progress handler.
      opts.lsp.progress = { enabled = false }
      -- Throttle auto signature help while typing to cut wasted gopls requests.
      opts.lsp.signature = vim.tbl_deep_extend("force", opts.lsp.signature or {}, {
        auto_open = { throttle = 150 },
      })

      return opts
    end,
  },

  -- ─── Bufferline (top bar showing all open buffers/tabs) ──────────────────
  {
    "akinsho/bufferline.nvim",
    enabled = true,
    opts = {
      options = {
        show_buffer_close_icons = false,
        show_close_icon = false,
        always_show_bufferline = true,
      },
    },
  },

  -- ─── Statusline ───────────────────────────────────────────────────────────
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      local function clock()
        return "[" .. os.date("%H:%M") .. "]"
      end

      local function quiet_badge()
        return vim.g.quiet_mode and "◈ QUIET" or ""
      end

      local remote_badge = {
        function()
          local label = vim.env.NVIM_REMOTE_LABEL
          if label and label ~= "" then return "◈ REMOTE:" .. label end
          local host = vim.fn.hostname():match("^([^.]+)") or "ssh"
          return "◈ REMOTE:" .. host
        end,
        cond = function()
          local ssh = vim.env.SSH_CONNECTION
          local lbl = vim.env.NVIM_REMOTE_LABEL
          return (ssh ~= nil and ssh ~= "") or (lbl ~= nil and lbl ~= "")
        end,
        color = { fg = "#0c0f14", bg = "#ff5ef1", gui = "bold" },
      }

      local function watch_badge()
        local hud = package.loaded["config.hud"]
        if hud and hud.watch_buf and vim.api.nvim_buf_is_valid(hud.watch_buf) then
          return "◉ WATCH"
        end
        return ""
      end

      -- Show active LSP client(s) attached to the current buffer
      local function lsp_clients()
        local clients = vim.lsp.get_clients({ bufnr = 0 })
        if #clients == 0 then return "" end
        local names = {}
        for _, c in ipairs(clients) do
          if c.name ~= "copilot" then
            names[#names + 1] = c.name
          end
        end
        if #names == 0 then return "" end
        return "󰒋 " .. table.concat(names, ",")
      end

      local mode_map = {
        ["NORMAL"]   = "◈ NORM",
        ["INSERT"]   = "▸ EDIT",
        ["VISUAL"]   = "▣ VIS",
        ["V-LINE"]   = "▣ V-LN",
        ["V-BLOCK"]  = "▣ V-BK",
        ["COMMAND"]  = "⌘ CMD",
        ["REPLACE"]  = "◆ REPL",
        ["TERMINAL"] = "⚡ TERM",
      }

      -- Show active Python venv name in statusline (only for Python files)
      local function venv()
        if vim.bo.filetype ~= "python" then return "" end
        local path = os.getenv("VIRTUAL_ENV") or os.getenv("CONDA_PREFIX")
        if not path then return "" end
        return " " .. vim.fn.fnamemodify(path, ":t")
      end

      -- Show count of unresolved merge conflict markers.
      -- Cached by changedtick — only rescans when buffer content actually changes.
      local _cc = {}
      local function conflicts()
        local buf  = vim.api.nvim_get_current_buf()
        if vim.b[buf].bigfile or vim.api.nvim_buf_line_count(buf) > 5000 then return "" end
        local tick = vim.api.nvim_buf_get_changedtick(buf)
        if not _cc[buf] or _cc[buf].tick ~= tick then
          local n = 0
          for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
            if line:match("^<<<<<<<") then n = n + 1 end
          end
          _cc[buf] = { tick = tick, n = n }
        end
        return _cc[buf].n > 0 and (" ⚡" .. _cc[buf].n) or ""
      end

      opts.options = vim.tbl_deep_extend("force", opts.options or {}, {
        theme = "auto",
        section_separators = { left = "", right = "" },
        component_separators = { left = "│", right = "│" },
      })

      opts.sections = opts.sections or {}
      opts.sections.lualine_a = {
        { "mode", fmt = function(m) return mode_map[m] or m end },
      }
      opts.sections.lualine_x = vim.list_extend(opts.sections.lualine_x or {}, { remote_badge, watch_badge, quiet_badge, lsp_clients, conflicts, venv })
      opts.sections.lualine_z = { "location", clock }

      return opts
    end,
  },

  -- ─── Code Action Lightbulb ────────────────────────────────────────────────
  -- Shows 󰌶 in the sign column when LSP code actions are available on this line.
  -- Normal mode only (CursorHold, not CursorHoldI) so typing doesn't spam
  -- textDocument/codeAction requests (e.g. gopls allImportsFixes) every 200ms.
  {
    "kosayoda/nvim-lightbulb",
    event = "LspAttach",
    opts = {
      autocmd  = { enabled = true, events = { "CursorHold" }, updatetime = -1 },
      sign     = { enabled = true, text = "󰌶" },
      virtual_text = { enabled = false },
      ignore = {
        ft = { "neo-tree", "aerial", "oil", "trouble", "qf", "help", "man" },
      },
    },
  },

  -- ─── Panel Layout (edgy) — VS Code-style persistent sidebars ────────────────
  -- neo-tree always opens left, aerial right, quickfix/trouble/help bottom
  {
    "folke/edgy.nvim",
    event = "VeryLazy",
    init = function()
      vim.opt.splitkeep = "screen"
    end,
    opts = {
      animate = { enabled = false }, -- mini.animate handles window animations
      left = {
        {
          title = " Explorer",
          ft = "neo-tree",
          filter = function(buf)
            return vim.b[buf].neo_tree_source == "filesystem"
          end,
          size = { width = 40 },
        },
      },
      right = {
        {
          title = " Outline",
          ft = "aerial",
          size = { width = 30 },
        },
      },
      bottom = {
        { ft = "qf",      title = " QuickFix",    size = { height = 0.3 } },
        { ft = "trouble", title = " Diagnostics", size = { height = 0.3 } },
        {
          ft = "help",
          size = { height = 0.4 },
          filter = function(buf)
            return vim.bo[buf].buftype == "help"
          end,
        },
      },
    },
  },

  -- Indent guides are handled by snacks.indent (LazyVim default) — configured in
  -- lua/plugins/editor.lua. mini.indentscope was removed to avoid doubled guides.
}
