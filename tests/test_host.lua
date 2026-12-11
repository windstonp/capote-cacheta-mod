local t = require("t"); local fakeue = require("fakeue")

-- Leva o host falso até a mesa pronta.
local function seated()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local ready
  host.enter(function(tbl) ready = tbl end)
  fakeue.advance(ue, 3)
  t.ok(ready, "a mesa ficou pronta")
  return ue, host, gm
end

t.test("table_reloaded_in_same_map_is_not_our_table", function()
  local ue, host, gm = seated()
  t.eq(host.isAtTable(), true)
  -- a mesa recarrega no mesmo mapa (reiniciar pelo menu de pausa): o game mode antigo some
  gm.valid = false
  fakeue.trucoTable(ue)
  t.eq(host.isAtTable(), false)
end)

t.test("table_check_does_not_trust_first_world_found", function()
  local ue, host = seated()
  -- FindFirstOf("World") pode achar outro mundo (ex.: o de transição) com a mesa ainda de pé
  ue.first["World"] = fakeue.obj({ GetFullName = function() return "World /Temp/Untitled_1.Untitled_1" end })
  t.eq(host.isAtTable(), true)
end)
