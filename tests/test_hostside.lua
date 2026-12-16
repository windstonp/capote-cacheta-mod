local t = require("t"); local rng = require("cacheta.rng"); local Round = require("cacheta.round")
local Hostside = require("cacheta.net.hostside")

local function fakeMatch() return { players = { { name = "A" }, { name = "B" }, { name = "C" }, { name = "D" } }, lives = { 5, 5, 5, 5 } } end
local function last(list) return list[#list] end

-- Anfitrião com a view de "B" (lugar 2) e as extras { peer, seat, seesAll }; roundStarted em todas.
local function startRound(opts)
  opts = opts or {}
  local sent = {}
  local host = Hostside.new({
    send = function(peer, msg) sent[peer] = sent[peer] or {}; table.insert(sent[peer], msg) end,
    rand = rng.new(7), after = function() end, permute = opts.permute,
  })
  local r = Round.new({ seats = { 1, 2, 3, 4 }, dealer = 4, rand = rng.new(7) })
  local view = host:watch("B", 2, false)
  local views = { view }
  for _, e in ipairs(opts.extra or {}) do views[#views + 1] = host:watch(e[1], e[2], e[3]) end
  for _, v in ipairs(views) do v:roundStarted(r, fakeMatch()) end
  return sent, host, r, view
end

local function fakeDirector()
  local d = { calls = {} }
  function d:playerDraw(seat, pile) table.insert(self.calls, { "playerDraw", seat, pile }) return true end
  function d:playerDiscard(seat, id) table.insert(self.calls, { "playerDiscard", seat, id }) return true end
  function d:playerBater(seat) table.insert(self.calls, { "playerBater", seat }) return true end
  return d
end

t.test("guest_round_has_own_hand_and_only_backs_of_others", function()
  local sent, _, r = startRound()
  local pr = sent.B[1].a[1]
  t.eq(sent.B[1].t, "v"); t.eq(sent.B[1].m, "roundStarted")
  for _, c in ipairs(pr.hands[2]) do t.ok(c.rank and c.suit) end
  for _, s in ipairs({ 1, 3, 4 }) do
    t.eq(#pr.hands[s], 9)
    for _, c in ipairs(pr.hands[s]) do t.eq(c.rank, nil); t.eq(c.suit, nil) end
  end
  t.eq(pr.monte, #r.monte); t.ok(pr.vira.rank)
end)

t.test("ids_on_the_wire_follow_the_round_permutation", function()
  local rev = function(n) local p = {}; for i = 1, n do p[i] = n + 1 - i end; return p end
  local sent, host, r = startRound({ permute = rev })
  for _, c in ipairs(r.hands[2]) do t.eq(host:wireId(c.id), 105 - c.id) end
  t.eq(sent.B[1].a[1].hands[2][1].id, 105 - r.hands[2][1].id)
end)

t.test("a_new_round_gets_a_new_permutation", function()
  local _, host, _, view = startRound()
  local before = {}
  for id = 1, 104 do before[id] = host:wireId(id) end
  view:roundStarted(Round.new({ seats = { 1, 2, 3, 4 }, dealer = 1, rand = rng.new(8) }), fakeMatch())
  local changed = 0
  for id = 1, 104 do if host:wireId(id) ~= before[id] then changed = changed + 1 end end
  t.ok(changed > 52, changed)
end)

t.test("other_draws_from_the_monte_are_hidden_lixo_draws_are_shown", function()
  local sent, _, r, view = startRound()
  view:drew(3, r.monte[#r.monte], "monte", false); t.eq(last(sent.B).a[2].rank, nil)
  view:drew(3, r.monte[#r.monte - 2], "lixo", false); t.ok(last(sent.B).a[2].rank)
  view:drew(2, r.monte[#r.monte - 1], "monte", false); t.ok(last(sent.B).a[2].rank)
end)

t.test("a_card_reshuffled_from_the_lixo_comes_back_with_a_new_id", function()
  local sent, host, r, view = startRound()
  local old = {}
  for _ = 1, 5 do -- 5 descartes públicos
    local c = table.remove(r.hands[1]); table.insert(r.lixo, c); view:discarded(1, c)
    old[host:wireId(c.id)] = true
  end
  -- o reembaralho do Round: o lixo menos o topo vira o monte; depois a compra
  local top = table.remove(r.lixo); r.monte = r.lixo; r.lixo = { top }
  view:drew(3, table.remove(r.monte), "monte", true)
  for _, c in ipairs(r.monte) do t.eq(old[host:wireId(c.id)], nil) end
  local drawn = last(sent.B).a[2]
  t.eq(drawn.rank, nil); t.eq(old[drawn.id], nil)
end)

t.test("spectators_see_backs_or_everything", function()
  local sent = startRound({ extra = { { "S", nil, false }, { "S2", nil, true } } })
  for _, c in ipairs(sent.S[1].a[1].hands[1]) do t.eq(c.rank, nil) end
  for _, c in ipairs(sent.S[1].a[1].hands[2]) do t.eq(c.rank, nil) end
  for _, c in ipairs(sent.S2[1].a[1].hands[1]) do t.ok(c.rank) end
end)

t.test("batida_melds_travel_with_faces", function()
  local sent, _, r, view = startRound()
  view:roundEnded({ seat = 3, melds = { { r.hands[3][1], r.hands[3][2], r.hands[3][3] } }, discard = r.hands[3][4] }, fakeMatch())
  local res = last(sent.B).a[1]
  for _, c in ipairs(res.melds[1]) do t.ok(c.rank) end
  t.ok(res.discard.rank); t.eq(res.seat, 3)
end)

t.test("actions_from_the_seat_owner_reach_the_director", function()
  local _, host, r = startRound(); local d = fakeDirector(); host:bind(d)
  host:receive("B", { t = "act", k = "draw", pile = "lixo" })
  t.eq(d.calls[1], { "playerDraw", 2, "lixo" })
  local c = r.hands[2][1]
  host:receive("B", { t = "act", k = "discard", id = host:wireId(c.id) })
  t.eq(d.calls[2], { "playerDiscard", 2, c.id })
end)

t.test("actions_from_unknown_peers_or_spectators_are_ignored", function()
  local _, host = startRound({ extra = { { "S", nil, false } } }); local d = fakeDirector(); host:bind(d)
  host:receive("X", { t = "act", k = "draw", pile = "monte" })
  host:receive("S", { t = "act", k = "draw", pile = "monte" })
  host:receive("B", { t = "act", k = "discard", id = 99999 })
  host:receive("B", { t = "act", k = "draw", pile = "mesa" })
  host:receive("B", { t = "v", m = "status", a = table.pack("oi") })
  t.eq(#d.calls, 0)
end)

t.test("wait_ready_goes_when_everyone_is_ready", function()
  local host = Hostside.new({ send = function() end, rand = rng.new(1), after = function() end })
  local got
  host:waitReady({ "B", "S" }, 20, function(missing) got = missing end)
  host:receive("B", { t = "ready" }); t.eq(got, nil)
  host:receive("S", { t = "ready" }); t.eq(got, {})
end)

t.test("wait_ready_times_out_with_the_missing", function()
  local fire
  local host = Hostside.new({ send = function() end, rand = rng.new(1), after = function(_, fn) fire = fn end })
  local got, calls = nil, 0
  host:waitReady({ "B", "S" }, 20, function(m) got = m; calls = calls + 1 end)
  host:receive("B", { t = "ready" }); fire()
  t.eq(got, { "S" })
  host:receive("S", { t = "ready" }); t.eq(calls, 1)
end)

t.test("a_guest_can_bater_without_a_discard", function()
  local _, host = startRound({ extra = { { "S", nil, false } } }); local d = fakeDirector(); host:bind(d)
  host:receive("B", { t = "act", k = "bater" })
  host:receive("S", { t = "act", k = "bater" })
  t.eq(d.calls, { { "playerBater", 2 } })
end)

-- Só quem tem lugar diz onde quer a mão; o valor tem de ser sim ou não.
t.test("a_seated_guest_says_where_its_hand_is", function()
  local looks = {}
  local host = Hostside.new({ send = function() end, rand = rng.new(7), after = function() end,
    onLook = function(seat, on) looks[#looks + 1] = { seat, on } end })
  host:watch("B", 2, false); host:watch("S", nil, true)
  host:receive("B", { t = "look", on = true })
  host:receive("S", { t = "look", on = true })
  host:receive("X", { t = "look", on = true })
  host:receive("B", { t = "look", on = "sim" })
  t.eq(looks, { { 2, true } })
end)
