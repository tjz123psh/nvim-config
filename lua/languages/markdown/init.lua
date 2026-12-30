-- Markdown 声明入口：LSP、工具与语法高亮（html 解析器供内嵌 HTML 注释/标签注入使用）。
return {
  lsp = { marksman = {} },
  tools = { "marksman" },
  treesitter = {
    parsers = { "markdown", "markdown_inline", "html" },
    filetypes = { "markdown", "markdown.mdx" },
  },
  filetypes = { extension = { mdx = "markdown.mdx" } },
}
