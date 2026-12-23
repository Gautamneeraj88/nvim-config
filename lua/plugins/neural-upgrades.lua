-- ─── NEURAL.IDE v2 Plugin Upgrades ───────────────────────────────────────────
-- All 5 plugins are strictly lazy-loaded (ft / cmd / keys / VeryLazy) to keep
-- cold startup ≤ 60 ms. Remove or disable this single file to roll back v2.

return {
  -- ─── 1. Kulala — REST / LLM endpoint testing (.http / .rest) ───────────────
  -- Reuses the already-installed kulala_http Treesitter parser.
  -- Scoped to http/rest filetypes so <leader>Rs/Ra/Rt never collide with
  -- refactoring.nvim's <leader>Re/Rv/Ri/RI/Rr in code buffers.
  -- Pinned to v5.3.4 (pure-Lua + system curl backend; v6+ requires a paid
  -- kulala-core license token prompt on every .http buffer).
  {
    "mistweaverco/kulala.nvim",
    tag = "v5.3.4",
    ft = { "http", "rest" },
    opts = {
      default_view = "body",
      default_env = "dev",
      debug = false,
      global_keymaps = false,
      ui = {
        display_mode = "split",
        split_direction = "vertical",
        win_opts = {
          border = "single",
        },
        icons = {
          inlay = {
            loading = "◈",
            done = "✔",
            error = "✖",
          },
        },
      },
    },
    keys = {
      { "<leader>Rs", function() require("kulala").run() end,         ft = { "http", "rest" }, desc = "Kulala: Send request" },
      { "<leader>Ra", function() require("kulala").run_all() end,     ft = { "http", "rest" }, desc = "Kulala: Send all requests" },
      { "<leader>Rt", function() require("kulala").toggle_view() end, ft = { "http", "rest" }, desc = "Kulala: Toggle body/headers" },
    },
  },

  -- ─── 2. Quicker — Editable Quickfix with syntax highlighting ───────────────
  -- Upgrades quickfix buffers alongside nvim-bqf and grug-far.nvim.
  {
    "stevearc/quicker.nvim",
    ft = "qf",
    opts = {
      borders = {
        vert = "│",
        strong_header = "─",
        strong_cross = "┼",
        strong_end = "┤",
        soft_header = "┈",
        soft_cross = "┼",
        soft_end = "┤",
      },
      highlight = {
        treesitter = true,
        lsp = true,
        load_buffers = false,
      },
    },
  },

  -- ─── 3. Tiny Glimmer — Neon cyan HUD micro-feedback animations ─────────────
  -- Subtle #5ef1ff -> #0c0f14 fade on yank, undo, redo, and yanky.nvim paste.
  {
    "rachartier/tiny-glimmer.nvim",
    event = "VeryLazy",
    opts = {
      enabled = true,
      transparency_color = "#0c0f14",
      default_animation = "fade",
      overwrite = {
        yank = {
          enabled = true,
          default_animation = {
            name = "fade",
            settings = {
              from_color = "#5ef1ff",
              to_color = "#0c0f14",
              max_duration = 280,
              min_duration = 160,
            },
          },
        },
        paste = {
          enabled = true,
          default_animation = {
            name = "fade",
            settings = {
              from_color = "#bd5eff",
              to_color = "#0c0f14",
              max_duration = 280,
              min_duration = 160,
            },
          },
        },
        undo = {
          enabled = true,
          default_animation = {
            name = "fade",
            settings = {
              from_color = "#ff5ef1",
              to_color = "#0c0f14",
              max_duration = 260,
              min_duration = 140,
            },
          },
        },
        redo = {
          enabled = true,
          default_animation = {
            name = "fade",
            settings = {
              from_color = "#5ef1ff",
              to_color = "#0c0f14",
              max_duration = 260,
              min_duration = 140,
            },
          },
        },
      },
    },
  },

  -- ─── 4. Claude Code — Two-way IDE-to-Agent bridge ──────────────────────────
  -- Native selection sending (visual <leader>as), diff accept/deny, and
  -- toggleable Claude Code terminal backed by snacks.nvim.
  -- Visual <leader>as avoids colliding with normal-mode <leader>as (Swap arg right).
  {
    "coder/claudecode.nvim",
    dependencies = { "folke/snacks.nvim" },
    cmd = { "ClaudeCode", "ClaudeCodeFocus", "ClaudeCodeSend", "ClaudeCodeAdd", "ClaudeCodeDiffAccept", "ClaudeCodeDiffDeny" },
    opts = {
      terminal = {
        provider = "snacks",
        split_side = "right",
        split_width_percentage = 0.36,
        snacks_win_opts = {
          border = "single",
        },
      },
    },
    keys = {
      { "<leader>ac", "<cmd>ClaudeCode<cr>",           desc = "Claude Code: Toggle bridge" },
      { "<leader>as", "<cmd>ClaudeCodeSend<cr>",       mode = "v", desc = "Claude Code: Send selection" },
      { "<leader>aa", "<cmd>ClaudeCodeDiffAccept<cr>", desc = "Claude Code: Accept diff" },
      { "<leader>ad", "<cmd>ClaudeCodeDiffDeny<cr>",   desc = "Claude Code: Deny diff" },
    },
  },

  -- ─── 5. Overseer — Async background task runner ────────────────────────────
  -- Run docker compose, uvicorn --reload, cargo check, etc. without blocking Neovim.
  {
    "stevearc/overseer.nvim",
    cmd = { "OverseerRun", "OverseerToggle", "OverseerOpen", "OverseerClose", "OverseerQuickAction" },
    opts = {
      task_list = {
        direction = "bottom",
        min_height = 10,
        max_height = 18,
      },
      form = { border = "single" },
      confirm = { border = "single" },
      task_win = { border = "single" },
    },
    keys = {
      { "<leader>rt", "<cmd>OverseerToggle<cr>", desc = "Overseer: Toggle task deck" },
      { "<leader>rT", "<cmd>OverseerRun<cr>",    desc = "Overseer: Run task" },
    },
  },
}
