-- Terminal inside Neovim via snacks.nvim (already bundled with LazyVim)
return {
  {
    "folke/snacks.nvim",
    opts = {
      input = { enabled = true }, -- replaces dressing.nvim for vim.ui.input
      styles = {
        terminal = {
          keys = {
            -- One Esc leaves terminal mode (snacks' default waits for a double Esc)
            term_normal = { "<esc>", function() vim.cmd("stopinsert") end, mode = "t", desc = "Exit terminal mode" },
            -- <C-q> sends a literal Esc to the program running in the terminal
            term_esc = {
              "<c-q>",
              function(self) vim.api.nvim_chan_send(vim.bo[self.buf].channel, "\27") end,
              mode = "t",
              desc = "Send Esc to terminal program",
            },
          },
        },
      },
      terminal = {
        win = {
          style    = "terminal",
          border   = "single",
          height   = 0.4,   -- 40% of screen height
          width    = 0.95,
          position = "bottom",
        },
      },
    },
    keys = {
      -- <C-\> toggles a floating terminal (same key as before). Position must be
      -- set explicitly to "float" — the base opts default to "bottom".
      {
        "<C-\\>",
        function() Snacks.terminal(nil, { win = { position = "float" } }) end,
        mode = { "n", "t" },
        desc = "Toggle Terminal",
      },
      -- <leader>Tf opens the floating terminal (explicit, under the Terminal group)
      {
        "<leader>Tf",
        function() Snacks.terminal(nil, { win = { position = "float" } }) end,
        desc = "Terminal (float)",
      },
      -- <leader>Th opens a horizontal split terminal
      {
        "<leader>Th",
        function() Snacks.terminal(nil, { win = { position = "bottom", height = 0.35 } }) end,
        desc = "Terminal (horizontal)",
      },
      -- <leader>Tv opens a vertical split terminal
      {
        "<leader>Tv",
        function() Snacks.terminal(nil, { win = { position = "right", width = 0.4 } }) end,
        desc = "Terminal (vertical)",
      },
    },
  },
}
