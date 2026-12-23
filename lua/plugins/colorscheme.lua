-- Multiple themes available — switch with <leader>uT
-- Current default: cyberdream (sci-fi / cyberpunk HUD)
return {
  -- ─── Cyberdream — default (sci-fi anime lead-tech console) ────────────────
  {
    "scottmckendry/cyberdream.nvim",
    priority = 1000, -- load first so other plugins pick up highlights
    opts = {
      italic_comments = true,
      transparent = false,
      terminal_colors = true,
      borderless_pickers = false,
      colors = {
        bg = "#0c0f14",           -- deep obsidian space-black
        bg_alt = "#131720",       -- subtle elevated panel surface
        bg_highlight = "#222938", -- crisp slate highlight
      },
      overrides = function(c)
        return {
          -- Razor-sharp cyan HUD borders across floats, pickers, popups
          FloatBorder            = { fg = c.cyan, bg = c.bg },
          FloatTitle             = { fg = c.cyan, bg = c.bg, bold = true },
          FzfLuaBorder           = { fg = c.cyan, bg = c.bg },
          FzfLuaTitle            = { fg = c.magenta, bg = c.bg, bold = true },
          SnacksPickerBorder     = { fg = c.cyan, bg = c.bg },
          SnacksPickerTitle      = { fg = c.magenta, bg = c.bg, bold = true },
          WhichKeyBorder          = { fg = c.cyan, bg = c.bg },
          NoiceCmdlinePopup       = { fg = c.fg, bg = c.bg_alt },
          NoiceCmdlinePopupBorder = { fg = c.cyan, bg = c.bg_alt },
          NoiceCmdlinePopupTitle  = { fg = c.magenta, bg = c.bg_alt, bold = true },
          NoiceCmdlineIcon        = { fg = c.magenta, bg = c.bg_alt, bold = true },
          NoicePopupmenu          = { fg = c.fg, bg = c.bg_alt },
          NoicePopupmenuBorder    = { fg = c.cyan, bg = c.bg_alt },
          NoicePopupmenuSelected  = { fg = "#ffffff", bg = "#1f354d", bold = true },
          NoicePopupmenuMatch     = { fg = c.magenta, bold = true },
          BlinkCmpMenuBorder      = { fg = c.cyan, bg = c.bg },
          BlinkCmpDocBorder      = { fg = c.purple, bg = c.bg },
          WinSeparator           = { fg = "#243347" },

          -- Tactical cursorline, line numbers, selection
          CursorLine             = { bg = "#141c28" },
          CursorLineNr           = { fg = c.cyan, bold = true },
          LineNr                 = { fg = "#445066" },
          Visual                 = { bg = "#1f354d" },

          -- Neural-trace indent guides
          SnacksIndent           = { fg = "#192230" },
          SnacksIndentScope      = { fg = c.cyan },

          -- HUD dashboard accents
          SnacksDashboardHeader  = { fg = c.cyan, bold = true },
          SnacksDashboardTitle   = { fg = c.orange, bold = true },
          SnacksDashboardKey     = { fg = c.magenta, bold = true },
          SnacksDashboardIcon    = { fg = c.cyan },
          SnacksDashboardDesc    = { fg = "#d8e4f2" },
          SnacksDashboardFooter  = { fg = c.grey },

          -- Readable, non-competing inlay hints
          LspInlayHint           = { fg = "#546880", italic = true },

          -- Tactical winbar & neon search/bracket lock
          WinBar                 = { fg = "#8fa8c8", bg = "#10151e" },
          WinBarNC               = { fg = "#4d5c73", bg = "#0c0f14" },
          CyberHudAccent         = { fg = c.cyan, bg = "#10151e", bold = true },
          CyberHudPath           = { fg = "#d8e4f2", bg = "#10151e" },
          CyberHudSep            = { fg = "#334761", bg = "#10151e" },
          CyberHudSymbol         = { fg = c.purple, bg = "#10151e", italic = true },
          CyberHudErr            = { fg = c.red, bg = "#10151e", bold = true },
          CyberHudWarn           = { fg = c.orange, bg = "#10151e", bold = true },
          CyberHudDim            = { fg = "#4d5c73", bg = "#10151e" },
          CyberHudTitleBox       = { fg = c.cyan, bold = true },
          CyberHudOk             = { fg = c.green, bold = true },
          CyberHudSection        = { fg = c.orange, bold = true },
          CyberHudLabel          = { fg = c.grey },
          CyberHudKey            = { fg = c.magenta, bold = true },
          CurSearch              = { fg = "#0c0f14", bg = c.cyan, bold = true },
          IncSearch              = { fg = "#0c0f14", bg = c.magenta, bold = true },
          Search                 = { fg = c.cyan, bg = "#1d3247" },
          MatchParen              = { fg = c.magenta, bold = true, underline = true },
          MCursor                 = { fg = "#0c0f14", bg = c.magenta, bold = true },
          SnacksYank              = { bg = "#2c1e4a", fg = "#ffffff" },
        }
      end,
    },
  },

  -- ─── Catppuccin Mocha ─────────────────────────────────────────────────────
  {
    "catppuccin/nvim",
    name = "catppuccin",
    opts = {
      flavour = "mocha", -- mocha=dark | macchiato | frappe | latte=light
      term_colors = true, -- set terminal colors to catppuccin palette

      styles = {
        comments = { "italic" },
        conditionals = { "italic" },
        keywords = { "bold" },
        functions = { "bold" },
        types = { "bold" },
        operators = {},
        strings = {},
        variables = {},
        numbers = {},
        booleans = {},
        properties = {},
        loops = {},
      },

      integrations = {
        -- Editor
        aerial = true,
        blink_cmp = true,
        diffview = true,
        fidget = true,
        fzf = true,
        gitsigns = true,
        lsp_trouble = true,
        markdown = true,
        mason = true,
        neo_tree = true,
        noice = true,
        notify = true,
        rainbow_delimiters = true,
        snacks = { enabled = true, indent = true },
        treesitter = true,
        which_key = true,
        -- mini
        mini = { enabled = true },
      },
    },
  },

  -- ─── Other themes (lazy — load on demand via <leader>uT) ─────────────────
  { "nyoom-engineering/oxocarbon.nvim" }, -- near-black IBM Carbon

  {
    "rose-pine/neovim",
    name = "rose-pine",
    opts = { variant = "main" },
  },

  {
    "rebelot/kanagawa.nvim",
    opts = {
      compile = true, -- compile to Lua bytecode for faster startup (run :KanagawaCompile once if colors look off)
      theme = "wave", -- wave=dark | dragon=darker | lotus=light
      background = { dark = "wave", light = "lotus" },
      terminalColors = true,
      styles = {
        comments = { italic = true },
        keywords = { bold = true },
        functions = { bold = true },
        types = { bold = true },
      },
    },
  },

  -- ─── Tokyo Night (available via <leader>uT) ─────────────────────────────
  {
    "folke/tokyonight.nvim",
    opts = { style = "night" }, -- night=dark | storm | moon | day=light
  },

  {
    "LazyVim/LazyVim",
    opts = { colorscheme = "cyberdream" },
  },
}
