local t = require("t"); local keylist = require("cacheta.keylist")

t.test("without_removes_every_copy_and_reports_it", function()
  local rest, removed = keylist.without({ "Tab", "F10", "Tilde", "F10" }, "F10")
  t.eq(rest, { "Tab", "Tilde" })
  t.eq(removed, true)
end)

t.test("without_missing_key_keeps_list", function()
  local rest, removed = keylist.without({ "Tab", "Tilde" }, "F10")
  t.eq(rest, { "Tab", "Tilde" })
  t.eq(removed, false)
end)

t.test("with_adds_once", function()
  t.eq(keylist.with({ "Tab" }, "F10"), { "Tab", "F10" })
  t.eq(keylist.with({ "Tab", "F10" }, "F10"), { "Tab", "F10" })
end)
