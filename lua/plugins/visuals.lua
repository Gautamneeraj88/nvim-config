return {
  -- ─── Rainbow Delimiters — colored nested brackets ─────────────────────────────
  -- Each level of brackets/parens gets a different color so you can see nesting
  -- () blue  [] yellow  {} orange  <> green  and so on
  {
    "HiPhish/rainbow-delimiters.nvim",
    event = "BufReadPost",
    config = function()
      local rainbow = require("rainbow-delimiters")
      vim.g.rainbow_delimiters = {
        strategy = {
          [""]  = rainbow.strategy["global"],
          vim   = rainbow.strategy["local"],
        },
        query = {
          [""]  = "rainbow-delimiters",
          lua   = "rainbow-blocks",
        },
        highlight = {
          "RainbowDelimiterRed",
          "RainbowDelimiterYellow",
          "RainbowDelimiterBlue",
          "RainbowDelimiterOrange",
          "RainbowDelimiterGreen",
          "RainbowDelimiterViolet",
          "RainbowDelimiterCyan",
        },
        -- Silence upstream queries/vim/rainbow-delimiters.scm "dictionnary" mismatch
        blacklist = { "vim" },
      }
    end,
  },

  -- ─── Virt-column — soft line-length guide ────────────────────────────────
  -- Renders a faint │ character at column 80 and 120 as virtual text.
  -- Much subtler than Neovim's harsh colorcolumn highlight.
  {
    "lukas-reineke/virt-column.nvim",
    event = "BufReadPost",
    opts = {
      char       = "│",
      virtcolumn = "80,120",  -- guides at 80 (classic) and 120 (modern hard limit)
      highlight  = "NonText", -- same dim color as other virtual text
    },
  },

  -- vim-illuminate was removed in v4: Neovim 0.13 native LSP document
  -- highlights cover symbol occurrences without duplicate autocmd overhead.
}
