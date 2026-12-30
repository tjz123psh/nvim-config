return {
  lsp = {
    gopls = {
      settings = {
        gopls = {
          gofumpt = true,
          analyses = { unusedparams = true, unreachable = true },
          staticcheck = true,
        },
      },
    },
  },
  tools = { "gopls" },
  treesitter = { parsers = { "go" }, filetypes = { "go" }, indent = { "go" } },
  filetypes = { extension = { gotmpl = "gotmpl" } },
  -- 不配置外部 formatter，保持使用启用 gofumpt 的 gopls fallback。
}
