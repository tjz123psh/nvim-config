-- nvim -u NONE -i NONE -n --headless -l tests/core_workflows.lua
package.path = vim.fn.getcwd() .. "/lua/?.lua;" .. vim.fn.getcwd() .. "/lua/?/init.lua;" .. package.path
vim.g.mapleader = " "
vim.g.core_autosave = false
local checks = 0
local function check(value, message)
  assert(value, message)
  checks = checks + 1
end
local function press(keys)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "xt", false)
end
local function lines()
  return vim.api.nvim_buf_get_lines(0, 0, -1, false)
end
local function fixture(text)
  press("<Esc>")
  vim.cmd("enew!")
  vim.bo.undolevels = -1
  vim.api.nvim_buf_set_lines(0, 0, -1, false, text)
  vim.bo.undolevels = 1000
  vim.bo.filetype = "text"
  vim.bo.indentexpr, vim.bo.cindent = "", false
  vim.o.equalprg, vim.o.lisp = "", false
end
require("core.keymaps")
fixture({ "one", "  two", "    three", "four" })
vim.api.nvim_win_set_cursor(0, { 2, 2 })
press("3J")
check(vim.deep_equal(lines(), { "one", "    three", "four", "  two" }), "normal count and lower boundary")
check(vim.deep_equal(vim.api.nvim_win_get_cursor(0), { 4, 2 }), "normal cursor column")
press("3K")
check(vim.deep_equal(lines(), { "  two", "one", "    three", "four" }), "normal upper boundary")
vim.bo.modifiable = false
local before = lines()
press("J")
check(vim.deep_equal(lines(), before), "unmodifiable buffer movement is a no-op")
vim.bo.modifiable = true
for _, mode in ipairs({ "V", "v", "<C-v>", "V<C-g>" }) do
  fixture({ "aaa", "  bbb", "    ccc", "ddd" })
  vim.api.nvim_win_set_cursor(0, { 2, 2 })
  press(mode == "V<C-g>" and "Vj<C-g>J" or mode .. "jJ")
  check(vim.deep_equal(lines(), { "aaa", "ddd", "  bbb", "    ccc" }), mode .. " preserves text indentation")
  check(
    vim.fn.mode():match("[vVsS]") ~= nil or vim.fn.mode() == "\22" or vim.fn.mode() == "\19",
    mode .. " restores selection"
  )
  press("K")
  check(vim.deep_equal(lines(), { "aaa", "  bbb", "    ccc", "ddd" }), mode .. " allows consecutive movement")
end
fixture({ "a", "bb", "ccc", "d" })
vim.api.nvim_win_set_cursor(0, { 3, 1 })
press("vkJ")
check(vim.deep_equal(lines(), { "a", "d", "bb", "ccc" }), "reverse visual selection moves the intended lines")
press("<Esc>")
fixture({ "abcdef", "123456" })
vim.api.nvim_win_set_cursor(0, { 1, 4 })
press("vhhJ")
check(vim.deep_equal(lines(), { "123456", "abcdef" }), "single-line reverse selection moves line down")
check(
  vim.fn.getpos("'<")[3] == 3 and vim.fn.getpos("'>")[3] == 5,
  "single-line reverse selection keeps start column <= end column"
)
press("<Esc>")
require("core.cjk_punct")
fixture({ "，一", "二。", "三！" })
vim.cmd("2CJKPunctFix")
check(
  vim.deep_equal(lines(), { "，一", "二.", "三！" }),
  "single-address conversion does not rewrite the whole buffer"
)
vim.cmd.CJKPunctFix()
check(vim.deep_equal(lines(), { ",一", "二.", "三!" }), "default conversion covers the whole buffer")
fixture({ "（一）", "【二】", "《三》" })
vim.cmd("1,2CJKPunctFix")
check(vim.deep_equal(lines(), { "(一)", "[二]", "《三》" }), "explicit range conversion")
local enabled = vim.g.cjk_punct
vim.cmd.CJKPunct()
check(vim.g.cjk_punct ~= enabled, "punctuation toggle")
vim.cmd.CJKPunct()

-- 插入模式标点撤销断点：英文与中文标点都能切分撤销块，且保留 CJK 转换语义。
fixture({ "" })
press("ione, two<Esc>")
vim.cmd("silent undo")
check(vim.deep_equal(lines(), { "one," }), "comma creates insert undo breakpoint")
fixture({ "" })
vim.bo.filetype = "lua"
press("i你好。再见<Esc>")
check(vim.deep_equal(lines(), { "你好.再见" }), "CJK period converts in code buffer")
vim.cmd("silent undo")
check(vim.deep_equal(lines(), { "你好." }), "converted CJK punctuation keeps undo breakpoint")
fixture({ "" })
vim.bo.filetype = "markdown"
press("i你好。再见<Esc>")
check(vim.deep_equal(lines(), { "你好。再见" }), "markdown preserves fullwidth punctuation")
vim.cmd("silent undo")
check(vim.deep_equal(lines(), { "你好。" }), "markdown CJK punctuation creates undo breakpoint")

local undo_calls, hist_calls = 0, {}
local prev_snacks = package.loaded.snacks
package.loaded.snacks = {
  picker = {
    undo = function()
      undo_calls = undo_calls + 1
    end,
  },
  notifier = {
    show_history = function(opts)
      hist_calls[#hist_calls + 1] = opts or {}
    end,
  },
}
local fu_map = vim.fn.maparg("<leader>fu", "n", false, true)
check(type(fu_map.callback) == "function", "leader fu maps to lazy undo picker callback")
fu_map.callback()
check(undo_calls == 1, "leader fu opens snacks undo picker")
local he_map = vim.fn.maparg("<leader>he", "n", false, true)
local hh_map = vim.fn.maparg("<leader>hh", "n", false, true)
check(type(he_map.callback) == "function" and type(hh_map.callback) == "function", "leader he/hh map to callbacks")
he_map.callback()
hh_map.callback()
check(
  #hist_calls == 2 and hist_calls[1].filter == vim.log.levels.ERROR and hist_calls[2].filter == nil,
  "leader he/hh open filtered and full snacks notifier history"
)
package.loaded.snacks = prev_snacks

-- autopairs 普通换行断点：普通缓冲区前置 <C-g>u，已含断点或非普通缓冲区不重复/不注入。
local break_seq = vim.api.nvim_replace_termcodes("<C-g>u", true, false, true)
local already_broken = false
local fake_npairs = {
  setup = function() end,
  autopairs_cr = function()
    return already_broken and (break_seq .. "\r") or "\r"
  end,
}
local prev_npairs = package.loaded["nvim-autopairs"]
package.loaded["nvim-autopairs"] = fake_npairs
local autopairs_spec = assert(loadfile("lua/plugins/autopairs.lua"))()
autopairs_spec.config(autopairs_spec, autopairs_spec.opts)
fixture({ "" })
check(fake_npairs.autopairs_cr() == break_seq .. "\r", "autopairs CR prepends undo break in normal buffer")
already_broken = true
check(fake_npairs.autopairs_cr() == break_seq .. "\r", "autopairs CR avoids duplicate undo break")
already_broken = false
vim.bo.buftype = "prompt"
check(fake_npairs.autopairs_cr() == "\r", "autopairs CR skips undo break in non-normal buffer")
vim.bo.buftype = ""
package.loaded["nvim-autopairs"] = prev_npairs

-- 大文件豁免：> 512KB 文件关闭 Treesitter 与 foldmethod=expr，切回普通文件恢复折叠。
require("core.options")
local tmp_dir = vim.fn.tempname()
vim.fn.mkdir(tmp_dir, "p")
local big_lua = tmp_dir .. "/big.lua"
local small_lua = tmp_dir .. "/small.lua"
local big_lines = {}
for i = 1, 22000 do
  big_lines[i] = string.format("local item_%d = '0123456789abcdef'", i)
end
vim.fn.writefile(big_lines, big_lua)
vim.fn.writefile({ "local ok = true" }, small_lua)
vim.cmd.edit(vim.fn.fnameescape(big_lua))
local big_buf = vim.api.nvim_get_current_buf()
check(vim.b[big_buf].large_file == true, "large file marked on BufReadPre")
check(vim.wo.foldmethod == "manual" and vim.wo.foldexpr == "0", "large file disables expr folding")
check(vim.treesitter.highlighter.active[big_buf] == nil, "large file stops treesitter highlighter")
vim.cmd.edit(vim.fn.fnameescape(small_lua))
local small_buf = vim.api.nvim_get_current_buf()
check(vim.b[small_buf].large_file == false, "normal file not marked as large")
check(
  vim.wo.foldmethod == "expr" and vim.wo.foldexpr == "v:lua.vim.treesitter.foldexpr()",
  "switching back from large file restores treesitter folding"
)
vim.cmd("bwipeout! " .. big_buf)
vim.cmd("bwipeout! " .. small_buf)
vim.fn.delete(tmp_dir, "rf")

-- large_file 同样豁免 conform 自动保存格式化；gitsigns 选区映射不占用 snippet Select 模式。
do
  local format_spec = assert(loadfile("lua/plugins/format.lua"))()
  local conform_opts = format_spec.opts()
  local fbuf = vim.api.nvim_create_buf(false, true)
  vim.bo[fbuf].filetype = "lua"
  check(conform_opts.format_on_save(fbuf) ~= nil, "normal lua buffer formats on save")
  vim.b[fbuf].large_file = true
  check(conform_opts.format_on_save(fbuf) == nil, "large file skips format_on_save")
  vim.api.nvim_buf_delete(fbuf, { force = true })

  local gs_spec = assert(loadfile("lua/plugins/gitsigns.lua"))()
  local prev_gs = package.loaded.gitsigns
  package.loaded.gitsigns = {
    nav_hunk = function() end,
    stage_hunk = function() end,
    reset_hunk = function() end,
    stage_buffer = function() end,
    reset_buffer = function() end,
    preview_hunk = function() end,
    blame_line = function() end,
    toggle_current_line_blame = function() end,
    diffthis = function() end,
    toggle_deleted = function() end,
  }
  local gbuf = vim.api.nvim_create_buf(false, true)
  gs_spec.opts.on_attach(gbuf)
  package.loaded.gitsigns = prev_gs
  local x_lhs, s_lhs = {}, {}
  for _, m in ipairs(vim.api.nvim_buf_get_keymap(gbuf, "x")) do
    x_lhs[m.lhs] = true
  end
  for _, m in ipairs(vim.api.nvim_buf_get_keymap(gbuf, "s")) do
    s_lhs[m.lhs] = true
  end
  check(x_lhs[" gs"] and x_lhs[" gr"], "gitsigns mounts gs/gr in visual mode")
  check(not s_lhs[" gs"] and not s_lhs[" gr"], "gitsigns leaves snippet select mode clean")
  vim.api.nvim_buf_delete(gbuf, { force = true })
end

-- 插入模式光标：保持矩形方块，保留替换下划线与终端默认闪烁方块。
check(
  vim.o.guicursor == "n-v-c-sm:block,i-ci-ve:block,r-cr-o:hor20,t:block-blinkon500-blinkoff500-TermCursor",
  "insert mode uses block cursor"
)

local calls = {}
local function record(name)
  return function(...)
    calls[#calls + 1] = { name = name, args = { ... } }
  end
end
local cli = {}
for _, name in ipairs({ "toggle", "select", "send", "close", "focus" }) do
  cli[name] = record(name)
end
package.loaded["sidekick.cli"] = nil
local loaded = 0
package.preload["sidekick.cli"] = function()
  loaded = loaded + 1
  return cli
end
local sidekick = assert(loadfile("lua/plugins/sidekick.lua"))()
check(loaded == 0, "Sidekick declaration is lazy")
for _, key in ipairs(sidekick.keys) do
  key[2]()
end
check(#calls == 5 and loaded == 1, "one callback per Sidekick key")
check(calls[1].name == "toggle" and calls[4].name == "close", "hide and terminate remain different actions")
check(calls[2].args[1].filter.installed and calls[3].args[1].msg == "{this}", "Sidekick selector and context")
check(vim.deep_equal(sidekick.keys[3].mode, { "n", "x" }), "context visual mode")
check(vim.deep_equal(sidekick.keys[5].mode, { "n", "t", "i", "x" }), "focus modes")

calls = {}
package.loaded.toggleterm = { toggle = record("terminal") }
local term = assert(loadfile("lua/plugins/terminal.lua"))()
local ordinary = vim.api.nvim_get_current_win()
local float = vim.api.nvim_open_win(vim.api.nvim_create_buf(false, true), true, {
  relative = "editor",
  row = 1,
  col = 1,
  width = 20,
  height = 3,
})
term.keys[2][2]()
check(vim.api.nvim_get_current_win() == ordinary, "split action leaves a floating window first")
vim.api.nvim_win_close(float, true)
term.keys[1][2]()
vim.o.columns = 80
term.keys[3][2]()
check(
  calls[1].args[1] == 2 and calls[1].args[2] == 15 and calls[1].args[4] == "horizontal",
  "terminal two remains horizontal"
)
check(calls[2].args[1] == 1 and calls[2].args[4] == "float", "terminal one remains floating")
check(
  calls[3].args[1] == 3 and calls[3].args[2] == 36 and calls[3].args[4] == "vertical",
  "terminal three remains adaptive"
)
check(term.opts.close_on_exit == false, "finished output is retained")

-- Bootstrap failures preserve existing directories and never invoke rm.
for _, scenario in ipairs({ "ready", "missing", "broken", "clone-failed", "rename-failed", "collision" }) do
  local system, renamed, configured = {}, 0, 0
  local config
  local fake = {
    v = { shell_error = scenario == "clone-failed" and 1 or 0 },
    fn = {
      stdpath = function()
        return "/fixture"
      end,
      getpid = function()
        return 42
      end,
      system = function(args)
        system[#system + 1] = args
        return "clone output"
      end,
    },
    uv = {
      fs_stat = function(path)
        if scenario == "ready" and path:match("/init.lua$") then
          return {}
        end
        if scenario ~= "missing" and path == "/fixture/lazy/lazy.nvim" then
          return {}
        end
      end,
      fs_lstat = function()
        return scenario == "collision" and {} or nil
      end,
      fs_rename = function()
        renamed = renamed + 1
        return scenario ~= "rename-failed", "fixture error"
      end,
    },
    opt = { rtp = { prepend = function() end } },
  }
  local loader = assert(loadfile("lua/core/lazy.lua"))
  setfenv(
    loader,
    setmetatable({
      vim = fake,
      require = function(name)
        assert(name == "lazy")
        return {
          setup = function(opts)
            configured = configured + 1
            config = opts
          end,
        }
      end,
    }, { __index = _G })
  )
  local ok = pcall(loader)
  local success = scenario == "ready" or scenario == "missing" or scenario == "broken"
  check(ok == success and configured == (success and 1 or 0), "bootstrap outcome " .. scenario)
  for _, args in ipairs(system) do
    check(args[1] == "git", "bootstrap never deletes a directory")
  end
  if scenario == "broken" then
    check(renamed == 1, "incomplete installation preserved by rename")
  end
  if config then
    check(config.checker.enabled == false, "automatic update checker remains disabled")
  end
end

print("PASS " .. checks .. " core editing/lazy-action assertions")
vim.cmd("qa!")
