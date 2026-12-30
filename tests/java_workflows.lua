-- nvim -u NONE -i NONE -n --headless -l tests/java_workflows.lua
-- 验证 Java spec 保留编辑/重构键位，并移除运行/构建/模板/向导快捷键。
local root = vim.fn.getcwd()
package.path = root .. "/lua/?.lua;" .. root .. "/lua/?/init.lua;" .. package.path
vim.g.mapleader = " "
local count = 0
local function check(ok, label)
  assert(ok, label)
  count = count + 1
end

local actions_seen = {}
package.loaded["jdtls"] = setmetatable({
  start_or_attach = function()
    return 1
  end,
  build_projects = function()
    actions_seen[#actions_seen + 1] = "build_projects"
  end,
  super_implementation = function()
    actions_seen[#actions_seen + 1] = "super_implementation"
  end,
}, {
  __index = function()
    return function() end
  end,
})
package.loaded["blink.cmp"] = {
  get_lsp_capabilities = function()
    return {}
  end,
}
package.loaded["spring_boot"] = {
  java_extensions = function()
    return {}
  end,
}
package.loaded["languages.shared.lsp"] = function() end
vim.lsp.get_clients = function()
  return {}
end

local spec = require("languages.java").plugins[1]
spec.config(nil, spec.opts)
vim.cmd("enew!")
local buf = vim.api.nvim_get_current_buf()
vim.api.nvim_buf_set_name(buf, "/mock/a/App.java")
vim.bo[buf].filetype = "java"

for _, mapped in ipairs({ "<leader>ot", "gA", "<leader>mb" }) do
  check(type(vim.fn.maparg(mapped, "n", false, true).callback) == "function", "retained Java key: " .. mapped)
end
for _, removed in ipairs({
  "<F5>",
  "<leader>Jd",
  "<leader>Jr",
  "<leader>Jt",
  "<leader>JT",
  "<leader>Jg",
  "<leader>JG",
  "<leader>sr",
  "<leader>mc",
  "<leader>mt",
  "<leader>mp",
  "<leader>mi",
  "<leader>mn",
  "<leader>ml",
  "<leader>Rv",
  "<leader>RV",
  "<leader>Rc",
  "<leader>Rm",
}) do
  check(vim.fn.maparg(removed, "n", false, true).callback == nil, "removed key: " .. removed)
  check(vim.fn.maparg(removed, "x", false, true).callback == nil, "removed visual key: " .. removed)
end
vim.fn.maparg("gA", "n", false, true).callback()
vim.fn.maparg("<leader>mb", "n", false, true).callback()
check(
  vim.deep_equal(actions_seen, { "super_implementation", "build_projects" }),
  "retained Java callbacks invoke jdtls"
)

print("PASS " .. count .. " Java workflow assertions")
vim.cmd("qa!")
