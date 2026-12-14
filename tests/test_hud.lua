local t = require("t"); local fakeue = require("fakeue")

-- HUD da Cacheta: linhas do objetivo do tutorial (status, dica, aviso), as plaquinhas nativas dos
-- assentos (as dos outros acima da cabeça) e o painel de manilhas do jogo mostrando o coringa.
local VISIBLE, COLLAPSED = 3, 1 -- HitTestInvisible (não pega o clique nas cartas), Collapsed

-- match = nil: a mesa offline; match = opts da mesa online falsa (fakeue.trucoMatch).
local function setup(match)
  local ue = fakeue.new()
  local gm
  if match then fakeue.trucoMatch(ue, match); gm = ue.gm else gm = fakeue.trucoTable(ue) end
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

t.test("the_others_tags_sit_right_above_their_heads", function()
  local _, gm = setup()
  for i = 2, 4 do
    local head = gm:GetControllerForSeat(i - 1).Pawn.Mesh:GetSocketLocation(FName("Head"))
    local at = gm.tags[i].world
    t.eq({ at.X, at.Y }, { head.X, head.Y })
    t.ok(at.Z > head.Z + 20 and at.Z < head.Z + 60, "altura acima da cabeça: " .. (at.Z - head.Z))
  end
end)

-- Coringa: o painel das manilhas do jogo (WBP_ManilhaPanel), com as 4 cartas do coringa e a vira.
local cards = require("cacheta.cards")

local function panelWorld(withPanel, match)
  local ue, gm, wbl, hud = setup(match)
  local P = require("cacheta.ue.gamerefs").coringaPanel
  if withPanel ~= false then ue.static[P.class] = fakeue.obj({ name = "painel" }) end
  ue.static[P.faceMaterial] = fakeue.obj({ name = "face" })
  ue.static[P.atlas] = fakeue.obj({ name = "atlas" })
  for _, s in ipairs(cards.SUITS) do
    for r = 1, 13 do
      ue.static[cards.assetPath({ rank = r, suit = s })] = fakeue.obj({ CardTag = { TagName = FName(r .. s) } })
    end
  end
  ue.static["/Script/Engine.Default__KismetMaterialLibrary"] = fakeue.obj({
    CreateDynamicMaterialInstance = function(_, _, parent)
      local m = fakeue.obj({ parent = parent, scalars = {}, textures = {} })
      m.SetScalarParameterValue = function(self, n, v) self.scalars[n:ToString()] = v end
      m.SetTextureParameterValue = function(self, n, v) self.textures[n:ToString()] = v end
      return m
    end,
  })
  ue.static["/Script/UMG.Default__WidgetLayoutLibrary"] = fakeue.obj({
    GetViewportSize = function() return { X = 2560, Y = 1440 } end,
    GetViewportScale = function() return 4 / 3 end,
  })
  return ue, wbl, hud, P
end

local function panels(wbl, P)
  local out = {}
  for _, w in ipairs(wbl.created) do if w.class == StaticFindObject(P.class) then out[#out + 1] = w end end
  return out
end
local function tagNames(list)
  local out = {}
  for i, tg in ipairs(list) do out[i] = tg.TagName:ToString() end
  return out
end

t.test("coringa_shows_in_the_games_manilha_panel", function()
  local _, wbl, hud, P = panelWorld()
  t.eq(hud.coringa({ rank = 9, suit = "C" }, 10), true)
  local w = panels(wbl, P)[1]
  t.ok(w, "painel criado")
  t.eq(w.inViewport, true)
  t.eq(w.title, "Coringas")
  t.eq(tagNames(w.shown.tags), { "10D", "10S", "10H", "10C" }) -- ♦ ♠ ♥ ♣, a ordem do Truco
  t.eq(w.shown.vira.TagName:ToString(), "9C")
  -- no canto de cima à direita, como no HUD do Truco: 35 da direita, 50 do topo, 320 × 128
  t.eq(w.size, { X = 320, Y = 128 })
  t.eq(w.pos, { X = 1920 - 35 - 320, Y = 50 })
end)

-- Online o seu lugar pode não ser o 1º (o controle do 1º pode ser um bot, e com ele o widget não nasce).
t.test("online_the_coringa_panel_belongs_to_your_own_controller", function()
  local ue, wbl, hud, P = panelWorld(true, { mine = 2 })
  t.eq(hud.coringa({ rank = 9, suit = "C" }, 10), true)
  t.ok(panels(wbl, P)[1].owner == ue.localPc, "dono = o seu controle")
end)

-- O atlas do painel é o do Truco (40 cartas, sem 8, 9 e 10): as faces vêm do atlas das cartas da mesa.
t.test("coringa_faces_come_from_the_52_card_atlas", function()
  local _, wbl, hud, P = panelWorld()
  hud.coringa({ rank = 9, suit = "C" }, 10)
  local w = panels(wbl, P)[1]
  local want = { ViraImage = 35, ManilhaImage0 = 36, ManilhaImage1 = 37, ManilhaImage2 = 38, ManilhaImage3 = 39 }
  for name, idx in pairs(want) do
    local mid = w[name].mid
    t.ok(mid, name)
    t.eq(mid.parent, StaticFindObject(P.faceMaterial))
    t.eq(mid.textures.Atlas, StaticFindObject(P.atlas))
    t.eq(mid.scalars.VerticalCards, 13)
    t.eq(mid.scalars.CardIndex, idx)
  end
end)

t.test("coringa_panel_hides_between_rounds_and_leaves_on_clear", function()
  local _, wbl, hud, P = panelWorld()
  hud.coringa({ rank = 9, suit = "C" }, 10)
  hud.coringa(nil)
  local w = panels(wbl, P)[1]
  t.eq(w.hideCount, 1)
  hud.coringa({ rank = 1, suit = "H" }, 2)
  t.eq(#panels(wbl, P), 1) -- o mesmo painel a partida toda
  t.eq(tagNames(w.shown.tags), { "2D", "2S", "2H", "2C" })
  hud.clear()
  t.eq(w.removed, true)
end)

t.test("without_the_panel_the_coringa_is_not_shown", function()
  local _, _, hud = panelWorld(false)
  t.eq(hud.coringa({ rank = 9, suit = "C" }, 10), false)
end)

-- Relógio de vez (Tarefa 8): o WBP_TurnTimer do jogo, contado pelo mod a cada segundo; sem ele, a linha
-- de status conta.
local texts = require("cacheta.texts")

local function timerWorld(works)
  local ue, _, wbl, hud = setup()
  local gamerefs = require("cacheta.ue.gamerefs")
  if works then ue.static[gamerefs.online.timer.class] = fakeue.obj({}) end
  ue.wbl = wbl
  ue.clock = { advance = function(s) fakeue.advance(ue, s) end }
  function ue.timerWidget()
    for _, w in ipairs(wbl.created) do if w.class == ue.static[gamerefs.online.timer.class] then return w end end
  end
  function ue.statusText() return wbl.created[1].text end
  return ue, hud
end

t.test("the_timer_uses_the_games_turn_timer", function()
  local ue, hud = timerWorld(true)
  t.eq(hud.timer(30, "Sua vez"), true)
  local w = ue.timerWidget()
  t.eq(w.timer.shown, 30); t.eq(w.timer.label, "Sua vez"); t.eq(w.inViewport, true)
  t.eq(w.z, require("cacheta.ue.gamerefs").online.timer.zorder)
  hud.timer(nil); t.eq(w.timer.hidden, 1)
end)

t.test("the_mod_counts_the_timer_down_each_second_and_stops_at_zero", function()
  local ue, hud = timerWorld(true)
  hud.timer(3, "Sua vez"); local w = ue.timerWidget()
  ue.clock.advance(1.01); t.eq(w.timer.updates, { 2 })
  ue.clock.advance(5); t.eq(w.timer.updates, { 2, 1, 0 })
end)

t.test("a_new_timer_restarts_the_count_on_the_same_widget", function()
  local ue, hud = timerWorld(true)
  hud.timer(30, "Sua vez"); ue.clock.advance(1.01)
  hud.timer(15, "Vez de Zé"); ue.clock.advance(1.01)
  local w = ue.timerWidget()
  t.eq(w.timer.shown, 15); t.eq(w.timer.updates, { 29, 14 })
  local n = 0
  for _, x in ipairs(ue.wbl.created) do if x == w then n = n + 1 end end
  t.eq(n, 1)
end)

t.test("a_hidden_timer_stops_counting", function()
  local ue, hud = timerWorld(true)
  hud.timer(30, "Sua vez"); hud.timer(nil); ue.clock.advance(3)
  t.eq(ue.timerWidget().timer.updates, {})
end)

t.test("without_the_turn_timer_the_status_counts", function()
  local ue, hud = timerWorld(false); hud.status("Sua vez"); t.eq(hud.timer(30), false)
  ue.clock.advance(1.01); t.eq(ue.statusText(), texts.withSeconds("Sua vez", 29))
  hud.status("Vez de Zé"); t.eq(ue.statusText(), texts.withSeconds("Vez de Zé", 29))
  hud.timer(nil); t.eq(ue.statusText(), "Vez de Zé")
end)

t.test("clear_removes_the_timer", function()
  local ue, hud = timerWorld(true)
  hud.timer(30, "Sua vez"); local w = ue.timerWidget()
  hud.clear(); t.eq(w.removed, true)
  ue.clock.advance(2); t.eq(w.timer.updates, {})
end)
