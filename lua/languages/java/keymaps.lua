local M = {}

function M.setup(bufnr)
  local jdtls = require("jdtls")
  local function map(key, callback, desc, mode)
    vim.keymap.set(mode or "n", key, callback, { buffer = bufnr, silent = true, desc = desc })
  end
  map("<leader>ot", require("languages.shared.actions").organize_imports, "Java: 整理 import")
  map("gA", jdtls.super_implementation, "跳转到父类/接口实现")
  map("<leader>mb", jdtls.build_projects, "构建: 让 jdtls 重新导入/构建项目")
end

return M
