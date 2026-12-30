-- 运行：lua tests/language_definitions.lua（也支持 luajit）；不加载完整配置、插件或真实服务。
local source = debug.getinfo(1, "S").source:sub(2)
local root = source:match("^(.*)/tests/language_definitions%.lua$") or "."
package.path = root .. "/lua/?.lua;" .. root .. "/lua/?/init.lua;" .. package.path

local count = 0
local function eq(actual, expected, message)
  local function compare(a, b, path)
    assert(type(a) == type(b), path .. ": expected " .. type(b) .. ", got " .. type(a))
    if type(b) == "table" then
      for key, value in pairs(b) do
        compare(a[key], value, path .. "." .. tostring(key))
      end
      for key in pairs(a) do
        assert(b[key] ~= nil, path .. ": unexpected key " .. tostring(key))
      end
    else
      assert(a == b, path .. ": expected " .. tostring(b) .. ", got " .. tostring(a))
    end
  end
  compare(actual, expected, message)
  count = count + 1
end
local function keys(value)
  local result = {}
  for key in pairs(value or {}) do
    result[#result + 1] = key
  end
  table.sort(result, function(a, b)
    return tostring(a) < tostring(b)
  end)
  return result
end
local function words(value)
  local result = {}
  for word in value:gmatch("%S+") do
    result[#result + 1] = word
  end
  table.sort(result)
  return result
end

local names = {
  "go", -- 故意先加载 Go，证明不依赖 C/C++ 入口。
  "c",
  "cpp",
  "lua",
  "json",
  "yaml",
  "xml",
  "markdown",
}
local allowed = {
  ["languages.shared.clangd"] = true,
}
for _, name in ipairs(names) do
  allowed["languages." .. name] = true
end
local real_require, real_vim = require, _G.vim
local real_execute, real_popen = os.execute, io.popen
local function forbidden()
  error("language declaration attempted to start a process")
end
os.execute, io.popen = forbidden, forbidden
_G.vim = setmetatable({}, {
  __index = function(_, key)
    error("language declaration eagerly accessed vim." .. tostring(key))
  end,
  __newindex = function(_, key)
    error("language declaration eagerly changed vim." .. tostring(key))
  end,
})
_G.require = function(name)
  assert(allowed[name], "language declaration loaded an external module: " .. name)
  return real_require(name)
end
local function load_declarations(order)
  for name in pairs(allowed) do
    package.loaded[name] = nil
  end
  local definitions = {}
  for index, name in ipairs(order) do
    local definition = require("languages." .. name)
    eq(type(definition), "table", name .. " is a declaration table")
    eq(getmetatable(definition), nil, name .. " is a plain table")
    definitions[name] = definition
    if index == 1 and name == "go" then
      eq(package.loaded["languages.c"], nil, "Go does not load C")
      eq(package.loaded["languages.cpp"], nil, "Go does not load C++")
    end
  end
  eq(definitions.c.lsp.clangd, definitions.cpp.lsp.clangd, "C/C++ share clangd table")
  eq(rawequal(definitions.c.lsp.clangd, definitions.cpp.lsp.clangd), true, "clangd identity is shared")
  return definitions
end
load_declarations(names)
local reverse = {}
for index = #names, 1, -1 do
  reverse[#reverse + 1] = names[index]
end
local definitions = load_declarations(reverse)
_G.require = real_require

local fields = {
  c = "buffer_options formatters lsp tools treesitter",
  cpp = "buffer_options formatters lsp tools treesitter",
  go = "filetypes lsp tools treesitter",
  lua = "buffer_options commands formatters lsp plugins tools treesitter",
  json = "treesitter",
  yaml = "filetypes lsp tools treesitter",
  xml = "lsp tools",
  markdown = "filetypes lsp tools treesitter",
}
local servers = {
  c = { "clangd" },
  cpp = { "clangd" },
  go = { "gopls" },
  lua = { "lua_ls" },
  yaml = { "yamlls" },
  xml = { "lemminx" },
  markdown = { "marksman" },
}
local tools_by_language = {
  c = { "clangd", "clang-format" },
  cpp = { "clangd", "clang-format" },
  go = { "gopls" },
  lua = { "lua-language-server", "stylua" },
  yaml = { "yaml-language-server" },
  xml = { "lemminx" },
  markdown = { "marksman" },
}
local treesitter = {
  c = { parsers = { "c" }, filetypes = { "c" }, indent = { "c" } },
  cpp = { parsers = { "cpp" }, filetypes = { "cpp" }, indent = { "cpp" } },
  go = { parsers = { "go" }, filetypes = { "go" }, indent = { "go" } },
  lua = { parsers = { "lua" }, filetypes = { "lua" }, indent = { "lua" } },
  json = { parsers = { "json" }, filetypes = { "json", "jsonc" } },
  yaml = { parsers = { "yaml" }, filetypes = { "yaml", "yaml.docker-compose", "yaml.gitlab", "yaml.helm-values" } },
  markdown = { parsers = { "markdown", "markdown_inline", "html" }, filetypes = { "markdown", "markdown.mdx" } },
}
local formatters = {
  c = { c = { "clang-format" } },
  cpp = { cpp = { "clang-format" } },
  lua = { lua = { "stylua" } },
}
local buffer_options = {
  c = { c = { tabstop = 4, shiftwidth = 4 } },
  cpp = { cpp = { tabstop = 4, shiftwidth = 4 } },
  lua = { lua = { tabstop = 2, shiftwidth = 2 } },
}
local filetypes = {
  go = { extension = { gotmpl = "gotmpl" } },
  markdown = { extension = { mdx = "markdown.mdx" } },
  yaml = {
    filename = {
      [".gitlab-ci.yml"] = "yaml.gitlab",
      [".gitlab-ci.yaml"] = "yaml.gitlab",
      ["docker-compose.yml"] = "yaml.docker-compose",
      ["docker-compose.yaml"] = "yaml.docker-compose",
    },
    pattern = {
      [".*/docker%-compose%..*%.yml"] = "yaml.docker-compose",
      [".*/docker%-compose%..*%.yaml"] = "yaml.docker-compose",
      [".*/compose%.yml"] = "yaml.docker-compose",
      [".*/compose%.yaml"] = "yaml.docker-compose",
      [".*/templates/.*%.yml"] = "yaml.helm-values",
      [".*/templates/.*%.yaml"] = "yaml.helm-values",
    },
  },
}
local all_tools, all_parsers = {}, {}
for _, name in ipairs(names) do
  local definition = definitions[name]
  eq(keys(definition), words(fields[name]), name .. " contract fields")
  eq(keys(definition.lsp), servers[name] or {}, name .. " LSP ownership")
  eq(definition.tools or {}, tools_by_language[name] or {}, name .. " Mason tools")
  eq(definition.treesitter or {}, treesitter[name] or {}, name .. " Treesitter ownership")
  eq(definition.formatters or {}, formatters[name] or {}, name .. " formatters")
  eq(definition.buffer_options or {}, buffer_options[name] or {}, name .. " buffer options")
  eq(definition.filetypes or {}, filetypes[name] or {}, name .. " filetype aliases")
  for _, tool in ipairs(definition.tools or {}) do
    all_tools[tool] = true
  end
  for _, parser in ipairs((definition.treesitter or {}).parsers or {}) do
    all_parsers[parser] = true
  end
end
eq(
  keys(all_tools),
  words("clangd clang-format gopls lemminx lua-language-server marksman stylua yaml-language-server"),
  "complete scoped Mason baseline; no debuggers/frontend/Rust/tree-sitter-cli"
)
eq(
  keys(all_parsers),
  words("c cpp go html json lua markdown markdown_inline yaml"),
  "retained scoped parser baseline; no removed or Java/helper entries"
)
for _, name in ipairs({ "yaml", "markdown" }) do
  eq(definitions[name].lsp[servers[name][1]], {}, name .. " retains default LSP configuration")
end
eq(definitions.go.lsp.gopls, {
  settings = {
    gopls = { gofumpt = true, analyses = { unusedparams = true, unreachable = true }, staticcheck = true },
  },
}, "gopls settings")
eq(definitions.xml.lsp.lemminx, { filetypes = { "xml", "xsd", "xslt", "svg" } }, "XML excludes unknown xsl filetype")

-- 只提供被迁移回调确实需要的模拟 API；不依赖本机 runtimepath、工具链或插件安装。
local runtime_files, runtime_reads = { "/runtime/first/lua" }, 0
local notifications = {}
local buffer_name, project_root = "/fixture/project/src/main.cpp", "/fixture/repository"
local root_queries, luafiles = {}, {}
_G.vim = {
  api = {
    nvim_get_runtime_file = function(pattern, all)
      eq({ pattern, all }, { "lua", true }, "Lua runtime library query")
      runtime_reads = runtime_reads + 1
      return runtime_files
    end,
    nvim_buf_get_name = function(bufnr)
      eq(bufnr, 27, "clangd uses requested buffer")
      return buffer_name
    end,
  },
  fs = {
    root = function(fname, markers)
      root_queries[#root_queries + 1] = { fname, markers }
      return project_root
    end,
  },
  fn = {
    getcwd = function()
      return "/fixture/project"
    end,
    expand = function(pattern)
      assert(pattern == "%:p", "unexpected path expansion")
      return "/fixture/config.lua"
    end,
  },
  log = { levels = { WARN = 2, INFO = 1 } },
  notify = function(message, level)
    notifications[#notifications + 1] = { message, level }
  end,
  bo = { filetype = "lua" },
  cmd = {
    luafile = function(path)
      luafiles[#luafiles + 1] = path
    end,
  },
}
eq(runtime_reads, 0, "no early Lua runtime library read")
eq(type(definitions.lua.lsp.lua_ls), "function", "Lua server is a zero-argument factory")
local lua_config = definitions.lua.lsp.lua_ls()
eq(lua_config, {
  settings = {
    Lua = {
      runtime = { version = "LuaJIT" },
      diagnostics = { globals = { "vim", "jit" } },
      workspace = { checkThirdParty = false, library = { "/runtime/first/lua" } },
      telemetry = { enable = false },
    },
  },
}, "Lua complete settings")
runtime_files = { "/runtime/later/lua", "/plugins/lua" }
local later_config = definitions.lua.lsp.lua_ls()
eq(later_config.settings.Lua.workspace.library, runtime_files, "Lua factory reads current runtimepath")
eq(lua_config.settings.Lua.workspace.library, { "/runtime/first/lua" }, "Lua factories do not share mutable config")
eq(runtime_reads, 2, "runtime library queried only when consumed")

local clangd = definitions.c.lsp.clangd
eq(keys(clangd), { "cmd", "filetypes", "root_dir" }, "clangd configuration fields")
eq(
  clangd.cmd,
  { "clangd", "--background-index", "--clang-tidy", "--completion-style=detailed", "--header-insertion=iwyu" },
  "clangd command"
)
eq(clangd.filetypes, { "c", "cpp", "objc", "objcpp", "cuda", "proto" }, "clangd filetypes")
local chosen_roots = {}
local function on_dir(dir)
  chosen_roots[#chosen_roots + 1] = dir
end
clangd.root_dir(27, on_dir)
eq(
  root_queries,
  { { buffer_name, { ".clangd", "compile_commands.json", "build/compile_commands.json", ".git" } } },
  "clangd project markers"
)
eq(chosen_roots, { "/fixture/repository" }, "clangd detected root")
project_root = nil
clangd.root_dir(27, on_dir)
eq(chosen_roots, { "/fixture/repository", "/fixture/project" }, "clangd cwd fallback")
for _, unnamed in ipairs({ "", false }) do
  buffer_name = unnamed or nil
  clangd.root_dir(27, on_dir)
end
eq(#chosen_roots, 2, "clangd does not attach unnamed buffer")
eq(#root_queries, 2, "clangd does not search unnamed roots")

eq(definitions.lua.plugins, { { "folke/lazydev.nvim", ft = "lua", opts = {} } }, "lazydev remains Lua-only plugin spec")
eq(keys(definitions.lua.commands), { "R" }, "Lua command ownership")
local command = definitions.lua.commands.R
eq(keys(command), { "callback", "opts" }, "Lua command shape")
eq(
  command.opts,
  { force = true, desc = "执行当前磁盘 Lua 文件（非完整配置重载）" },
  "Lua command options"
)
notifications = {}
vim.bo.filetype = "text"
command.callback({})
eq(notifications, { { ":R 只能在 .lua 文件中使用", 2 } }, "Lua R rejects other filetypes")
eq(luafiles, {}, "R does not execute other filetypes")
vim.bo.filetype = "lua"
command.callback({})
eq(luafiles, { "/fixture/config.lua" }, "R executes the current disk file only")

_G.require, _G.vim = real_require, real_vim
os.execute, io.popen = real_execute, real_popen
print("PASS " .. count .. " language declaration assertions; 8 entries; no plugins/processes/full config started")
