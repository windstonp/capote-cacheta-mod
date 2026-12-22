local t = require("t"); local fakeue = require("fakeue")
local texts = require("cacheta.texts"); local handshake = require("cacheta.net.handshake")
local roomrules = require("cacheta.roomrules")

local function roomWorld(opts)
  opts = opts or {}
  if opts.host then opts.me = opts.me or 1 else opts.me = opts.me or 7; opts.hostId = opts.hostId or 1 end
  local ue = fakeue.new()
  fakeue.roomScreen(ue, opts)
  local pristine = ue.panel.snapshot() -- o painel antes do mod
  local room = require("cacheta.ue.room")
  -- arquivos do canal (log e mods.txt) num lugar só do teste, nunca os do jogo
  local tmp = (os.getenv("TEMP") or ".") .. "/cacheta_room_" .. tostring(os.time()) .. "_" .. tostring(math.random(1e6))
  require("cacheta.ue.roomnet").paths = { log = tmp .. "_Cacheta.log", mods = tmp .. "_mods.txt", dir = tmp .. "_" }
  room.install()
  ue.tick()
  return ue, room, pristine
end

-- As mensagens da Cacheta que este PC mandou a id (ou ao anfitrião, no convidado), decodificadas.
local function sentTo(ue, id)
  local wire, text64 = require("cacheta.net.wire"), require("cacheta.net.text64")
  local P = require("cacheta.ue.gamerefs").net.prefix
  local out = {}
  for _, x in ipairs(ue.net.sent) do
    if x.to == (id and tostring(id) or nil) then out[#out + 1] = wire.decode(text64.decode(x.text:sub(#P + 1))) end
  end
  return out
end
local function count(list, kind) local n = 0; for _, m in ipairs(list) do if m.t == kind then n = n + 1 end end; return n end
local function write(path, text) local f = assert(io.open(path, "a")); f:write(text); f:close() end
local function gamerefs() return require("cacheta.ue.gamerefs") end

t.test("choosing_cacheta_selects_the_truco_room_underneath", function()
  local ue, room = roomWorld({ host = true, mode = "Game.Mode.Capote" })
  t.eq(room.current(), nil)
  ue.pickMode("Cacheta"); ue.tick()
  t.eq(ue.lobby.selectedMode, gamerefs().room.carrierMode); t.ok(room.current().rules)
  t.eq(room.current().role, "host"); t.eq(room.current().host, "1")
end)

t.test("the_picker_offers_cacheta_in_the_domino_space", function()
  local ue = roomWorld({ host = true })
  t.eq(ue.rulesVm.v.dominoHidden, 0); t.eq(ue.tiles.mDomino.v.Name, texts.modeTitle())
  t.eq(ue.tiles.mDomino.v.line, texts.modeLine()); t.eq(ue.tiles.mDomino.v.State, "idle")
  ue.pickMode("Cacheta")
  t.eq(ue.tiles.mDomino.v.State, "current"); t.eq(ue.tiles.mTruco.v.State, "idle")
end)

t.test("cacheta_hides_the_truco_only_settings_and_uses_its_labels", function()
  local ue = roomWorld({ host = true }); ue.pickMode("Cacheta"); ue.tick()
  for _, id in ipairs(gamerefs().room.hiddenSettings) do t.eq(ue.panel.visible(id), false, id) end
  local S = gamerefs().room.settings
  t.eq(ue.panel.value(S.variant), texts.variantOriginal())
  t.eq(ue.panel.label(S.players), texts.roomSetting("players"))
  t.eq(ue.panel.label(S.turnSeconds), texts.roomSetting("turnSeconds"))
  t.eq(ue.summary.l1.v.Hidden, 1); t.eq(ue.summary.l2.v.Hidden, 1)
end)

t.test("a_six_seat_table_goes_back_to_four", function()
  local ue, room = roomWorld({ host = true, players = 6 }); ue.pickMode("Cacheta"); ue.tick(); ue.tick()
  t.eq(ue.lobby.players, 4); t.eq(room.current().rules.players, 4)
end)

t.test("the_room_card_says_cacheta_even_after_the_game_rewrites_it", function()
  local ue = roomWorld({ host = true }); ue.pickMode("Cacheta"); ue.tick()
  t.eq(ue.roomName(), "CACHETA"); t.eq(ue.roomVm.v.modeDetail, texts.playersDetail(4))
  ue.lobby.set({ turnSeconds = 45 }); ue.tick()
  t.eq(ue.roomName(), "CACHETA"); t.eq(ue.roomVm.v.modeDetail, texts.playersDetail(4))
end)

t.test("choosing_truco_again_restores_the_panel", function()
  local ue, room = roomWorld({ host = true }); local before = ue.panel.snapshot()
  ue.pickMode("Cacheta"); ue.tick(); ue.pickMode("Truco"); ue.tick()
  t.eq(room.current(), nil)
  local after = ue.panel.snapshot()
  t.eq(after.rules.c.r1.v.Hidden, before.rules.c.r1.v.Hidden); t.eq(after.rules.c.r5.v.Label, before.rules.c.r5.v.Label)
  t.eq(after.rules.c.mTruco.v.State, "current"); t.eq(after.room.c.l1.v.Hidden, before.room.c.l1.v.Hidden)
end)

t.test("switching_to_another_game_mode_drops_cacheta", function()
  local ue, room = roomWorld({ host = true }); ue.pickMode("Cacheta"); ue.tick()
  ue.pickMode("Capote"); ue.tick()
  t.eq(room.current(), nil); t.eq(ue.tiles.mDomino.v.State, "idle")
end)

t.test("leaving_the_room_restores_the_panel", function()
  local ue, room, before = roomWorld({ host = true })
  ue.pickMode("Cacheta"); ue.tick(); ue.leaveRoom()
  t.eq(room.current(), nil)
  local after = ue.panel.snapshot()
  t.eq(after.rules.v.dominoHidden, before.rules.v.dominoHidden); t.eq(after.rules.c.mDomino.v.Name, before.rules.c.mDomino.v.Name)
  t.eq(after.rules.c.R2.v.Hidden, before.rules.c.R2.v.Hidden)
end)

t.test("a_guest_without_the_mod_blocks_the_start", function()
  local ue = roomWorld({ host = true, guests = { 7 }, names = { [7] = "Zé" } }); ue.pickMode("Cacheta")
  ue.setReady(1, true); ue.setReady(7, true); ue.tick()
  t.eq(ue.rosterMark(7), texts.noMod()); t.eq(ue.startBlocked(), true); t.ok(ue.noticeShown(texts.needMod()))
  ue.hello(7, handshake.hello()); ue.tick(); ue.tick()
  t.eq(ue.rosterMark(7), nil); ue.setReady(7, true); ue.tick(); t.eq(ue.startBlocked(), false)
  t.eq(ue.noticeShown(texts.needMod()), false)
end)

t.test("game_bots_in_the_room_need_no_mod", function()
  local ue, room = roomWorld({ host = true, bots = { -1000, -1001, -1002 }, names = { [-1000] = "Kay" } })
  ue.pickMode("Cacheta")
  ue.setReady(1, true); ue.setReady(-1000, true); ue.setReady(-1001, true); ue.setReady(-1002, true); ue.tick(); ue.tick()
  t.eq(ue.rosterMark(-1000), nil); t.eq(ue.startBlocked(), false)
  t.eq(ue.noticeShown(texts.needMod()), false)
  t.eq(room.current().peers, {})
end)

t.test("the_panel_tip_explains_cacheta_and_comes_back", function()
  local ue = roomWorld({ host = true })
  ue.pickMode("Cacheta"); ue.tick()
  t.eq(ue.rulesVm.v.tipText, texts.roomTip())
  ue.rulesVm.v.tipText = "outra dica do Truco"; ue.tick() -- o jogo reescreve ao mudar o foco
  t.eq(ue.rulesVm.v.tipText, texts.roomTip())
  ue.pickMode("Truco"); ue.tick()
  t.eq(ue.rulesVm.v.tipText, "dica do Truco")
end)

t.test("an_old_mod_is_marked_other_version", function()
  local ue = roomWorld({ host = true, guests = { 7 } }); ue.pickMode("Cacheta")
  local h = handshake.hello(); h.mod = "2.0.0"; ue.hello(7, h); ue.tick(); ue.tick()
  t.eq(ue.rosterMark(7), texts.otherVersion())
end)

t.test("rules_follow_the_lobby_values_and_reach_the_guests", function()
  local ue, room = roomWorld({ host = true, guests = { 7 } }); ue.hello(7, handshake.hello()); ue.pickMode("Cacheta"); ue.tick()
  ue.lobby.set({ players = 2, turnSeconds = 45 }); ue.tick()
  t.eq(room.current().rules, roomrules.normalize({ players = 2, turnSeconds = 45, spectators = false, seeCards = false }))
  t.eq(ue.lastSent(7), { t = "rules", rules = room.current().rules })
end)

t.test("the_host_welcomes_guests_once_cacheta_is_chosen", function()
  local ue = roomWorld({ host = true, guests = { 7 } }); ue.hello(7, handshake.hello()); ue.tick()
  t.eq(count(sentTo(ue, 7), "welcome"), 0)
  ue.pickMode("Cacheta"); ue.tick(); t.eq(ue.lastSent(7).t, "welcome")
  ue.pickMode("Truco"); ue.tick(); t.eq(ue.lastSent(7), { t = "rules", rules = false })
end)

t.test("a_late_hello_gets_its_welcome", function()
  local ue = roomWorld({ host = true, guests = { 7 } }); ue.pickMode("Cacheta"); ue.tick()
  ue.hello(7, handshake.hello()); ue.tick(); t.eq(ue.lastSent(7).t, "welcome")
end)

t.test("a_guest_answers_the_hosts_hello_and_shows_cacheta_on_welcome", function()
  local ue, room = roomWorld({ host = false }); ue.tick()
  t.eq(ue.lastSent(1), nil)
  ue.deliver(1, handshake.hello()); ue.tick()
  t.eq(ue.lastSent(1).t, "hello")
  ue.deliver(1, handshake.welcome(roomrules.normalize({}))); ue.tick()
  t.eq(room.current().role, "guest"); t.eq(room.current().host, "1"); t.ok(ue.panelShowsCacheta())
  ue.deliver(1, { t = "rules", rules = false }); ue.tick()
  t.eq(room.current(), nil); t.eq(ue.panelShowsCacheta(), false)
end)

t.test("a_guest_off_the_seats_is_a_spectator", function()
  local ue, room = roomWorld({ host = false, spectatorIds = { 7 } })
  ue.deliver(1, handshake.hello()); ue.tick()
  ue.deliver(1, handshake.welcome(roomrules.normalize({}))); ue.tick()
  t.eq(room.current().role, "spectator")
end)

t.test("a_guest_never_offers_cacheta_in_the_picker", function()
  local ue = roomWorld({ host = false }); ue.tick()
  t.eq(ue.rulesVm.v.dominoHidden, 1)
end)

t.test("the_choice_survives_the_trip_to_the_table", function()
  local ue, room = roomWorld({ host = true }); ue.pickMode("Cacheta"); ue.tick()
  ue.first["CapoteLobbyGameState"] = nil; ue.first["CapoteLobbyGameMode"] = nil
  ue.first["CapoteTrucoGameMode"] = fakeue.obj({}); ue.tick()
  t.ok(room.current() ~= nil); t.eq(room.current().role, "host")
end)

t.test("other_messages_go_to_the_game", function()
  local ue, room = roomWorld({ host = true, guests = { 7 } }); local got = {}
  room.onGame(function(peer, m) got[#got + 1] = { peer, m.t } end)
  ue.hello(7, { t = "act", what = "draw" }); ue.tick()
  t.eq(got, { { "7", "act" } })
end)

t.test("a_bar_created_with_cacheta_opens_with_cacheta_chosen", function()
  local ue, room = roomWorld({ host = true })
  t.eq(room.current(), nil)
  room.expect(true); ue.tick()
  t.ok(room.current()); t.eq(room.current().role, "host"); t.ok(ue.panelShowsCacheta())
  -- a espera vale uma vez: Truco escolhido depois não volta para a Cacheta
  ue.pickMode("Truco"); ue.tick(); ue.tick()
  t.eq(room.current(), nil)
end)

t.test("a_guest_ignores_the_wait_for_cacheta", function()
  local ue, room = roomWorld({ host = false })
  room.expect(true); ue.tick(); ue.tick()
  t.eq(room.current(), nil)
end)

-- Revisão final: quem fala primeiro é o anfitrião. Numa sala do servidor oficial (sem o mod no servidor) o
-- convidado não manda nada: antes ele mandava ServerExecRPC ao servidor do jogo a cada 5 s.
t.test("a_guest_says_nothing_to_a_host_that_never_speaks", function()
  local ue = roomWorld({ host = false })
  fakeue.advance(ue, 20)
  t.eq(#ue.net.sent, 0)
end)

t.test("the_host_greets_whoever_has_not_said_hello", function()
  local ue = roomWorld({ host = true, guests = { 7 } })
  t.eq(count(sentTo(ue, 7), "hello"), 1)
  fakeue.advance(ue, 6); t.eq(count(sentTo(ue, 7), "hello"), 2)
  ue.hello(7, handshake.hello()); fakeue.advance(ue, 12)
  t.eq(count(sentTo(ue, 7), "hello"), 2)
end)

-- O eco do log (para os testes a dois PCs): o anfitrião com "CachetaDev : 1" pede, no welcome, as linhas
-- novas do Cacheta.log de cada convidado; o convidado manda. Sem o modo dev, ninguém pede.
t.test("only_a_dev_host_asks_guests_for_their_log", function()
  local ue = roomWorld({ host = true, guests = { 7 } })
  ue.hello(7, handshake.hello()); ue.pickMode("Cacheta"); ue.tick()
  t.eq(ue.lastSent(7).t, "welcome"); t.eq(ue.lastSent(7).echo, nil)
  local ue2 = roomWorld({ host = true, guests = { 7 } })
  write(require("cacheta.ue.roomnet").paths.mods, "Cacheta : 1\nCachetaDev : 1\n")
  ue2.hello(7, handshake.hello()); ue2.pickMode("Cacheta"); ue2.tick()
  t.eq(ue2.lastSent(7).t, "welcome"); t.eq(ue2.lastSent(7).echo, true)
  os.remove(require("cacheta.ue.roomnet").paths.mods)
end)

t.test("a_guest_sends_its_log_when_the_host_asks", function()
  local ue = roomWorld({ host = false })
  local roomnet = require("cacheta.ue.roomnet")
  ue.deliver(1, handshake.hello()); ue.tick()
  ue.deliver(1, handshake.welcome(roomrules.normalize({}), true)); ue.tick()
  write(roomnet.paths.log, "linha do convidado\n"); ue.tick()
  t.eq(ue.lastSent(1), { t = "log", line = "linha do convidado" })
  os.remove(roomnet.paths.log)
end)
