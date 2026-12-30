-- Snacks 输入框几何尺寸（每次开窗按当前窗口宽度计算）。
local M = {}

M.max_width = 80

M.reserved = 6

function M.width()
  return math.max(30, math.min(M.max_width, vim.o.columns - M.reserved))
end

function M.center_row()
  return math.floor((vim.o.lines - 3) / 2)
end

return M
