-- 用完整用户配置运行；XDG_DATA/STATE/CACHE 必须指向隔离测试目录。
local base = assert(vim.env.NVIM_JAVA_TEST_TMP)
assert(base:match("^/tmp/nvim%-java%-"))
assert(vim.fn.stdpath("data"):match("^/tmp/nvim%-java%-"), "isolate Neovim data before running")
vim.o.columns, vim.o.lines = 180, 55
local old_clients, results = {}, {}
for _, client in ipairs(vim.lsp.get_clients()) do
  old_clients[client.id] = true
end
local function check(value, label)
  assert(value, label)
  results[#results + 1] = label
  print("OK " .. label)
end
local function wait(predicate, label, timeout)
  check(vim.wait(timeout or 30000, predicate, 30), label)
end
local function put(name, text)
  local path = base .. "/" .. name
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile(vim.split(text, "\n", { plain = true }), path)
  return path
end
local function open(path)
  vim.cmd("stopinsert")
  vim.cmd.edit(vim.fn.fnameescape(path))
  return vim.api.nvim_get_current_buf()
end
local function client_for(buf, name)
  local client
  wait(function()
    client = vim.lsp.get_clients({ bufnr = buf, name = name })[1]
    return client and client.initialized
  end, name .. " initialized", 90000)
  return client
end
local function text(buf)
  return table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
end
local ok, err = xpcall(function()
  check(
    vim.fn.exists(":JavaRun") == 0 and vim.fn.exists(":SpringBootCreate") == 0,
    "removed JavaRun/SpringBootCreate commands"
  )
  local first = put(
    "algorithm/Main.java",
    [[import java.util.Scanner;
public class Main {
  public static void main(String[] args) {
    Scanner in = new Scanner(System.in);
    System.out.println("INPUT_READY");
    int n = in.nextInt();
    int answer = n + 1;
    System.out.println("RESULT=" + answer);
  }
}]]
  )
  local a = open(first)
  local ca = client_for(a, "jdtls")
  check(ca.config.root_dir == base .. "/algorithm", "standalone LSP root is file directory")
  check(#vim.lsp.get_clients({ name = "spring-boot" }) == 0, "algorithm has no Spring language server")
  local source_line = vim.api.nvim_buf_get_lines(a, 4, 5, false)[1]
  local completion = ca:request_sync("textDocument/completion", {
    textDocument = { uri = vim.uri_from_bufnr(a) },
    position = { line = 4, character = source_line:find("println", 1, true) + 2 },
    context = { triggerKind = 1 },
  }, 10000, a)
  check(
    completion and not completion.err and vim.inspect(completion.result):find("println", 1, true),
    "Java completion offers println"
  )
  vim.cmd("edit!")
  wait(function()
    return vim.lsp.get_clients({ bufnr = a, name = "jdtls" })[1] == ca
  end, "edit reload reattaches same client")
  check(#vim.lsp.get_clients({ name = "jdtls" }) == 1, "reload does not duplicate JDTLS")

  local second =
    put("other/Main.java", 'public class Main { public static void main(String[] a) { System.out.println("OTHER"); } }')
  local b = open(second)
  local cb = client_for(b, "jdtls")
  check(cb.id ~= ca.id and cb.config.root_dir == base .. "/other", "second project gets distinct client")
  local empty = open(put("algorithm/Empty.java", ""))
  client_for(empty, "jdtls")
  check(text(empty) == "", "empty algorithm not filled with package")
  check(vim.fn.maparg("<F5>", "n", false, true).callback == nil, "Java F5 debug mapping removed")
end, debug.traceback)
for _, client in ipairs(vim.lsp.get_clients()) do
  if not old_clients[client.id] then
    client:stop(true)
  end
end
vim.wait(5000, function()
  for _, client in ipairs(vim.lsp.get_clients()) do
    if not old_clients[client.id] then
      return false
    end
  end
  return true
end, 30)
vim.fn.writefile({ vim.json.encode({ ok = ok, error = err, checks = results }) }, base .. "/runtime-result.json")
if not ok then
  io.stderr:write(tostring(err) .. "\n")
  vim.cmd("cquit 1")
end
print("PASS " .. #results .. " complete-configuration Java runtime checks; test clients/jobs stopped")
vim.cmd("qa!")
