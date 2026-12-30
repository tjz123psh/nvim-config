-- nvim -u NONE -i NONE -n --headless -l tests/config_structure.lua
local root = vim.fn.getcwd()
package.path = root .. "/lua/?.lua;" .. root .. "/lua/?/init.lua;" .. package.path
local count = 0
local function check(ok, message)
  assert(ok, message)
  count = count + 1
end
for _, path in ipairs({
  "core/ui.lua",
  "core/input_boxes.lua",
  "core/cheatsheet.lua",
  "core/projects",
  "core/projects/init.lua",
  "plugins/project.lua",
  "neovide.lua",
  "plugins/dap/init.lua",
  "languages/shared/codelldb.lua",
  "languages/java/debug.lua",
  "languages/java/ui.lua",
  "languages/java/files.lua",
  "languages/java/project.lua",
  "languages/java/syntax.lua",
  "languages/java/terminal.lua",
  "languages/java/spring/run.lua",
  "languages/java/spring/wizard.lua",
  "languages/html/init.lua",
  "languages/css/init.lua",
  "languages/rust/init.lua",
  "languages/markdown/render.lua",
  "core/ui/neovide.lua",
  "core/ui/cheatsheet.lua",
  "core/ui/reference.lua",
  "plugins/noice.lua",
  "plugins/filetree.lua",
}) do
  check(not vim.uv.fs_stat(root .. "/lua/" .. path), "retired entry shadows new directory: " .. path)
end
for _, path in ipairs({
  "core/ui/init.lua",
  "core/ui/input.lua",
  "core/projects.lua",
  "core/movement.lua",
}) do
  check(loadfile(root .. "/lua/" .. path) ~= nil, "module syntax: " .. path)
end
require("core.projects").setup()
require("core.ui")
check(#vim.api.nvim_get_autocmds({ event = "DirChanged" }) == 0, "manual projects must not watch DirChanged")
check(not package.loaded.snacks, "shared modules do not start plugins")
local mason = assert(loadfile(root .. "/lua/plugins/mason.lua"))()
local installer = assert(loadfile(root .. "/lua/plugins/mason-tool-installer.lua"))()
check(mason.dependencies == nil, "Mason must not depend back on its tool installer")
check(installer.dependencies[1] == "williamboman/mason.nvim", "tool installer initializes Mason first")
local seen = {}
for _, path in ipairs({ "sidekick.lua", "terminal.lua" }) do
  local spec = assert(loadfile(root .. "/lua/plugins/" .. path))()
  for _, key in ipairs(spec.keys) do
    check(type(key[2]) == "function", path .. " must own the actual lazy callback")
    check(not seen[key[1]], "duplicate key: " .. key[1])
    seen[key[1]] = true
  end
end
print("PASS " .. count .. " configuration structure assertions")
vim.cmd("qa!")
