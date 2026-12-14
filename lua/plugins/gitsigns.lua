-- Git 行内标记：gitsigns.nvim
-- 左侧符号列显示新增/修改/删除，并支持按 hunk 暂存、回退、预览。
return {
  "lewis6991/gitsigns.nvim",
  event = { "BufReadPre", "BufNewFile" },
  opts = {
    signs = {
      add = { text = "┃" },
      change = { text = "┃" },
      delete = { text = "▁" },
      topdelete = { text = "▔" },
      changedelete = { text = "~" },
      untracked = { text = "┆" },
    },
    signs_staged = {
      add = { text = "┃" },
      change = { text = "┃" },
      delete = { text = "▁" },
      topdelete = { text = "▔" },
      changedelete = { text = "~" },
    },
    current_line_blame = false,
    attach_to_untracked = true,
    update_debounce = 200,

    on_attach = function(bufnr)
      local gs = require("gitsigns")
      local function map(mode, lhs, rhs, desc)
        vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, silent = true, desc = desc })
      end

      map("n", "]c", function()
        if vim.wo.diff then
          vim.cmd.normal({ "]c", bang = true })
        else
          gs.nav_hunk("next")
        end
      end, "下一个改动块")
      map("n", "[c", function()
        if vim.wo.diff then
          vim.cmd.normal({ "[c", bang = true })
        else
          gs.nav_hunk("prev")
        end
      end, "上一个改动块")

      map("n", "<leader>gs", gs.stage_hunk, "暂存当前改动块")
      map("n", "<leader>gr", gs.reset_hunk, "回退当前改动块")
      map("v", "<leader>gs", function()
        gs.stage_hunk({ vim.fn.line("."), vim.fn.line("v") })
      end, "暂存选中行")
      map("v", "<leader>gr", function()
        gs.reset_hunk({ vim.fn.line("."), vim.fn.line("v") })
      end, "回退选中行")
      map("n", "<leader>gS", gs.stage_buffer, "暂存整个文件")
      map("n", "<leader>gR", gs.reset_buffer, "回退整个文件")
      map("n", "<leader>gp", gs.preview_hunk, "预览改动块")
      map("n", "<leader>gb", function()
        gs.blame_line({ full = true })
      end, "查看当前行 blame")
      map("n", "<leader>gB", gs.toggle_current_line_blame, "开关行内 blame")
      map("n", "<leader>gd", gs.diffthis, "与暂存区对比")
      map("n", "<leader>gD", function()
        gs.diffthis("~")
      end, "与上次提交对比")
      map("n", "<leader>gt", gs.toggle_deleted, "开关已删行显示")
    end,
  },
}
