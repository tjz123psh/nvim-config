return {
  lsp = { clangd = require("languages.shared.clangd") },
  tools = { "clangd", "clang-format" },
  treesitter = { parsers = { "c" }, filetypes = { "c" }, indent = { "c" } },
  formatters = { c = { "clang-format" } },
  buffer_options = { c = { tabstop = 4, shiftwidth = 4 } },
}
