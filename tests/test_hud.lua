local t = require("t"); local fakeue = require("fakeue")

-- HUD da Cacheta: linhas do objetivo do tutorial (status, dica, aviso) e as plaquinhas nativas dos
-- assentos, levadas para cima da mesa (acima da cabeça ficam fora da câmera do personagem).
local VISIBLE, COLLAPSED = 3, 1 -- HitTestInvisible (não pega o clique nas cartas), Collapsed

local function setup()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  local wbl = fakeue.widgetLibrary(ue)
  local gamerefs = require("cacheta.ue.gamerefs")
  ue.static[gamerefs.hud.class] = fakeue.obj({})
  local seats = {}
  for i = 0, 3 do
    local pawn = gm:GetControllerForSeat(i).Pawn
    seats[i + 1] = { xf = { loc = pawn:K2_GetActorLocation() }, mesh = pawn.Mesh, pawn = pawn, name = "?" }
  end
  local tbl = {
    seats = seats,
    center = { loc = { X = 0, Y = 0, Z = 80 } },
    cameraXf = function() return { loc = { X = -100, Y = 0, Z = 150 }, rot = { Pitch = -22, Yaw = 0, Roll = 0 } } end,
  }
  local hud = require("cacheta.ue.hud")
  hud.init(tbl)
  return ue, gm, wbl, hud
end

local function lines(wbl) return wbl.created[1], wbl.created[2], wbl.created[3] end

local SEATS = {
  { name = "Você", lives = 5, out = false, turn = true },
  { name = "Antenor", lives = 1, out = false, turn = false },
  { name = "Bete", lives = 0, out = true, turn = false },
  { name = "Menor", lives = 2, out = false, turn = false },
}

t.test("seats_fill_the_native_seat_tags", function()
  local _, gm, _, hud = setup()
  hud.seats(SEATS)
  local you, left, front, right = gm.tags[1].vm, gm.tags[2].vm, gm.tags[3].vm, gm.tags[4].vm
  t.eq(you.strings.Name, "Você"); t.eq(you.strings.partnerLabel, "5 vidas")
  t.eq(you.bools.partner, true); t.eq(you.bools.Turn, true); t.eq(you.bools.eliminated, false)
  t.eq(left.strings.Name, "Antenor"); t.eq(left.strings.partnerLabel, "1 vida"); t.eq(left.bools.Turn, false)
  t.eq(front.strings.Name, "Bete"); t.eq(front.strings.partnerLabel, "saiu da mesa"); t.eq(front.bools.eliminated, true)
  t.eq(right.strings.partnerLabel, "2 vidas")
end)

t.test("tags_move_over_the_table_in_opponent_colors_and_go_back_on_clear", function()
  local _, gm, _, hud = setup()
  local gamerefs = require("cacheta.ue.gamerefs")
  hud.seats(SEATS)
  for i, tag in ipairs(gm.tags) do
    t.ok(tag.world ~= nil, "plaquinha " .. i .. " na mesa")
    t.eq(tag.visible, true)
    t.eq(tag.vm.bools.cardShown, false)
  end
  t.eq(gm.tags[1].vm.colors.teamColor, nil) -- a sua continua com a cor do jogo
  for i = 2, 4 do t.eq(gm.tags[i].vm.colors.teamColor, gamerefs.hud.fields.opponentColor) end
  gm.tags[2].visible = false -- o jogo mexeu nela: clear devolve o que era antes do init
  hud.clear()
  for i, tag in ipairs(gm.tags) do
    t.eq(tag.RelativeLocation, { X = 0, Y = 0, Z = 40 })
    t.eq(tag.vm.strings.Name, "Bot" .. i)
    t.eq(tag.vm.strings.partnerLabel, "PARCEIRO")
    t.eq(tag.vm.bools.partner, i == 3)
    t.eq(tag.vm.bools.Turn, false)
  end
  t.eq(gm.tags[2].visible, true)
end)

t.test("status_hint_notice_fill_their_lines", function()
  local _, gm, wbl, hud = setup()
  t.eq(#wbl.created, 3)
  local status, hint, notice = lines(wbl)
  for i, w in ipairs(wbl.created) do
    t.eq(w.inViewport, true); t.eq(w.z, 20); t.eq(w.owner, gm.pc)
    t.eq(w.pos, { X = 60, Y = 120 + (i - 1) * 70 })
    t.eq(w.vis, COLLAPSED) -- vazias até ter texto
  end
  hud.status("Sua vez: compre do monte ou do lixo")
  hud.hint("Setas: escolher")
  hud.notice("Ainda não dá para bater")
  t.eq(status.text, "Sua vez: compre do monte ou do lixo"); t.eq(status.vis, VISIBLE)
  t.eq(hint.text, "Setas: escolher"); t.eq(hint.vis, VISIBLE)
  t.eq(notice.text, "Ainda não dá para bater"); t.eq(notice.vis, VISIBLE)
  hud.hint(nil)
  t.eq(hint.text, ""); t.eq(hint.vis, COLLAPSED)
end)

t.test("notice_clears_after_seconds", function()
  local ue, _, wbl, hud = setup()
  local _, _, notice = lines(wbl)
  hud.notice("Essa carta veio do lixo: descarte outra")
  fakeue.advance(ue, 2.4)
  t.eq(notice.text, "Essa carta veio do lixo: descarte outra")
  fakeue.advance(ue, 0.2)
  t.eq(notice.text, ""); t.eq(notice.vis, COLLAPSED)
  hud.notice("A")
  fakeue.advance(ue, 2)
  hud.notice("B") -- aviso novo conta do zero
  fakeue.advance(ue, 1)
  t.eq(notice.text, "B")
end)

t.test("clear_removes_the_lines", function()
  local ue, _, wbl, hud = setup()
  hud.notice("A")
  hud.clear()
  for _, w in ipairs(wbl.created) do t.eq(w.removed, true) end
  fakeue.advance(ue, 3) -- o aviso pendente não mexe na linha que saiu
  hud.status("depois")
  hud.seats(SEATS)
  hud.clear()
end)

t.test("a_failing_tag_field_is_logged_once", function()
  local ue, gm, _, hud = setup()
  for _, tag in ipairs(gm.tags) do tag.vm.fail.partnerLabel = true end
  hud.seats(SEATS)
  hud.seats(SEATS)
  local n = 0
  for _, l in ipairs(ue.logs) do if l:find("partnerLabel", 1, true) then n = n + 1 end end
  t.eq(n, 1)
  t.eq(gm.tags[2].vm.strings.Name, "Antenor") -- os outros campos continuam
end)
