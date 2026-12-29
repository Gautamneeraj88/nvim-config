-- LSP fine-tuning — only settings NOT already set by LazyVim extras

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      inlay_hints = {
        enabled = true,
      },

      -- Diagnostics — inline text only on cursor line, full float via <leader>cd.
      -- Lives here (not under LazyVim/LazyVim) so LazyVim passes it to vim.diagnostic.config().
      diagnostics = {
        update_in_insert = false,
        virtual_text = {
          current_line = true, -- Neovim 0.11+ option (replaces only_current_line)
          source = "if_many",
          spacing = 2,
          prefix = "●",
          format = function(d)
            local line = d.message:match("^[^\r\n]+") or d.message
            if #line > 90 then line = line:sub(1, 87) .. "..." end
            return line
          end,
        },
        float = { source = true }, -- border from global opt.winborder
      },

      servers = {

        -- ── TypeScript / JavaScript / Next.js / React (vtsls) ────────────────
        vtsls = {
          settings = {
            vtsls = {
              autoUseWorkspaceTsdk = true, -- automatically use workspace's typescript version (crucial for Next.js)
              experimental = {
                completion = {
                  enableServerSideFuzzyMatch = true,
                },
              },
              tsserver = {
                maxTsServerMemory = 3072, -- 3GB: enough for large monorepos, less wasteful on small projects
              },
            },
            typescript = {
              updateImportsOnFileMove = { enabled = "always" },
              suggest = {
                completeFunctionCalls = true,
              },
              preferences = {
                importModuleSpecifier = "shortest",
                quoteStyle = "single",
                includePackageJsonAutoImports = "auto",
              },
              inlayHints = {
                parameterNames         = { enabled = "all" },   -- show param names at call sites
                parameterTypes         = { enabled = true },    -- show param types
                variableTypes          = { enabled = true },    -- show inferred variable types
                propertyDeclarationTypes = { enabled = true },  -- show property types
                functionLikeReturnTypes = { enabled = true },   -- show inferred return types
                enumMemberValues       = { enabled = true },    -- show enum values
              },
            },
            javascript = {
              updateImportsOnFileMove = { enabled = "always" },
              suggest = {
                completeFunctionCalls = true,
              },
              preferences = {
                importModuleSpecifier = "shortest",
                quoteStyle = "single",
                includePackageJsonAutoImports = "auto",
              },
              inlayHints = {
                parameterNames         = { enabled = "all" },
                parameterTypes         = { enabled = true },
                variableTypes          = { enabled = true },
                propertyDeclarationTypes = { enabled = true },
                functionLikeReturnTypes = { enabled = true },
                enumMemberValues       = { enabled = true },
              },
            },
          },
        },

        -- ── Tailwind CSS — Next.js, React, and CSS autocompletion + hints ─────
        tailwindcss = {
          filetypes_exclude = { "markdown" },
          settings = {
            tailwindCSS = {
              classAttributes = { "class", "className", "class:list", "classList", "ngClass" },
              lint = {
                cssConflict = "warning",
                invalidApply = "error",
                invalidConfigPath = "error",
                invalidScreen = "error",
                invalidTailwindDirective = "error",
                invalidVariant = "error",
                recommendedVariantOrder = "warning",
              },
              validate = true,
              experimental = {
                classRegex = {
                  { "cva\\(([^)]*)\\)", "[\"'`]([^\"'`]*).*?[\"'`]" },
                  { "cx\\(([^)]*)\\)", "(?:'|\"|`)([^']*)(?:'|\"|`)" },
                  { "clsx\\(([^)]*)\\)", "(?:'|\"|`)([^']*)(?:'|\"|`)" },
                  { "cn\\(([^)]*)\\)", "(?:'|\"|`)([^']*)(?:'|\"|`)" },
                  { "twMerge\\(([^)]*)\\)", "(?:'|\"|`)([^']*)(?:'|\"|`)" },
                  { "tv\\(([^)]*)\\)", "[\"'`]([^\"'`]*).*?[\"'`]" },
                },
              },
            },
          },
        },

        -- ── Go (gopls) ───────────────────────────────────────────────────────
        -- Disable golangci_lint_ls: mason-lspconfig auto-enables it alongside
        -- gopls (staticcheck = true) and nvim-lint's golangcilint, causing
        -- triple duplicate diagnostics and JSON-RPC exit errors in lsp.log.
        golangci_lint_ls = { enabled = false },

        gopls = {
          settings = {
            gopls = {
              staticcheck = true, -- runs staticcheck on top of go vet
              gofumpt     = false, -- off: gofumpt rewrites your code; plain gofmt style only
              usePlaceholders = false, -- avoid noisy snippet placeholders on completion
              analyses = {
                unusedparams   = true,
                unusedvariable = true,
                unusedwrite    = true,
                useany         = true, -- prefer `any` over `interface{}`
                nilness        = true, -- detect nil dereferences
                shadow         = true, -- detect variable shadowing
              },
              hints = {
                assignVariableTypes    = true,
                compositeLiteralFields = false, -- skip noisy struct-literal field labels
                compositeLiteralTypes  = false, -- skip noisy struct-literal type labels
                constantValues         = true,
                functionTypeParameters = true,
                parameterNames         = true,
                rangeVariableTypes     = true,
              },
            },
          },
        },

        -- ── Python: basedpyright (chosen via vim.g.lazyvim_python_lsp in lazy.lua,
        --    which enables it and disables pyright). Settings section is the
        --    lowercase `basedpyright` key — a capitalised key is silently ignored.
        basedpyright = {
          -- before_init is in lua/plugins/python.lua (venv detection + vim.NIL guard)
          settings = {
            basedpyright = {
              analysis = {
                typeCheckingMode      = "standard",
                reportUnusedImport    = "warning",
                reportUnusedVariable  = "warning",
                autoSearchPaths       = true,
                useLibraryCodeForTypes = true,
                diagnosticMode        = "openFilesOnly",
                autoImportCompletions = true,
                -- FastAPI's documented `Depends()` default-arg idiom is a false
                -- positive for this rule; the Annotated style avoids it entirely.
                reportCallInDefaultInitializer = "none",
                -- Stylistic noise on idiomatic SQLAlchemy/Pydantic class attrs
                -- (__tablename__, model_config) and missing @override decorators.
                reportUnannotatedClassAttribute = "none",
                reportImplicitOverride          = "none",
                inlayHints = {
                  variableTypes      = true,  -- show inferred variable types
                  functionReturnTypes = true, -- show inferred return types
                  callArgumentNames  = "all", -- show param names at call sites
                  genericTypes       = false, -- skip noisy generic type params
                },
              },
            },
          },
        },

        -- ── C / C++ (clangd) ─────────────────────────────────────────────────
        clangd = {
          cmd = {
            "clangd",
            "--background-index",
            "--clang-tidy",
            "--header-insertion=iwyu",
            "--completion-style=detailed",
            "--function-arg-placeholders=0",
          },
          init_options = {
            usePlaceholders = false,
            completeUnimported = true,
            clangdFileStatus = true,
          },
        },

        -- ── CSS — autocompletion + validation (cssls covers CSS, SCSS, and Less)
        -- scssls was removed: nvim-lspconfig has no scssls server config.
        cssls  = {},

        -- ── HTML — autocompletion for tags + attributes ─────────────────────────
        html = {},

        -- ── Bash / Shell — autocompletion + diagnostics for .sh / .bash ────────
        bashls = {},

      },
    },
  },

  -- Install LSP servers via mason
  {
    "mason-org/mason-lspconfig.nvim",
    opts = {
      ensure_installed = {
        "vtsls",
        "tailwindcss",
        "basedpyright",
        "cssls",
        "html",
        "jsonls",
        "bashls",
        "clangd",
      },
    },
  },

  -- ─── Formatting (conform) ──────────────────────────────────────────────────
  -- Note: rust-analyzer stays in Mason because it is not installed via rustup/PATH.
  -- gofumpt is omitted here since gopls/conform use plain gofmt/goimports style.
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      opts.ensure_installed = opts.ensure_installed or {}
      vim.list_extend(opts.ensure_installed, { "stylua", "shfmt", "shellcheck", "stylelint", "clang-format", "rust-analyzer" })
      -- LazyVim extras also request these unused/disabled tools; filter them out so
      -- Mason doesn't reinstall them on next startup.
      local skip = { gofumpt = true, ["markdownlint-cli2"] = true, ["markdown-toc"] = true }
      opts.ensure_installed = vim.tbl_filter(function(tool)
        return not skip[tool]
      end, opts.ensure_installed)
    end,
  },
  {
    "stevearc/conform.nvim",
    opts = function(_, opts)
      local function has_syntax_error(buf)
        local ok, parser = pcall(vim.treesitter.get_parser, buf)
        if not ok or not parser then return false end
        local ok_p, trees = pcall(parser.parse, parser)
        if not ok_p or not trees or not trees[1] then return false end
        return trees[1]:root():has_error()
      end

      local function skip_on_syntax_error(_, ctx)
        return not has_syntax_error(ctx.buf)
      end

      -- Autosave triggers format-on-save while code may be half-typed; skip formatters
      -- that abort on syntax errors and keep notifications quiet (:ConformInfo shows logs).
      opts.notify_on_error = false
      opts.formatters = vim.tbl_deep_extend("force", opts.formatters or {}, {
        goimports   = { condition = skip_on_syntax_error },
        ruff_format = { condition = skip_on_syntax_error },
        stylua      = { condition = skip_on_syntax_error },
      })
      opts.formatters_by_ft = vim.tbl_deep_extend("force", opts.formatters_by_ft or {}, {
        -- goimports only (gofmt style): gofumpt rewrites code, e.g. `var x = 1` -> `x := 1`, which hides what you typed while learning.
        go    = { "goimports" },
        lua   = { "stylua" },
        sh    = { "shfmt" },
        bash  = { "shfmt" },
        css   = { "prettier" },
        scss  = { "prettier" },
        html  = { "prettier" },
        fish  = {}, -- fish not installed; avoids conform health warning
        -- C / C++: clang-format reads the nearest .clang-format (LLVM style if none)
        c     = { "clang-format" },
        cpp   = { "clang-format" },
        -- JS/TS: prettier is default. To switch to biome (faster, all-in-one):
        --   1. Uncomment biome below, comment out prettier
        --   2. Run :LazyExtras → enable extras.formatting.biome
        --   3. Install biome: :MasonInstall biome
        --   javascript      = { "biome" },
        --   typescript       = { "biome" },
        --   javascriptreact  = { "biome" },
        --   typescriptreact  = { "biome" },
      })
    end,
  },

  -- Shell + CSS linting (Go uses gopls + staticcheck; golangci-lint only runs
  -- when a project explicitly has a .golangci.* config file).
  -- Over SSH, skip heavy external linters and rely on active LSP diagnostics.
  {
    "mfussenegger/nvim-lint",
    optional = true,
    opts = function(_, opts)
      local ssh = vim.env.SSH_CONNECTION
      local lbl = vim.env.NVIM_REMOTE_LABEL
      local is_remote = (ssh ~= nil and ssh ~= "") or (lbl ~= nil and lbl ~= "")
      vim.g.neural_skip_external_lint = is_remote

      -- Skip InsertLeave locally; skip all auto-lint triggers over SSH.
      opts.events = is_remote and {} or { "BufWritePost", "BufReadPost" }
      opts.linters_by_ft = vim.tbl_deep_extend("force", opts.linters_by_ft or {}, {
        sh   = { "shellcheck" },
        bash = { "shellcheck" },
        css  = { "stylelint" },
        scss = { "stylelint" },
        fish = {}, -- fish not installed; avoids nvim-lint health warning
      })
      opts.linters = vim.tbl_deep_extend("force", opts.linters or {}, {
        golangcilint = {
          condition = function(ctx)
            return vim.fs.find(
              { ".golangci.yml", ".golangci.yaml", ".golangci.toml", ".golangci.json" },
              { path = ctx.filename, upward = true }
            )[1] ~= nil
          end,
        },
      })
    end,
  },
}
