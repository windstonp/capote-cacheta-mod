local t = require("t"); local fv = require("fakeview"); local rng = require("cacheta.rng")
local Match = require("cacheta.match"); local Director = require("cacheta.director")
local wire = require("cacheta.net.wire"); local seatmap = require("cacheta.net.seatmap")
local Hostside = require("cacheta.net.hostside"); local Guestside = require("cacheta.net.guestside")

-- Anfitrião (lugar 1, view A) e um convidado (lugar 2, view B) ligados pelo wire; 3 e 4 são bots.
local function setup(seed)
  local sch = fv.newScheduler()
  local delivered = {}
  local guest
  local host = Hostside.new({
    send = function(peer, msg)
      local bytes = wire.encode(msg)
      delivered[#delivered + 1] = wire.decode(bytes) -- cópia própria: o convidado mexe na dele
      guest:receive("H", wire.decode(bytes))
    end,
    rand = rng.new(seed + 100), after = sch.after,
  })
  guest = Guestside.new({ host = "H", send = function(_, msg) host:receive("B", wire.decode(wire.encode(msg))) end })
  local A, B = fv.newView(), fv.newView()
  guest:attach(B, seatmap.new(2, 4))
  local players = {}
  for i, name in ipairs({ "Alvesz", "Zé", "Cida", "Tião" }) do players[i] = { name = name, bot = i > 2 } end
  local m = Match.new({ players = players, rand = rng.new(seed) })
  local d = Director.new({
    match = m, after = sch.after, humanSeat = 1, humans = { [1] = true, [2] = true },
    audience = { { seat = 1, view = A }, { seat = 2, view = host:watch("B", 2, false) } },
  })
  host:bind(d)
  return { sch = sch, host = host, guest = guest, m = m, d = d, delivered = delivered, A = A, B = B }
end

-- Uma vez de um humano: compra do monte e descarta a primeira carta da mão.
local function playHumanTurn(w)
  local r = w.m.round
  if not r or r.result then return false end
  if r.turn == 1 then
    if not w.d:humanDraw("monte") then return false end
    w.sch.pump()
    if w.m.round ~= r or r.result then return true end
    w.d:humanDiscard(r.hands[1][1].id)
  elseif r.turn == 2 then
    w.guest:draw("monte")
    w.sch.pump()
    if w.m.round ~= r or r.result then return true end
    w.guest:discard(w.guest.round.hands[2][1].id)
  else
    return false
  end
  w.sch.pump()
  return true
end

t.test("a_round_played_over_the_wire_keeps_both_sides_in_step", function()
  local w = setup(11)
  w.d:start(); w.sch.pump()
  local turns = 0
  while turns < 12 and playHumanTurn(w) do turns = turns + 1 end
  t.ok(turns >= 6, turns)
  local g, r = w.guest.round, w.m.round
  t.eq(#g.lixo, #r.lixo); t.eq(#g.monte, #r.monte)
  for s = 1, 4 do t.eq(#g.hands[s], #r.hands[s]) end -- a cópia usa lugares globais
  t.eq(g.lixo[#g.lixo].rank, r.lixo[#r.lixo].rank)
end)

t.test("privacy_scan_over_a_whole_match", function()
  local w = setup(23)
  w.d:start(); w.sch.pump()
  local steps = 0
  while not w.m.over and steps < 5000 do
    steps = steps + 1
    if not playHumanTurn(w) then w.sch.pump() end
  end
  t.ok(w.m.over, "a partida acabou")
  local leaks, seen = 0, 0
  for _, msg in ipairs(w.delivered) do
    if msg.t == "v" and msg.m == "roundStarted" then
      for s, hand in pairs(msg.a[1].hands) do
        if s ~= 2 then for _, c in ipairs(hand) do seen = seen + 1; if c.rank or c.suit then leaks = leaks + 1 end end end
      end
      if type(msg.a[1].monte) ~= "number" then leaks = leaks + 1 end
    elseif msg.t == "v" and msg.m == "drew" and msg.a[1] ~= 2 and msg.a[3] == "monte" then
      seen = seen + 1
      if msg.a[2].rank or msg.a[2].suit then leaks = leaks + 1 end
    elseif msg.t == "v" and msg.m == "handChanged" and msg.a[1] ~= 2 then
      leaks = leaks + 1
    end
  end
  t.ok(seen > 0); t.eq(leaks, 0)
end)
