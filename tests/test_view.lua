local t = require("t"); local fakeue = require("fakeue")
local scheduler = require("cacheta.scheduler")

-- Início da rodada: as cartas vão para o monte em lotes de até 24 por quadro (sem engasgo), na
-- ordem em que são dadas, e cada uma chega ao monte antes de ser dada.
local FRAME = 1 / 60

local function dealtRound()
  local id, round = 0, { seats = { 1, 2, 3, 4 }, hands = {}, monte = {}, lixo = {}, turn = 3 }
  local function card() id = id + 1; return { id = id } end
  for s = 1, 4 do
    round.hands[s] = {}
    for _ = 1, 9 do round.hands[s][#round.hands[s] + 1] = card() end
  end
  round.vira = card()
  for _ = 1, 67 do round.monte[#round.monte + 1] = card() end
  return round
end

local function viewWith(humanSeat)
  fakeue.new()
  local events = {}
  package.loaded["cacheta.ue.cardview"] = {
    place = function(card, parent) events[#events + 1] = { kind = "place", id = card.id, parent = parent } end,
    hold = function(card) events[#events + 1] = { kind = "hold", id = card.id } end,
  }
  package.loaded["cacheta.ue.sounds"] = { init = function() end, play = function() end }
  package.loaded["cacheta.ue.view"] = nil
  local s = scheduler.new()
  local View = require("cacheta.ue.view")
  local seats = {}
  for i = 1, 4 do seats[i] = { mesh = {} } end
  local v = View.new({ monte = "monte", vira = "vira", lixo = "lixo", seats = seats }, {
    after = function(secs, fn) s:after(secs, fn) end,
    humanSeat = humanSeat,
  })
  return v, events, s
end

t.test("round_start_places_at_most_24_cards_a_frame_and_each_once", function()
  local v, events, s = viewWith()
  local round = dealtRound()
  v:roundStarted(round)
  local perFrame, now, seen = { #events }, 0, {}
  for _ = 1, 10 do
    local before = #events
    now = now + FRAME
    s:step(now)
    local n = 0
    for i = before + 1, #events do if events[i].kind == "place" then n = n + 1 end end
    perFrame[#perFrame + 1] = n
  end
  for f, n in ipairs(perFrame) do t.ok(n <= 25, "quadro " .. f .. ": " .. n .. " cartas") end -- 24 + a vira
  for _, e in ipairs(events) do
    if e.kind == "place" then
      t.ok(not seen[e.id], "carta " .. e.id .. " posicionada duas vezes")
      seen[e.id] = true
    end
  end
  for id = 1, 104 do t.ok(seen[id], "carta " .. id .. " posicionada") end
end)

t.test("every_dealt_card_is_on_the_monte_before_it_is_dealt", function()
  local v, events, s = viewWith()
  v:roundStarted(dealtRound())
  local now = 0
  while now < 3 do now = now + FRAME; s:step(now) end
  local placed, holds = {}, 0
  for _, e in ipairs(events) do
    if e.kind == "place" then placed[e.id] = true end
    if e.kind == "hold" then
      holds = holds + 1
      t.ok(placed[e.id], "carta " .. e.id .. " dada antes de ir ao monte")
    end
  end
  t.eq(holds, 36) -- sem assento humano, os quatro recebem (modo só de bots)
end)

t.test("your_hand_in_your_order_is_on_the_monte_before_it_is_dealt", function()
  local v, events, s = viewWith(1)
  local round = dealtRound()
  v:roundStarted(round)
  local mine = {}
  for i = #round.hands[1], 1, -1 do mine[#mine + 1] = round.hands[1][i] end
  v:handChanged(1, mine) -- a sua ordem: a última carta do baralho é dada primeiro
  local now = 0
  while now < 3 do now = now + FRAME; s:step(now) end
  local placed, holds = {}, 0
  for _, e in ipairs(events) do
    if e.kind == "place" then placed[e.id] = true end
    if e.kind == "hold" then
      holds = holds + 1
      t.ok(placed[e.id], "carta " .. e.id .. " dada antes de ir ao monte")
    end
  end
  t.ok(holds >= 36, "todas as cartas dadas")
end)
