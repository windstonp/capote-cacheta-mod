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

t.test("piles_sit_on_the_deck_anchors_and_every_seat_has_a_mesh", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local tbl
  host.enter(function(x) tbl = x end)
  fakeue.advance(ue, 3)
  t.eq(tbl.monte, { loc = { X = 12, Y = -2, Z = 80 }, rot = { Pitch = 0, Yaw = 0, Roll = 0 } })
  -- o lixo fica ao lado do monte, do lado oposto ao da vira (a DiscardAnchor fica atrás do monte e
  -- o esconde de quem joga), com o giro da DiscardAnchor
  t.eq(tbl.lixo, { loc = { X = 3.5, Y = -2, Z = 80 }, rot = { Pitch = 0, Yaw = -30, Roll = 0 } })
  t.eq(tbl.vira, { loc = { X = 17, Y = -2, Z = 79.5 }, rot = { Pitch = 0, Yaw = 0, Roll = 0 } })
  for i = 1, 4 do t.ok(tbl.seats[i].mesh ~= nil, "mesh " .. i); t.eq(tbl.seats[i].hand, nil) end
end)

t.test("meld_area_is_away_from_the_deck", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local tbl
  host.enter(function(x) tbl = x end)
  fakeue.advance(ue, 3)
  -- o monte está em +X do centro: os jogos abertos vão para -X, no plano da mesa
  t.ok(tbl.meldArea.loc.X < tbl.center.loc.X - 5, "longe do monte")
  t.eq(tbl.meldArea.loc.Z, tbl.center.loc.Z)
  t.eq(tbl.meldArea.rot, tbl.center.rot)
end)

t.test("seats_take_the_cards_pose_at_the_table_and_give_it_back", function()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local g = require("cacheta.ue.gamerefs")
  local pawns = {}
  for i = 0, 3 do pawns[i] = gm:GetControllerForSeat(i).Pawn; pawns[i][g.cardsPose.field] = 0 end
  host.enter(function() end)
  fakeue.advance(ue, 3)
  for i = 0, 3 do t.eq(pawns[i][g.cardsPose.field], g.cardsPose.value, "assento " .. i) end
  host.restorePose()
  for i = 0, 3 do t.eq(pawns[i][g.cardsPose.field], 0, "devolvido " .. i) end
end)

t.test("camera_is_the_characters_own_looking_at_the_table", function()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local g = require("cacheta.ue.gamerefs")
  host.enter(function() end)
  fakeue.advance(ue, 3)
  local pc = gm.pc
  t.ok(pc.viewTargets[#pc.viewTargets] == pc.Pawn, "vista no personagem")
  t.eq(pc.rot.Pitch, g.cameraPitch)
  -- o personagem do assento 0 está em (-100, 0) e a mesa em (0, 0): olha para +X
  t.ok(math.abs(pc.rot.Yaw) < 1e-6, "olha para o centro: " .. tostring(pc.rot.Yaw))
  t.eq(pc.seatCamera, nil)
end)
