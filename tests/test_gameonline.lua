local t = require("t"); local fakeue = require("fakeue"); local fakeview = require("fakeview")

-- game.startOnline com a mesa, a view, o HUD, a sala e o canal falsos; diretor, partida e rede de verdade.
local RULES = { variant = "original", players = 4, turnSeconds = 15, spectators = true, seeCards = false }

local function world(opts)
  opts = opts or {}
  local ue = fakeue.new()
  local w = { sent = {}, views = {}, entered = {}, ended = {}, pauseStarts = 0, audience = opts.audience or {} }
  w.current = opts.current
  package.loaded["cacheta.ue.room"] = {
    current = function() return w.current end,
    onGame = function(fn) w.net = fn end,
  }
  package.loaded["cacheta.ue.roomnet"] = {
    send = function(peer, msg) w.sent[#w.sent + 1] = { peer = peer, msg = msg }; return true end,
    me = function() return opts.me or "1" end,
  }
  package.loaded["cacheta.ue.onlinetable"] = {
    enter = function(o, onReady, hooks) w.entered[#w.entered + 1] = { opts = o, onReady = onReady, hooks = hooks }; return true end,
    audience = function() return w.audience end,
    onLeave = function(fn) w.leave = fn end,
    release = function() w.released = (w.released or 0) + 1 end,
    endMatch = function(g) w.ended[#w.ended + 1] = g end,
    install = function() end,
  }
  package.loaded["cacheta.ue.view"] = {
    new = function(tbl, o)
      local v = fakeview.newView()
      v.opts, v.tbl = o, tbl
      v.candidates = function() return {} end
      v.dispose = function() v.disposed = true end
      v.focus, v.reorder = function() end, function() end
      v.later = function(_, secs, fn) o.after(secs, fn) end
      w.views[#w.views + 1] = v
      return v
    end,
  }
  local quiet = setmetatable({}, { __index = function() return function() end end })
  package.loaded["cacheta.ue.hud"] = quiet
  package.loaded["cacheta.ue.input"] = quiet
  package.loaded["cacheta.ue.look"] = quiet
  package.loaded["cacheta.ue.cardview"] = quiet
  package.loaded["cacheta.ue.pausemenu"] = setmetatable({ start = function() w.pauseStarts = w.pauseStarts + 1 end },
    { __index = function() return function() end end })
  package.loaded["cacheta.ue.host"] = setmetatable({ isPaused = function() return false end },
    { __index = function() return function() end end })
  package.loaded["cacheta.game"] = nil
  w.game = require("cacheta.game")
  w.game.install()
  w.ue = ue
  function w.run(secs) fakeue.advance(ue, secs) end
  function w.sentTo(peer, kind)
    local out = {}
    for _, s in ipairs(w.sent) do if s.peer == peer and (kind == nil or s.msg.t == kind) then out[#out + 1] = s.msg end end
    return out
  end
  return w
end

-- Lugares como a mesa online devolve: g = ordem da vez; com peer = gente.
local function seatsOf(list)
  local seats = {}
  for g, e in ipairs(list) do
    seats[g] = { seat = g, peer = e.peer, bot = e.peer == nil, name = e.name or ("P" .. g),
                 playerState = { PlayerId = e.id or g } }
  end
  return seats
end

local FOUR = { { peer = "1", id = 1, name = "Ana" }, { peer = "7", id = 7, name = "Zé" }, { id = -1000, name = "Bete" }, { id = -999, name = "Menor" } }

local function hosting(opts)
  local w = world(opts)
  w.game.startOnline({ role = "host", rules = (opts and opts.rules) or RULES, host = "1" })
  local e = w.entered[1]
  e.onReady({ seats = {} }, seatsOf((opts and opts.seats) or FOUR))
  return w, e
end

t.test("the_host_enters_the_table_as_host", function()
  local w = world()
  w.game.startOnline({ role = "host", rules = RULES, host = "1" })
  t.eq(w.entered[1].opts.role, "host"); t.eq(w.game.isActive(), true)
end)

t.test("the_host_sends_start_with_the_seat_and_the_order", function()
  local w = hosting()
  t.eq(w.sentTo("7", "start"), { { t = "start", seat = 2, n = 4, order = { 1, 7, -1000, -999 } } })
end)

t.test("the_match_starts_when_every_guest_is_ready", function()
  local w = hosting()
  w.run(1); t.eq(#w.sentTo("7", "v"), 0)
  w.net("7", { t = "ready" }); w.run(0.1)
  t.ok(#w.sentTo("7", "v") > 0)
  local d = w.game.debug().director
  t.eq(d.humans, { [1] = true, [2] = true }); t.eq(d.turnSeconds, 15); t.eq(d.humanSeat, 1)
  t.eq(d.match.players[2].name, "Zé"); t.eq(d.match.players[3].bot, true)
end)

t.test("a_guest_who_never_says_ready_becomes_a_bot", function()
  local w = hosting()
  w.run(21)
  local d = w.game.debug().director
  t.eq(d.active, true); t.eq(d.humans[2], nil)
end)

t.test("a_seat_that_empties_mid_match_turns_into_a_bot", function()
  local w, e = hosting()
  w.net("7", { t = "ready" }); w.run(0.1)
  e.hooks.onSeatGone(2)
  t.eq(w.game.debug().director.humans[2], nil)
end)

t.test("plays_from_a_guest_reach_the_director", function()
  local w = hosting()
  w.net("7", { t = "ready" }); w.run(0.1)
  local d = w.game.debug().director
  local called
  d.playerDraw = function(_, seat, pile) called = { seat, pile } end
  w.net("7", { t = "act", k = "draw", pile = "monte" })
  t.eq(called, { 2, "monte" })
end)

t.test("spectators_get_start_without_a_seat_and_see_cards_if_the_room_lets", function()
  local rules = {}; for k, v in pairs(RULES) do rules[k] = v end; rules.seeCards = true
  local w = hosting({ audience = { "9" }, rules = rules })
  t.eq(w.sentTo("9", "start"), { { t = "start", n = 4, order = { 1, 7, -1000, -999 } } })
  t.eq(w.game.debug().hostside.peers["9"], { seat = nil, seesAll = true })
end)

t.test("spectators_are_left_out_when_the_room_forbids_them", function()
  local rules = {}; for k, v in pairs(RULES) do rules[k] = v end; rules.spectators = false
  local w = hosting({ audience = { "9" }, rules = rules })
  t.eq(w.sentTo("9", "start"), {})
end)

t.test("the_hosts_own_view_sees_the_table_from_its_seat", function()
  local seats = { { id = -1000 }, { peer = "1", id = 1 }, { peer = "7", id = 7 }, { id = -999 } }
  local w = hosting({ seats = seats })
  w.net("7", { t = "ready" }); w.run(0.1)
  local v = w.views[1]
  t.eq(v.opts.humanSeat, 1); t.eq(w.game.debug().director.humanSeat, 2)
  local seatsMsg = v:last("seatsChanged")
  t.eq(seatsMsg.args[1][1].name, "P2")
end)

t.test("online_the_mods_pause_menu_stays_off", function()
  local w = hosting()
  t.eq(w.pauseStarts, 0)
end)

t.test("the_end_shows_the_games_end_screen_for_the_winner_and_stops", function()
  local seats = { { id = -1000 }, { peer = "1", id = 1 }, { peer = "7", id = 7 }, { id = -999 } }
  local w = hosting({ seats = seats })
  local v = w.views[1]
  v:matchOver(1, {}) -- o vencedor é você (lugar local 1 = lugar 2 da mesa)
  w.run(0.1)
  t.eq(w.ended, { 2 }); t.eq(w.game.isActive(), false)
end)

t.test("leaving_the_table_stops_the_match", function()
  local w = hosting()
  w.leave()
  t.eq(w.game.isActive(), false); t.eq(w.released, 1)
end)

t.test("a_guest_starts_on_the_hosts_start_message", function()
  local w = world({ current = { role = "guest", rules = RULES, host = "1" }, me = "7" })
  w.net("7", { t = "start", seat = 2, n = 4, order = { 1, 7, -1000, -999 } })
  t.eq(#w.entered, 0)
  w.net("1", { t = "start", seat = 2, n = 4, order = { 1, 7, -1000, -999 } })
  local e = w.entered[1]
  t.eq(e.opts, { role = "guest", mySeat = 2, order = { 1, 7, -1000, -999 } })
  e.onReady({ seats = {} }, seatsOf(FOUR))
  t.eq(w.sentTo("1", "ready"), { { t = "ready" } })
  w.net("1", { t = "v", m = "status", a = table.pack("oi") })
  t.eq(w.views[1]:last("status").args[1], "oi")
end)

t.test("guest_controls_send_plays_to_the_host", function()
  local w = world({ current = { role = "guest", rules = RULES, host = "1" }, me = "7" })
  w.net("1", { t = "start", seat = 2, n = 4, order = { 1, 7, -1000, -999 } })
  w.entered[1].onReady({ seats = {} }, seatsOf(FOUR))
  local h = w.game.debug().controls.h
  h.onDraw("monte"); h.onDiscard({ id = 40 }); h.onBater()
  t.eq(w.sentTo("1", "act"), { { t = "act", k = "draw", pile = "monte" }, { t = "act", k = "discard", id = 40 }, { t = "act", k = "bater" } })
end)

t.test("a_spectator_has_no_seat_and_no_controls", function()
  local w = world({ current = { role = "spectator", rules = RULES, host = "1" }, me = "9" })
  w.net("1", { t = "start", n = 4, order = { 1, 7, -1000, -999 } })
  local e = w.entered[1]
  t.eq(e.opts.role, "spectator"); t.eq(e.opts.mySeat, nil)
  e.onReady({ seats = {} }, seatsOf(FOUR))
  t.eq(w.views[1].opts.humanSeat, nil); t.eq(w.game.debug().controls.active, false)
end)

t.test("the_guest_stops_after_the_winner_screen", function()
  local w = world({ current = { role = "guest", rules = RULES, host = "1" }, me = "7" })
  w.net("1", { t = "start", seat = 2, n = 4, order = { 1, 7, -1000, -999 } })
  w.entered[1].onReady({ seats = {} }, seatsOf(FOUR))
  w.views[1]:matchOver(1, {}); w.run(0.1)
  t.eq(w.game.isActive(), false); t.eq(w.ended, {})
end)

t.test("a_new_truco_table_starts_the_hosts_match_once", function()
  local w = world({ current = { role = "host", rules = RULES, host = "1" } })
  w.game.watchOnline()
  w.run(0.1); t.eq(#w.entered, 0)
  local gs = fakeue.obj({ GetAddress = function() return 11 end })
  w.ue.first["CapoteTrucoGameState"] = gs
  w.run(0.1); t.eq(#w.entered, 1)
  w.game.stop(); w.run(0.1); t.eq(#w.entered, 1)
  w.ue.first["CapoteTrucoGameState"] = fakeue.obj({ GetAddress = function() return 12 end })
  w.run(0.1); t.eq(#w.entered, 2)
end)

t.test("a_guest_waits_for_start_instead_of_the_table", function()
  local w = world({ current = { role = "guest", rules = RULES, host = "1" } })
  w.game.watchOnline()
  w.ue.first["CapoteTrucoGameState"] = fakeue.obj({ GetAddress = function() return 11 end })
  w.run(0.1); t.eq(#w.entered, 0)
end)

-- No jogo, o anfitrião ficou no 2º lugar com bots nos outros: o relógio dele acabava e recomeçava na mesma
-- vez, sem o bot jogar por ele. Acabado o tempo, a vez passa adiante.
t.test("a_hosts_turn_that_times_out_moves_on_in_any_seat", function()
  local Director = require("cacheta.director")
  local turns = {}
  local begin = Director.beginTurn
  Director.beginTurn = function(self) turns[#turns + 1] = self.match.round.turn; return begin(self) end
  local seats = { { id = -1000 }, { peer = "1", id = 1 }, { id = -1001 }, { id = -999 } }
  local w = hosting({ seats = seats })
  w.run(120)
  Director.beginTurn = begin
  local afterMine = 0
  for i = 2, #turns do if turns[i - 1] == 2 and turns[i] ~= 2 then afterMine = afterMine + 1 end end
  t.ok(afterMine >= 2, "a vez saiu do anfitrião " .. afterMine .. " vez(es): " .. table.concat(turns, ","))
end)
