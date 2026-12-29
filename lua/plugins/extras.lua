return {

  -- ─── Yank History — cycle through past yanks after pasting ───────────────────
  -- Press p to paste, then <M-p>/<M-n> to cycle through yank ring
  {
    "gbprod/yanky.nvim",
    dependencies = { "kkharji/sqlite.lua" }, -- persistent ring across sessions
    event = "VeryLazy",
    opts = {
      ring = { storage = "sqlite" },
      highlight = { on_put = true, on_yank = false },  -- on_put: yanky handles it (Snacks only fires TextYankPost = yank, not put)
    },
    keys = {
      { "p",          "<Plug>(YankyPutAfter)",      mode = { "n", "x" }, desc = "Put after" },
      { "P",          "<Plug>(YankyPutBefore)",     mode = { "n", "x" }, desc = "Put before" },
      { "<M-p>",      "<Plug>(YankyCycleForward)",  desc = "Cycle yank forward" },
      { "<M-n>",      "<Plug>(YankyCycleBackward)", desc = "Cycle yank backward" },
      { "<leader>fy", "<cmd>YankyRingHistory<cr>",  desc = "Yank History" },
    },
  },

  -- Multi-cursor uses Neovim 0.13 native built-in (:help multicursor):
  --   Q toggle cursor · zq{motion} place cursors · ]C / [C jump · u atomic undo
  -- vim-visual-multi was removed to eliminate keymap conflicts and legacy Vimscript.

  -- ─── Better Quickfix — fzf preview inside quickfix list ──────────────────────
  {
    "kevinhwang91/nvim-bqf",
    ft = "qf",
    opts = {
      auto_enable = true,
      preview = {
        win_height = 12,
        border = "single",
        show_title = true,
      },
    },
  },

  -- ─── Session Management (Persistence) ────────────────────────────────────────
  {
    "folke/persistence.nvim",
    event = "BufReadPre",
    opts  = {
      -- Remove "terminal" from sessionoptions — dead terminal processes can't be
      -- restored and cause errors when a saved session is loaded in a new Neovim instance
      options = vim.tbl_filter(
        function(v) return v ~= "terminal" end,
        vim.opt.sessionoptions:get()
      ),
    },
    keys  = {
      { "<leader>qs", function() require("persistence").load() end,                desc = "Restore session" },
      { "<leader>ql", function() require("persistence").load({ last = true }) end, desc = "Restore last session" },
      { "<leader>qd", function() require("persistence").stop() end,                desc = "Don't save session" },
    },
  },

  -- ─── Marks — visual marks in the gutter ──────────────────────────────────────
  -- Shows colored indicators in the sign column for every mark you set with m{a-z}.
  -- Makes marks visible and navigable instead of invisible and forgotten.
  --
  -- Setting/deleting marks:
  --   m{a-z}       set mark (standard vim)
  --   m,           place the next available mark automatically
  --   dm{a-z}      delete a specific mark
  --   dm-          delete all marks on current line
  --   dm<space>    delete all marks in buffer
  --
  -- Navigating marks:
  --   m]  /  m[    next / previous mark in current buffer
  --   m:           preview all marks in a popup list
  {
    "chentoast/marks.nvim",
    event = "BufReadPost",
    opts = {
      default_mappings = true,
      builtin_marks    = { ".", "<", ">", "^" }, -- also show built-in vim marks
      cyclic           = true,                   -- wrap around when navigating
      refresh_interval = 500, -- 250ms was unnecessarily frequent; 500ms is imperceptible
      sign_priority    = { lower = 10, upper = 15, builtin = 8, bookmark = 20 },
      excluded_filetypes = {
        "neo-tree", "aerial", "lazy", "mason", "trouble", "qf",
        "toggleterm", "oil",
      },
    },
  },

-- Zen mode and dimming come from snacks.nvim (<leader>uz / <leader>uD);
-- zen-mode.nvim and twilight.nvim were the same two features a second time.
}
