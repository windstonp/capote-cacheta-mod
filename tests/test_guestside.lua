local t = require("t"); local fv = require("fakeview"); local seatmap = require("cacheta.net.seatmap")
local Guestside = require("cacheta.net.guestside")

-- Rodada pública como o anfitrião manda: 9 cartas por lugar, as do lugar 2 com face, monte = 5.
local function roundMsg()
  local hands, id = {}, 0
  for s = 1, 4 do
    hands[s] = {}
    for _ = 1, 9 do
      id = id + 1
      hands[s][#hands[s] + 1] = s == 2 and { id = id, rank = 5, suit = "C" } or { id = id }
    end
  end
  local pr = { seats = { 1, 2, 3, 4 }, dealer = 4, turn = 1, phase = "draw", vira = { id = 90, rank = 9, suit = "H" },
               coringaRank = 10, lixo = {}, monte = 5, hands = hands }
  return { t = "v", m = "roundStarted", a = table.pack(pr, { players = {}, lives = { 5, 5, 5, 5 } }) }
end

local function attached()
  local g = Guestside.new({ host = "H", send = function() end })
  g:receive("H", roundMsg())
  local v = fv.newView()
  g:attach(v, seatmap.new(2, 4))
  return g, v
end

t.test("messages_wait_until_the_view_is_attached", function()
  local g = Guestside.new({ host = "H", send = function() end }); local v = fv.newView()
  g:receive("H", roundMsg()); g:receive("H", { t = "v", m = "status", a = table.pack("x") })
  t.eq(#v.calls, 0)
  g:attach(v, seatmap.new(2, 4))
  t.eq(v.calls[1].name, "roundStarted"); t.eq(v:last("status").args[1], "x")
end)

t.test("the_view_gets_local_seats", function()
  local _, v = attached()
  local r = v.calls[1].args[1]
  t.eq(#r.hands[1], 9); t.ok(r.hands[1][1].rank) -- você (lugar 2) é o 1 local
  t.eq(r.turn, 4)
end)

t.test("only_the_host_can_drive_the_view", function()
  local g, v = attached()
  g:receive("X", { t = "v", m = "status", a = table.pack("x") })
  t.eq(v:count("status"), 0)
end)

t.test("unknown_view_methods_are_ignored", function()
  local g, v = attached()
  g:receive("H", { t = "v", m = "dispose", a = table.pack() })
  g:receive("H", { t = "v", m = "rename", a = table.pack(1, 2) })
  t.eq(v:count("dispose"), 0); t.eq(v:count("rename"), 0)
end)

t.test("a_hidden_monte_draw_renames_a_placeholder", function()
  local g, v = attached()
  g:receive("H", { t = "v", m = "drew", a = table.pack(3, { id = 40 }, "monte", false) })
  local rn = v:last("rename")
  t.ok(rn.args[1] < 0); t.eq(rn.args[2], 40)
  t.eq(#g.round.monte, 4); t.eq(g.round.hands[3][#g.round.hands[3]].id, 40)
  t.eq(v:last("drew").args[1], 2) -- o lugar 3 global é o 2 local
end)

t.test("a_discard_reveals_the_card", function()
  local g, v = attached()
  g:receive("H", { t = "v", m = "drew", a = table.pack(3, { id = 40 }, "monte", false) })
  g:receive("H", { t = "v", m = "discarded", a = table.pack(3, { id = 40, rank = 7, suit = "H" }) })
  local i, j
  for k, c in ipairs(v.calls) do
    if c.name == "reveal" and c.args[1].id == 40 then i = k elseif c.name == "discarded" then j = k end
  end
  t.ok(i and j and i < j)
  t.eq(g.round.lixo[#g.round.lixo].id, 40); t.eq(#g.round.hands[3], 9)
end)

t.test("a_reshuffle_turns_the_lixo_into_hidden_placeholders", function()
  local g, v = attached()
  for k = 1, 3 do
    g:receive("H", { t = "v", m = "discarded", a = table.pack(1, { id = k, rank = k, suit = "S" }) })
  end
  g.round.monte = {} -- o monte acabou
  local before = #v.calls
  g:receive("H", { t = "v", m = "drew", a = table.pack(3, { id = 500 }, "monte", true) })
  t.eq(#g.round.lixo, 1); t.eq(g.round.lixo[1].id, 3)
  t.eq(#g.round.monte, 1)
  for _, c in ipairs(g.round.monte) do t.ok(c.id < 0); t.eq(c.rank, nil) end
  local hidden = 0
  for k = before + 1, #v.calls do
    local c = v.calls[k]
    if c.name == "reveal" and c.args[1].rank == nil then hidden = hidden + 1 end
  end
  t.eq(hidden, 2)
end)

t.test("actions_are_sent_to_the_host", function()
  local out = {}
  local g = Guestside.new({ host = "H", send = function(p, m) out[#out + 1] = { p, m } end })
  g:draw("lixo"); g:discard(40); g:ready()
  t.eq(out, { { "H", { t = "act", k = "draw", pile = "lixo" } }, { "H", { t = "act", k = "discard", id = 40 } }, { "H", { t = "ready" } } })
end)

t.test("bater_is_sent_to_the_host", function()
  local out = {}
  local g = Guestside.new({ host = "H", send = function(p, m) out[#out + 1] = { p, m } end })
  g:bater()
  t.eq(out, { { "H", { t = "act", k = "bater" } } })
end)

-- Revisão final: o convidado descarta em silêncio o que não é do anfitrião, o método desconhecido, o que chega
-- antes da rodada e o que quebra ao aplicar. Tudo isso vai para o log (Review Focus 5).
t.test("dropped_messages_are_logged", function()
  local logs = {}
  local g = Guestside.new({ host = "H", send = function() end, log = function(l) logs[#logs + 1] = l end })
  g:attach(fv.newView(), seatmap.new(2, 4))
  g:receive("X", { t = "v", m = "status", a = table.pack("x") })
  g:receive("H", { t = "v", m = "drew", a = table.pack(2, { id = 1 }, "monte") })
  g:receive("H", roundMsg())
  g:receive("H", { t = "v", m = "dispose", a = table.pack() })
  g:receive("H", { t = "v", m = "drew", a = table.pack(2, 5, "monte") })
  t.eq(#logs, 4, table.concat(logs, " | "))
end)

-- A mão (Espaço) do convidado: o anfitrião, que é o servidor, segura a mão onde ele quer.
t.test("the_guest_tells_the_host_where_its_hand_is", function()
  local out = {}
  local g = Guestside.new({ host = "H", send = function(p, m) out[#out + 1] = { p, m } end })
  g:look(true); g:look(false)
  t.eq(out, { { "H", { t = "look", on = true } }, { "H", { t = "look", on = false } } })
end)
