vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup("jwhiting_lspconfig", { clear = true }),
  callback = function(event)
    local client_id = event.data.client_id
    local client = vim.lsp.get_client_by_id(client_id)
    local buf = event.buf

    --
    -- Setup auto format on save
    --
    -- NOTE: Usually not needed if server supports "textDocument/willSaveWaitUntil".
    if not client:supports_method('textDocument/willSaveWaitUntil')
        and client:supports_method('textDocument/formatting') then
      vim.api.nvim_create_autocmd('BufWritePre', {
        group = vim.api.nvim_create_augroup('jwhiting_lspconfig_autoformatting' .. client_id, { clear = false }),
        buffer = buf,
        callback = function()
          vim.lsp.buf.format({ bufnr = buf, id = client.id, timeout_ms = 1000 })
        end,
      })
    end

    --
    -- Setup Keybindings
    --
    local make_opt = function(desc)
      return {
        buffer = buf,
        desc = desc,
      }
    end

    local map = function(keys, func, opts)
      opts = opts or {}
      local requires = opts.requires

      local desc = opts.desc and "LSP: " .. opts.desc
      local map_opt = make_opt(desc)
      local modes = "n"
      if requires and not client:supports_method(requires) then
        vim.keymap.set(modes, keys, function()
          print("LSP: Feature not supported: " .. requires)
        end, map_opt)
      else
        vim.keymap.set(modes, keys, func, map_opt)
      end
    end

    map("gd", vim.lsp.buf.definition)
    map("gD", vim.lsp.buf.declaration)
    map("gi", vim.lsp.buf.implementation)
    map("go", vim.lsp.buf.type_definition)
    map("gr", vim.lsp.buf.references)
    map("K", vim.lsp.buf.hover)
    map("<leader>ca", vim.lsp.buf.code_action)
    map("<leader>cr", vim.lsp.buf.rename)
    map("<C-h>", vim.lsp.buf.signature_help)
    map("<leader>vd", vim.diagnostic.open_float)
    map("[d", function() vim.diagnostic.jump({ count = -1, float = true }) end)
    map("]d", function() vim.diagnostic.jump({ count = 1, float = true }) end)

    if client.name == "rust_analyzer" then
      vim.keymap.set("n", "K", "<cmd>RustHoverActions<cr>", make_opt(nil))
      vim.keymap.set("n", "<leader>vcr", "<cmd>RustCodeAction<cr>", make_opt(nil))
      vim.keymap.set("n", "<leader>vdr", "<cmd>RustDebuggables<cr>", make_opt(nil))
    end

    if client.name == "eslint" then
      vim.api.nvim_create_autocmd({ "BufWritePre" }, {
        group = vim.api.nvim_create_augroup("EslintFixOnSave", { clear = true }),
        pattern = { "*.js", "*.jsx", "*.ts", "*.tsx", "*.vue" }, -- Adjust patterns as needed
        callback = function()
          -- Execute the code action to fix all ESLint issues
          vim.lsp.buf.code_action({
            context = { only = { "source.fixAll.eslint" } },
            apply = true,
            bufnr = 0,
          })
        end,
      })
    end
  end,
})

local cmp = require('cmp')

cmp.setup({
  snippet = {
    expand = function(args)
      vim.snippet.expand(args.body) -- For native neovim snippets (Neovim v0.10+)
    end,
  },
  mapping = cmp.mapping.preset.insert({
    ['<C-b>'] = cmp.mapping.scroll_docs(-4),
    ['<C-f>'] = cmp.mapping.scroll_docs(4),
    ['<C-Space>'] = cmp.mapping.complete(),
    ['<C-e>'] = cmp.mapping.abort(),
    ['<CR>'] = cmp.mapping.confirm({ select = true }), -- Accept currently selected item. Set `select` to `false` to only confirm explicitly selected items.
  }),
  sources = cmp.config.sources({
    { name = 'nvim_lsp' },
  }, {
    { name = 'buffer' },
  })
})

local cmp_nvim_lsp = require("cmp_nvim_lsp")
local capabilities = cmp_nvim_lsp.default_capabilities()

vim.lsp.config("*", {
  capabilities = capabilities
})

vim.lsp.config("eslint", {
  settings = {
    -- helps eslint find the eslintrc when it's placed in a subfolder instead of the cwd root
    workingDirectories = { mode = "auto" },
    format = { enable = true },
  },
})

vim.lsp.config("rust-analyzer", {
  settings = {
    ["rust-analyzer"] = {
      ["checkOnSave"] = {
        ["enabled"] = true,
        ["command"] = "clippy",
      },
    },
  }
})

vim.lsp.config("lua_ls", {
  settings = {
    Lua = {
      diagnostics = {
        globals = { "vim" }
      }
    }
  }
})

require("mason").setup()
require("mason-lspconfig").setup({
  ensure_installed = { "lua_ls", "rust_analyzer", "ts_ls", "eslint" },

  automatic_installation = true,
  automatic_enable = true,
})
