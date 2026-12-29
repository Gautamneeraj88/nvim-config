-- ─── Mobile Extension: Flutter / Dart, iOS (Swift) & Android (Kotlin) ────────
-- Strictly lazy-loaded so non-mobile startup time stays unaffected.
-- Do NOT configure dartls inside nvim-lspconfig — flutter-tools.nvim owns it.
-- Do NOT enable lsp.color on Neovim 0.13 — native LSP document colors handle it.

return {
  -- ─── Flutter / Dart (flutter-tools.nvim) ────────────────────────────────────
  {
    "nvim-flutter/flutter-tools.nvim",
    ft = "dart",
    dependencies = { "nvim-lua/plenary.nvim" },
    keys = {
      { "<leader>Fc", "<cmd>FlutterCommands<cr>",      desc = "Flutter Commands" },
      { "<leader>Fr", "<cmd>FlutterRun<cr>",           desc = "Flutter Run" },
      { "<leader>FR", "<cmd>FlutterRestart<cr>",       desc = "Flutter Hot Restart" },
      { "<leader>Fl", "<cmd>FlutterReload<cr>",        desc = "Flutter Hot Reload" },
      { "<leader>Fd", "<cmd>FlutterDevices<cr>",       desc = "Flutter Devices" },
      { "<leader>Fe", "<cmd>FlutterEmulators<cr>",     desc = "Flutter Emulators" },
      { "<leader>Fo", "<cmd>FlutterOutlineToggle<cr>", desc = "Widget Outline" },
      { "<leader>Ft", "<cmd>FlutterLogToggle<cr>",     desc = "Flutter Logs" },
      { "<leader>Fp", "<cmd>FlutterWidgetPreview<cr>", desc = "Widget Preview" },
    },
    opts = {
      fvm = vim.fn.executable("fvm") == 1,
      devices = {
        args = { "--device-connection", "attached" }, -- skip slow wireless scan on macOS
      },
      widget_guides = { enabled = true },
      closing_tags = {
        highlight = "Comment",
        prefix = "// ",
        enabled = true,
      },
      dev_log = {
        enabled = true,
        open_cmd = "botright 12split",
        win_opts = { border = "single" },
      },
      outline = {
        win_opts = { border = "single" },
      },
      lsp = {
        settings = {
          renameFilesWithClasses = "always",
          showTodos = false, -- preserve zero-noise rule
        },
      },
    },
  },

  -- ─── iOS / Swift: Xcode Command Line Tools sourcekit-lsp (zero Mason bloat) ─
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        sourcekit = {
          mason = false,
          cmd = { "sourcekit-lsp" },
          filetypes = { "swift", "objc", "objcpp" },
        },
      },
    },
  },

  -- ─── Optional: Native iOS builds / simulator / SwiftUI previews ─────────────
  -- Uncomment when working directly in Xcode/SwiftUI projects:
  -- {
  --   "wojciech-kulik/xcodebuild.nvim",
  --   ft = { "swift", "objc", "objcpp" },
  --   cmd = { "XcodebuildSetup", "XcodebuildBuildRun", "XcodebuildTest" },
  --   dependencies = { "MunifTanjim/nui.nvim" },
  --   opts = {},
  -- },
}
