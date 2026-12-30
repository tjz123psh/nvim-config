-- 手动项目收藏：仅收录用户主动添加的目录，不自动扫描、不监听 DirChanged。
local M = {}

local function store_path()
  return vim.fn.stdpath("state") .. "/projects.list"
end

local function pretty_path(path)
  local home = vim.fn.expand("~")
  if path == home then
    return "~"
  end
  return (path:gsub("^" .. vim.pesc(home) .. "/", "~/"))
end

local function normalize_dir(dir)
  if type(dir) ~= "string" then
    return nil
  end
  dir = vim.trim(dir)
  if dir == "" then
    return nil
  end
  local expanded = dir:sub(1, 1) == "~" and vim.fn.expand(dir) or dir
  local normalized = vim.fs.normalize(vim.fn.fnamemodify(expanded, ":p"))
  if #normalized > 1 then
    normalized = normalized:gsub("/+$", "")
  end
  return normalized
end

local function read_saved()
  local ok, lines = pcall(vim.fn.readfile, store_path())
  if not ok then
    return {}
  end
  local dirs, seen = {}, {}
  for _, line in ipairs(lines) do
    local dir = normalize_dir(line)
    if dir and not seen[dir] then
      seen[dir] = true
      dirs[#dirs + 1] = dir
    end
  end
  return dirs
end

local function write_saved(dirs)
  local path = store_path()
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(dirs, path)
end

--- Return saved directories that currently exist on disk.
function M.list()
  local dirs = {}
  for _, dir in ipairs(read_saved()) do
    if vim.fn.isdirectory(dir) == 1 then
      dirs[#dirs + 1] = dir
    end
  end
  return dirs
end

--- Add a directory to the curated project list.
function M.add(dir)
  local normalized = normalize_dir(dir)
  if not normalized or vim.fn.isdirectory(normalized) ~= 1 then
    vim.notify("目录不存在: " .. tostring(dir), vim.log.levels.WARN)
    return false
  end
  local dirs = read_saved()
  if vim.tbl_contains(dirs, normalized) then
    vim.notify("已在项目列表中: " .. pretty_path(normalized), vim.log.levels.INFO)
    return false
  end
  table.insert(dirs, 1, normalized)
  write_saved(dirs)
  vim.notify("已加入项目列表: " .. pretty_path(normalized), vim.log.levels.INFO)
  return true
end

--- Remove a directory from the curated project list.
function M.remove(dir, opts)
  local normalized = normalize_dir(dir)
  if not normalized then
    return false
  end
  local dirs = read_saved()
  local kept, removed = {}, false
  for _, saved in ipairs(dirs) do
    if saved == normalized then
      removed = true
    else
      kept[#kept + 1] = saved
    end
  end
  if not removed then
    if not (opts and opts.silent) then
      vim.notify("不在项目列表中: " .. pretty_path(normalized), vim.log.levels.INFO)
    end
    return false
  end
  write_saved(kept)
  if not (opts and opts.silent) then
    vim.notify("已从项目列表移除: " .. pretty_path(normalized), vim.log.levels.INFO)
  end
  return true
end

function M.refresh_tree(dir)
  local snacks = package.loaded["snacks"]
  if not snacks or not snacks.picker then
    return
  end
  vim.schedule(function()
    for _, picker in ipairs(snacks.picker.get({ source = "explorer" })) do
      if picker:cwd() ~= dir then
        picker:set_cwd(dir)
        picker:find()
      end
    end
  end)
end

function M.switch(dir)
  local normalized = normalize_dir(dir)
  if not normalized or vim.fn.isdirectory(normalized) ~= 1 then
    vim.notify("项目切换失败：目录无效或不存在（" .. tostring(dir) .. "）", vim.log.levels.ERROR)
    return
  end
  vim.api.nvim_set_current_dir(normalized)
  M.refresh_tree(normalized)
end

local function build_items()
  local dirs = M.list()
  local cwd, best, best_len = normalize_dir(vim.fn.getcwd()) or vim.fn.getcwd(), nil, 0
  for i, dir in ipairs(dirs) do
    if (cwd == dir or cwd:sub(1, #dir + 1) == dir .. "/") and #dir > best_len then
      best, best_len = i, #dir
    end
  end
  local current
  if best then
    current = table.remove(dirs, best)
    table.insert(dirs, 1, current)
  end
  local items, name_width = {}, 0
  for _, dir in ipairs(dirs) do
    local name = vim.fn.fnamemodify(dir, ":t")
    local parent = pretty_path(vim.fn.fnamemodify(dir, ":h"))
    name_width = math.max(name_width, vim.fn.strdisplaywidth(name))
    items[#items + 1] = {
      text = name .. "  " .. dir,
      project_dir = dir,
      project_name = name,
      project_parent = parent,
      project_current = dir == current,
    }
  end
  return items, math.min(name_width, 24)
end

function M.show()
  local ok_lazy, lazy = pcall(require, "lazy")
  if ok_lazy then
    pcall(lazy.load, { plugins = { "snacks.nvim" } })
  end
  local ok_snacks, Snacks = pcall(require, "snacks")
  if not ok_snacks then
    vim.notify("项目列表加载失败（snacks 不可用）", vim.log.levels.ERROR)
    return
  end
  local initial_items, name_width = build_items()
  if #initial_items == 0 then
    vim.notify(
      "暂无自选项目（进入项目目录后按 <leader>fa 或执行 :ProjectAdd 添加）",
      vim.log.levels.INFO
    )
    return
  end
  local widest = 0
  for _, item in ipairs(initial_items) do
    local name = vim.fn.strdisplaywidth(item.project_name or "")
    local parent = vim.fn.strdisplaywidth(item.project_parent or "")
    local badge = item.project_current and 6 or 0
    widest = math.max(widest, 2 + math.max(name, name_width) + 2 + parent + badge)
  end
  local content = math.min(96, widest + 4, vim.o.columns - 4)
  local wide = math.min(160, math.floor(vim.o.columns * 0.8), vim.o.columns - 4)
  local window_width = math.max(40, wide, content)
  local window_rows = math.min(math.max(math.floor(vim.o.lines * 0.6), 8), vim.o.lines - 4)

  Snacks.picker.pick({
    source = "manual-projects",
    title = " 项目（Enter 切换 · dd / <C-x> 移除） ",
    finder = function()
      local items
      items, name_width = build_items()
      return items
    end,
    format = function(item)
      local name = item.project_name or vim.fn.fnamemodify(item.project_dir or "", ":t")
      local icon, icon_hl = Snacks.util.icon(name, "directory", { fallback = { dir = "󰉋 " } })
      local pad = string.rep(" ", math.max(0, name_width - vim.fn.strdisplaywidth(name)))
      local line = {
        { icon, icon_hl },
        { name, item.project_current and "SnacksPickerCurrentProject" or "SnacksPickerFile" },
        { pad .. "  ", "SnacksPickerDelim" },
        { item.project_parent or "", "SnacksPickerDir" },
      }
      if item.project_current then
        line[#line + 1] = { "  当前", "SnacksPickerCurrentBadge" }
      end
      return line
    end,
    layout = {
      preset = "picker_compact",
      backdrop = 60,
      layout = { width = window_width, height = window_rows },
    },
    actions = {
      remove_project = function(picker)
        local removed = 0
        for _, item in ipairs(picker:selected({ fallback = true })) do
          if type(item) == "table" and item.project_dir and M.remove(item.project_dir, { silent = true }) then
            removed = removed + 1
          end
        end
        if removed == 0 then
          return
        end
        if #M.list() == 0 then
          picker:close()
          vim.notify("已移除最后一项，项目列表为空", vim.log.levels.INFO)
          return
        end
        picker:refresh()
        vim.notify(string.format("已从项目列表移除 %d 项", removed), vim.log.levels.INFO)
      end,
    },
    win = {
      input = { keys = { ["<C-x>"] = { "remove_project", mode = { "n", "i" } } } },
      list = { keys = { ["dd"] = "remove_project" } },
    },
    confirm = function(picker, item)
      picker:close()
      if item ~= nil then
        M.switch(type(item) == "table" and item.project_dir or nil)
      end
    end,
  })
end

function M.setup()
  vim.api.nvim_create_user_command("Projects", function()
    M.show()
  end, { force = true, desc = "打开自选项目列表" })

  vim.api.nvim_create_user_command("ProjectAdd", function(cmd)
    local arg = vim.trim(cmd.args or "")
    if arg ~= "" then
      M.add(arg)
      return
    end
    vim.ui.input({ prompt = "添加到项目列表", default = vim.fn.getcwd(), completion = "dir" }, function(input)
      if input and vim.trim(input) ~= "" then
        M.add(input)
      end
    end)
  end, { nargs = "?", complete = "dir", force = true, desc = "把指定或当前目录加入项目列表" })

  vim.api.nvim_create_user_command("ProjectRemove", function(cmd)
    local arg = vim.trim(cmd.args or "")
    if arg ~= "" then
      M.remove(arg)
      return
    end
    local saved = read_saved()
    if #saved == 0 then
      vim.notify("暂无自选项目", vim.log.levels.INFO)
      return
    end
    vim.ui.select(saved, { prompt = "从项目列表移除" }, function(choice)
      if choice then
        M.remove(choice)
      end
    end)
  end, {
    nargs = "?",
    complete = function(lead)
      return vim.tbl_filter(function(dir)
        return vim.startswith(dir, lead)
      end, read_saved())
    end,
    force = true,
    desc = "从项目列表移除目录",
  })
end

return M
