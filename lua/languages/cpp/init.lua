return {
  lsp = { clangd = require("languages.shared.clangd") },
  tools = { "clangd", "clang-format" },
  treesitter = { parsers = { "cpp" }, filetypes = { "cpp" }, indent = { "cpp" } },
  formatters = { cpp = { "clang-format" } },
  buffer_options = { cpp = { tabstop = 4, shiftwidth = 4 } },
}
