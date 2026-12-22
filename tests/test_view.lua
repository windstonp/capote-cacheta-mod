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

local function viewWith(humanSeat, hudFake)
  fakeue.new()
  local events = {}
  package.loaded["cacheta.ue.cardview"] = {
    place = function(card, parent) events[#events + 1] = { kind = "place", id = card.id, parent = parent } end,
    hold = function(card) events[#events + 1] = { kind = "hold", id = card.id } end,
    aura = function(parent) events[#events + 1] = { kind = "aura", parent = parent } end,
    keepOnly = function() end,
  }
  package.loaded["cacheta.ue.sounds"] = { init = function() end, play = function() end }
  if hudFake then package.loaded["cacheta.ue.hud"] = hudFake end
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
  local function places(from)
    local n = 0
    for i = from, #events do if events[i].kind == "place" then n = n + 1 end end
    return n
  end
  local perFrame, now, seen = { places(1) }, 0, {}
  for _ = 1, 10 do
    local before = #events
    now = now + FRAME
    s:step(now)
    perFrame[#perFrame + 1] = places(before + 1)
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

-- Aura amarela na pilha em foco (a sua compra): segue o foco e some quando ele sai das pilhas.
local function lastAura(events)
  for i = #events, 1, -1 do if events[i].kind == "aura" then return events[i] end end
end

local function dealtWithLixo()
  local v, events, s = viewWith(1)
  local round = dealtRound()
  round.lixo[1] = table.remove(round.monte)
  v:roundStarted(round)
  local now = 0
  while now < 3 do now = now + FRAME; s:step(now) end
  return v, events, round
end

t.test("focused_pile_gets_the_aura_and_it_follows_the_focus", function()
  local v, events, round = dealtWithLixo()
  t.eq(lastAura(events).parent, nil) -- a rodada começa sem aura
  v:focus({ kind = "pile", pile = "monte" })
  t.eq(lastAura(events).parent, "monte")
  v:focus({ kind = "pile", pile = "lixo" })
  t.eq(lastAura(events).parent, "lixo")
  v:focus({ kind = "card", card = round.hands[1][1] })
  t.ok(lastAura(events), "aura escondida"); t.eq(lastAura(events).parent, nil)
end)

t.test("aura_goes_away_when_the_round_ends", function()
  local v, events = dealtWithLixo()
  v:focus({ kind = "pile", pile = "monte" })
  v:roundEnded({ draw = true })
  t.eq(lastAura(events).parent, nil)
end)

-- Coringa no painel de manilhas do jogo: aparece depois da distribuição e sai no fim da rodada.
-- A linha de status só cita o coringa se o painel não estiver na tela.
local function hudFake(panelWorks)
  local h = { statuses = {}, coringas = {} }
  h.status = function(text) h.statuses[#h.statuses + 1] = text end
  h.coringa = function(vira, rank)
    h.coringas[#h.coringas + 1] = vira and rank or "fora"
    return vira ~= nil and panelWorks
  end
  return setmetatable(h, { __index = function() return function() end end })
end

local function dealt(h)
  local v, _, s = viewWith(1, h)
  local round = dealtRound()
  round.coringaRank = 10
  v:roundStarted(round)
  local function run(secs) local now = s.now or 0; for _ = 1, secs * 60 do now = now + FRAME; s:step(now) end end
  return v, run
end

t.test("coringa_panel_shows_after_the_deal_and_leaves_at_round_end", function()
  local h = hudFake(true)
  local v, run = dealt(h)
  t.eq(h.coringas, {})
  run(3)
  t.eq(h.coringas, { 10 })
  v:roundEnded({ draw = true })
  t.eq(h.coringas, { 10, "fora" })
end)

t.test("status_names_the_coringa_only_without_the_panel", function()
  for _, works in ipairs({ true, false }) do
    local h = hudFake(works)
    local v, run = dealt(h)
    run(3)
    v:status("Vez de Zé", true)
    t.eq(h.statuses[#h.statuses], works and "Vez de Zé" or "Vez de Zé  ·  Coringa: 10")
    v:status("Rodada empatada")
    t.eq(h.statuses[#h.statuses], "Rodada empatada")
  end
end)

-- Online (Tarefa 8): cartas sem face (de outros, no convidado), ids que mudam e o relógio de vez.
local cards = require("cacheta.cards")
local texts = require("cacheta.texts")

local function onlineView(humanSeat)
  fakeue.new()
  local fake = { faces = {}, actors = {}, timers = {}, labels = {} }
  local made = 0
  local function touch(card)
    if not fake.actors[card.id] then made = made + 1; fake.actors[card.id] = { n = made } end
    fake.faces[card.id] = card.rank and cards.atlasIndex(card) or "verso"
  end
  package.loaded["cacheta.ue.cardview"] = {
    place = touch, hold = touch, aura = function() end,
    setFace = function(card) fake.faces[card.id] = card.rank and cards.atlasIndex(card) or "verso" end,
    rename = function(from, to) fake.actors[to], fake.actors[from] = fake.actors[from], nil; fake.faces[to], fake.faces[from] = fake.faces[from], nil end,
    keepOnly = function(ids)
      for id in pairs(fake.actors) do if not ids[id] then fake.actors[id], fake.faces[id] = nil, nil end end
    end,
  }
  package.loaded["cacheta.ue.sounds"] = { init = function() end, play = function() end }
  local h = setmetatable({
    timer = function(secs, label) fake.timers[#fake.timers + 1] = secs or "fora"; fake.labels[#fake.labels + 1] = label; return true end,
  }, { __index = function() return function() end end })
  package.loaded["cacheta.ue.hud"] = h
  package.loaded["cacheta.ue.view"] = nil
  local s = scheduler.new()
  local View = require("cacheta.ue.view")
  local seats = {}
  for i = 1, 4 do seats[i] = { mesh = {} } end
  local v = View.new({ monte = "monte", vira = "vira", lixo = "lixo", seats = seats }, {
    after = function(secs, fn) s:after(secs, fn) end, humanSeat = humanSeat,
  })
  local function run(secs) local now = s.now or 0; for _ = 1, secs * 60 do now = now + FRAME; s:step(now) end end
  return v, fake, run
end

-- Uma rodada como o convidado a vê: as mãos de quem está em hidden sem face; o monte, provisórias -1, -2...
local function publicRound(opts)
  local id, round = 0, { seats = { 1, 2, 3, 4 }, hands = {}, monte = {}, lixo = {}, turn = 1, coringaRank = 3 }
  for s = 1, 4 do
    round.hands[s] = {}
    for _ = 1, 9 do
      id = id + 1
      round.hands[s][#round.hands[s] + 1] = (opts.hidden or {})[s] and { id = id } or { id = id, rank = (id % 13) + 1, suit = "H" }
    end
  end
  id = id + 1; round.vira = { id = id, rank = 2, suit = "S" }
  for k = 1, (opts.monte or 0) do round.monte[k] = { id = -k } end
  return round
end

local function fakeMatch()
  return { players = { { name = "Você" }, { name = "Zé" }, { name = "Bete" }, { name = "Menor" } }, lives = { 5, 5, 5, 5 } }
end

t.test("hidden_cards_get_the_hidden_face_and_reveal_sets_the_real_one", function()
  local v, fake = onlineView(1)
  local r = publicRound({ hidden = { [2] = true } }); v:roundStarted(r, fakeMatch())
  local hid = r.hands[2][1].id
  t.eq(fake.faces[hid], "verso")
  v:reveal({ id = hid, rank = 7, suit = "H" }); t.eq(fake.faces[hid], cards.atlasIndex({ rank = 7, suit = "H" }))
end)

t.test("rename_moves_the_actor_to_the_new_id", function()
  local v, fake = onlineView(1); v:roundStarted(publicRound({ monte = 3 }), fakeMatch())
  local actor = fake.actors[-1]; v:rename(-1, 40); t.eq(fake.actors[40], actor); t.eq(fake.actors[-1], nil)
end)

t.test("turn_timer_reaches_the_hud", function()
  local v, fake = onlineView(1); v:roundStarted(publicRound({}), fakeMatch())
  v:turnTimer(1, 30); t.eq(fake.timers, { 30 }); t.eq(fake.labels[1], texts.yourTurn())
  v:turnTimer(2, 15); t.eq(fake.labels[2], texts.turnOf("Zé"))
  v:turnTimer(3, nil); t.eq(fake.timers, { 30, 15, "fora" })
end)

-- Revisão final: no convidado cada rodada traz ids novos (e provisórias novas no monte). As cartas da rodada
-- anterior que a nova não usa saem da mesa, em vez de ficarem nas mãos, no lixo e nos jogos.
t.test("a_new_round_keeps_only_its_own_cards", function()
  local v, fake, run = onlineView(1)
  local r1 = publicRound({ monte = 3 })
  v:roundStarted(r1, fakeMatch()); run(10)
  t.ok(fake.actors[-1] and fake.actors[1] and fake.actors[37])
  local r2 = publicRound({ monte = 2 })
  for _, hand in pairs(r2.hands) do for _, c in ipairs(hand) do c.id = c.id + 100 end end
  r2.vira.id = 200
  for k, c in ipairs(r2.monte) do c.id = -10 - k end
  v:roundStarted(r2, fakeMatch())
  t.eq(fake.actors[-1], nil); t.eq(fake.actors[1], nil); t.eq(fake.actors[37], nil)
  run(10)
  t.ok(fake.actors[101] ~= nil); t.ok(fake.actors[-11] ~= nil); t.ok(fake.actors[200] ~= nil)
end)

-- O anfitrião é o servidor: o que ele faz no personagem de outra pessoa vai para o PC dela. A mesa só
-- levanta e abaixa sozinha a mão dos bots; a de cada pessoa é do Espaço dela.
t.test("only_bots_raise_their_hands_by_themselves", function()
  fakeue.new()
  package.loaded["cacheta.ue.cardview"] = { place = function() end, hold = function() end, aura = function() end, keepOnly = function() end }
  package.loaded["cacheta.ue.sounds"] = { init = function() end, play = function() end }
  package.loaded["cacheta.ue.hud"] = setmetatable({}, { __index = function() return function() end end })
  package.loaded["cacheta.ue.view"] = nil
  local View = require("cacheta.ue.view")
  local looks, seats = {}, {}
  for i = 1, 4 do
    seats[i] = { mesh = {}, pawn = {
      IsValid = function() return true end,
      BP_OnTrucoLookingAtHandChanged = function(_, on) looks[#looks + 1] = { i, on } end,
    } }
  end
  local v = View.new({ monte = "monte", vira = "vira", lixo = "lixo", seats = seats }, {
    after = function() end, humanSeat = 1,
  })
  local function turnOf(g)
    local list = {}
    for i = 1, 4 do list[i] = { name = "p" .. i, lives = 5, out = false, turn = i == g, bot = i == 3 or i == 4 } end
    return list
  end
  v:seatsChanged(turnOf(2)); v:seatsChanged(turnOf(3)); v:seatsChanged(turnOf(2))
  t.eq(looks, { { 3, true }, { 3, false } })
end)
