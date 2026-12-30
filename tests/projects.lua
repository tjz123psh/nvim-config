-- Isolated manual project bookmark tests; no user state or external project plugins.
local root = vim.fn.getcwd()
package.path = root .. "/lua/?.lua;" .. root .. "/lua/?/init.lua;" .. package.path
local base = assert(vim.env.NVIM_CORE_TEST_TMP)
assert(base:match("^/tmp/nvim%-"))
assert(vim.fn.stdpath("state"):match("^/tmp/nvim%-"))
vim.fn.mkdir(base, "p")
vim.fn.mkdir(vim.fn.stdpath("state"), "p")

local count = 0
local function check(value, label)
  assert(value, label)
  count = count + 1
end

local function directory(name, marker)
  local dir = base .. "/" .. name
  vim.fn.mkdir(dir, "p")
  if marker then
    vim.fn.writefile({}, dir .. "/" .. marker)
  end
  return dir
end

local alpha = directory("alpha", "pom.xml")
local beta = directory("space project", "build.gradle")
local gamma = directory("gamma", "go.mod")
local nested = directory("alpha/nested", "pom.xml")
local transient = directory("unadded-dir", ".git")

local projects = require("core.projects")
projects.setup()

check(#vim.api.nvim_get_autocmds({ event = "DirChanged" }) == 0, "no automatic DirChanged tracking")
vim.api.nvim_set_current_dir(transient)
check(#projects.list() == 0, "entering git directory never auto-adds it to projects")

check(not projects.add(base .. "/missing-dir"), "missing directory is rejected")
check(projects.add(alpha .. "/"), "add strips trailing slash cleanly")
check(not projects.add(alpha), "duplicate project is not added twice")
check(projects.add(beta), "space-containing project adds cleanly")
check(projects.add(nested), "nested project adds cleanly")

local saved = projects.list()
check(#saved == 3 and saved[1] == nested and saved[2] == beta and saved[3] == alpha, "newest manually added first")

local vanished = directory("vanished")
check(projects.add(vanished), "temporary directory added")
vim.fn.delete(vanished, "rf")
check(not vim.tbl_contains(projects.list(), vanished), "list skips removed directories on disk")
local store_lines = vim.fn.readfile(vim.fn.stdpath("state") .. "/projects.list")
check(vim.tbl_contains(store_lines, vanished), "listing does not erase unmounted/missing paths from disk")
check(projects.remove(vanished), "remove can delete a path even if directory no longer exists")
check(not projects.remove(vanished), "removing absent entry returns false")

vim.api.nvim_set_current_dir(gamma)
vim.cmd("ProjectAdd .")
check(projects.list()[1] == gamma, "ProjectAdd accepts relative path and expands to cwd")
vim.cmd("ProjectRemove " .. vim.fn.fnameescape(gamma))
check(not vim.tbl_contains(projects.list(), gamma), "ProjectRemove deletes given path")

local tree_calls = 0
local fake_explorer = {
  current_cwd = alpha,
  cwd = function(self)
    return self.current_cwd
  end,
  set_cwd = function(self, dir)
    self.current_cwd = dir
  end,
  find = function()
    tree_calls = tree_calls + 1
  end,
}

local captured
package.loaded.lazy = { load = function() end }
package.loaded.snacks = {
  picker = {
    pick = function(opts)
      captured = opts
    end,
    get = function(filter)
      if filter and filter.source == "explorer" then
        return { fake_explorer }
      end
      return {}
    end,
  },
  util = {
    icon = function()
      return "dir", "Directory"
    end,
  },
}

vim.api.nvim_set_current_dir(nested)
projects.show()
check(captured and captured.source == "manual-projects", "dedicated manual picker source")
check(captured.layout.preset == "picker_compact", "project list keeps compact preset")
check(captured.layout.backdrop == 60, "project list keeps backdrop")
local layout = captured.layout.layout
check(
  layout.height == math.min(math.max(math.floor(vim.o.lines * 0.6), 8), vim.o.lines - 4),
  "project box height follows window"
)
local wide = math.min(160, math.floor(vim.o.columns * 0.8), vim.o.columns - 4)
check(layout.width >= wide and layout.width <= math.min(160, vim.o.columns - 4), "project box follows window width")

local items = captured.finder()
check(items[1].project_dir == nested and items[1].project_current, "longest matching root is pinned and marked")
check(captured.win.input.keys["<C-x>"][1] == "remove_project", "picker input supports <C-x> remove")
check(captured.win.list.keys["dd"] == "remove_project", "picker list supports dd remove")

local closed = 0
captured.confirm({
  close = function()
    closed = closed + 1
  end,
}, nil)
check(closed == 1 and vim.fn.getcwd() == nested, "empty confirmation does not change cwd")
captured.confirm({
  close = function()
    closed = closed + 1
  end,
}, { project_dir = beta })
check(closed == 2 and vim.fn.getcwd() == beta, "space-containing project switches cwd cleanly")
check(vim.wait(1000, function()
  return fake_explorer.current_cwd == beta
end, 10) and tree_calls == 1, "explorer follows confirmed project once")

local refreshed = 0
local fake_picker = {
  selected = function()
    return { { project_dir = beta } }
  end,
  refresh = function()
    refreshed = refreshed + 1
  end,
  close = function()
    closed = closed + 1
  end,
}
captured.actions.remove_project(fake_picker)
check(refreshed == 1 and not vim.tbl_contains(projects.list(), beta), "picker action removes project and refreshes")

local remainder = projects.list()
fake_picker.selected = function()
  local targets = {}
  for _, dir in ipairs(remainder) do
    targets[#targets + 1] = { project_dir = dir }
  end
  return targets
end
local closes_before = closed
captured.actions.remove_project(fake_picker)
check(closed == closes_before + 1 and #projects.list() == 0, "removing last entries closes picker cleanly")

print("PASS " .. count .. " isolated manual project assertions")
vim.cmd("qa!")
