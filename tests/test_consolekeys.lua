local t = require("t"); local fakeue = require("fakeue")

-- ConsoleKeys falso: array da Unreal com #, [i] e Empty (anotado).
local function inputSettings(ue, names)
  local arr = { emptied = 0 }
  for i, n in ipairs(names) do arr[i] = { KeyName = FName(n) } end
  arr.Empty = function(self) self.emptied = self.emptied + 1; for i = #self, 1, -1 do self[i] = nil end end
  ue.static["/Script/Engine.Default__InputSettings"] = fakeue.obj({ ConsoleKeys = arr })
  return arr
end

t.test("restore_without_release_leaves_console_keys_alone", function()
  local ue = fakeue.new()
  local arr = inputSettings(ue, { "Tilde", "F10" })
  local ck = require("cacheta.ue.consolekeys")
  ck.restore()
  t.eq(arr.emptied, 0)
  t.eq(ck.list(), { "Tilde", "F10" })
end)

t.test("release_then_restore_gives_f10_back", function()
  local ue = fakeue.new()
  inputSettings(ue, { "Tilde", "F10" })
  local ck = require("cacheta.ue.consolekeys")
  t.eq(ck.release("F10"), true)
  t.eq(ck.list(), { "Tilde" })
  ck.restore()
  t.eq(ck.list(), { "Tilde", "F10" })
end)
