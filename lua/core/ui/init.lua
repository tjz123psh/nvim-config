-- 共享浮窗配色：通用浮窗与 Snacks（固定 soft 灰边色板）

local M = {}

local SOFT_HL = {
  { "SnacksTitle", { fg = "#89b4fa", bold = true } },
  { "SnacksPickerTitle", { fg = "#89b4fa", bold = true } },
  { "SnacksPickerInputTitle", { fg = "#89b4fa", bold = true } },
  { "SnacksPickerBorder", { fg = "#7f849c" } },
  { "SnacksPickerBoxBorder", { fg = "#7f849c" } },
  { "SnacksPickerListBorder", { fg = "#7f849c" } },
  { "SnacksPickerInputBorder", { fg = "#7f849c" } },
  { "SnacksPickerPrompt", { fg = "#89b4fa", bold = true } },
  { "FloatBorder", { fg = "#7f849c" } },
  { "FloatTitle", { fg = "#89b4fa", bold = true } },
  { "NormalFloat", { link = "Normal" } },
  { "SnacksInputBorder", { fg = "#7f849c" } },
  { "SnacksInputTitle", { fg = "#89b4fa", bold = true } },
  { "SnacksInputNormal", { link = "Normal" } },
  { "SnacksPickerBox", { link = "Normal" } },
  { "SnacksPickerList", { link = "Normal" } },
  { "SnacksPicker", { link = "Normal" } },
  { "SnacksPickerInput", { link = "Normal" } },
  { "SnacksPickerCursorLine", { bg = "#313244", bold = true } },
  { "SnacksPickerListCursorLine", { bg = "#313244", bold = true } },
  { "SnacksPickerInputCursorLine", { bg = "#313244", bold = true } },
  { "SnacksPickerMatch", { fg = "#f9e2af", bold = true } },
  { "SnacksPickerFile", { fg = "#cdd6f4" } },
  { "SnacksPickerDirectory", { fg = "#cdd6f4" } },
  { "SnacksPickerDir", { fg = "#7f849c" } },
  { "SnacksPickerDelim", { fg = "#585b70" } },
  { "SnacksPickerTotals", { fg = "#7f849c" } },
  { "SnacksPickerIdx", { fg = "#6c7086" } },
  { "SnacksPickerBufNr", { fg = "#6c7086" } },
  { "SnacksPickerBufFlags", { fg = "#f9e2af" } },
  { "SnacksPickerSpecial", { fg = "#89b4fa" } },
  { "SnacksPickerCurrentProject", { fg = "#89b4fa", bold = true } },
  { "SnacksPickerCurrentBadge", { fg = "#6c7086" } },
  { "SnacksPickerBackdrop", { link = "Normal" } },
}

function M.apply()
  for _, d in ipairs(SOFT_HL) do
    vim.api.nvim_set_hl(0, d[1], d[2])
  end
end

function M.setup()
  M.apply()
  local group = vim.api.nvim_create_augroup("CoreUiHighlights", { clear = true })
  vim.api.nvim_create_autocmd("UIEnter", {
    group = group,
    once = true,
    callback = M.apply,
  })
  vim.api.nvim_create_autocmd("User", {
    group = group,
    pattern = "VeryLazy",
    once = true,
    callback = M.apply,
  })
  vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = function()
      vim.schedule(M.apply)
    end,
  })
end

return M
