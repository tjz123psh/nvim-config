-- 自动括号配对：nvim-autopairs

return {
  "windwp/nvim-autopairs",
  event = "InsertEnter",
  opts = {},
  config = function(_, opts)
    local npairs = require("nvim-autopairs")
    npairs.setup(opts)

    -- 普通回车换行插入撤销断点，避免多行连续输入后按 u 连上一行一起撤回。
    local orig_cr = npairs.autopairs_cr
    local break_seq = vim.api.nvim_replace_termcodes("<C-g>u", true, false, true)
    npairs.autopairs_cr = function(bufnr)
      local res = orig_cr(bufnr)
      if vim.bo[bufnr or 0].buftype ~= "" then
        return res
      end
      if res:sub(1, #break_seq) ~= break_seq then
        return break_seq .. res
      end
      return res
    end
  end,
}
