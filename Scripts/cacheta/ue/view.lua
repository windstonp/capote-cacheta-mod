--[[
  View da Cacheta na mesa do bar: implementa a interface que o Director chama (Tarefa 7).
  Cada método que anima devolve quantos segundos a animação leva.
]]
local cardview = require("cacheta.ue.cardview")
local hud = require("cacheta.ue.hud")
local handfan = require("cacheta.handfan")
local gamerefs = require("cacheta.ue.gamerefs")
local sounds = require("cacheta.ue.sounds")
local handorder = require("cacheta.handorder")
local texts = require("cacheta.texts")
local log = require("cacheta.ue.log")

local DEAL_STEP, DEAL_EXTRA = 0.05, 0.5
local DEAL_MOVE = 0.3
local MOVE = 0.35
local RELAYOUT = 0.25
local ROUND_END, MATCH_OVER = 3.0, 5.0
local DRAWN_ROUND = 2.0
local STACK = 0.04            -- cm entre cartas empilhadas
local PLACE_PER_STEP = 24     -- cartas posicionadas por quadro no início da rodada (sem engasgo)
local PILE_LIFT = 1           -- cm acima da pilha (a carta do topo da pilha em foco)
local FOCUS_MOVE = 0.12
-- Jogos abertos na mesa no fim da rodada (tbl.meldArea): cartas sobrepostas mostrando o canto.
local MELD_STEP_X, MELD_STEP_Y = 3.2, 9
local DEAL_SOUND_EVERY = 3
local HAND = gamerefs.hand
-- Na mão, a face fica para quem segura: das mãos dos bots você vê o verso.
local FACE_TO_HOLDER = true

local View = {}
View.__index = View

local ZERO_ROT = { Pitch = 0, Yaw = 0, Roll = 0 }
-- Aura da pilha em foco: logo abaixo da primeira carta (que fica a STACK da base).
local AURA_POSE = { loc = { X = 0, Y = 0, Z = STACK - 0.05 }, rot = ZERO_ROT }

local function noop() end

-- opts = { humanSeat = integer|nil, after = fun(seconds, fn), onHand = fun(order)?, onTurn = fun(turn)? }
-- onHand recebe a sua mão na ordem escolhida; onTurn recebe a fase da sua vez.
function View.new(tbl, opts)
  local self = setmetatable({
    tbl = tbl,
    humanSeat = opts.humanSeat,
    after = opts.after,
    onHand = opts.onHand or noop,
    onTurn = opts.onTurn or noop,
    round = nil,
    humanOrder = {},
    focused = nil,      -- carta da sua mão em foco
    focusedPile = nil,  -- "monte" | "lixo" em foco
    dealing = false,
    looking = {},       -- assento do bot -> olhando as cartas
    alive = true,
    token = 0,
  }, View)
  sounds.init(tbl.deck)
  return self
end

-- Agenda fn só se a view continuar viva e no mesmo "lote" (token).
function View:later(seconds, fn)
  local token = self.token
  self.after(seconds, function()
    if self.alive and self.token == token then fn() end
  end)
end

function View:dispose()
  for seat, on in pairs(self.looking) do
    if on then pcall(self.botLook, self, seat, false) end
  end
  self.alive = false
  self.token = self.token + 1
end

-- O bot levanta a mão para olhar as cartas (o evento do personagem, como o Espaço do Truco).
function View:botLook(seat, on)
  if (self.looking[seat] or false) == on then return end
  self.looking[seat] = on
  local pawn = self.tbl.seats[seat].pawn
  if pawn and pawn:IsValid() then pawn[gamerefs.lookEvent](pawn, on) end
end

-- Layouts ----------------------------------------------------------------------

local function stacked(k, yaw)
  return { loc = { X = 0, Y = 0, Z = k * STACK }, rot = { Pitch = 0, Yaw = yaw or 0, Roll = 0 } }
end

local function jitter(card) return ((card.id * 37) % 11 - 5) * 1.5 end

-- Lugar da k-ésima carta de uma pilha de n; a do topo sobe se a pilha está em foco.
function View:pileSlot(pile, k, n, yaw)
  local x = stacked(k, yaw)
  if self.focusedPile == pile and k == n then x.loc.Z = x.loc.Z + PILE_LIFT end
  return x
end

function View:layoutMonte(seconds)
  local monte = self.round.monte
  for k, c in ipairs(monte) do cardview.place(c, self.tbl.monte, self:pileSlot("monte", k, #monte), false, seconds) end
end

function View:layoutLixo(seconds)
  local lixo = self.round.lixo
  for k, c in ipairs(lixo) do
    cardview.place(c, self.tbl.lixo, self:pileSlot("lixo", k, #lixo, jitter(c)), true, seconds)
  end
end

-- Só as cartas do topo (o foco mudou).
function View:layoutPileTops(seconds)
  local monte, lixo = self.round.monte, self.round.lixo
  local m, l = monte[#monte], lixo[#lixo]
  if m then cardview.place(m, self.tbl.monte, self:pileSlot("monte", #monte, #monte), false, seconds) end
  if l then cardview.place(l, self.tbl.lixo, self:pileSlot("lixo", #lixo, #lixo, jitter(l)), true, seconds) end
end

-- Uma carta na mão do personagem do assento, no lugar i de um leque de n.
function View:hold(seat, card, slot, seconds)
  cardview.hold(card, self.tbl.seats[seat].mesh, HAND.socket, slot, FACE_TO_HOLDER, seconds)
end

function View:humanSlot(i, n)
  local x = handfan.slots(n, HAND)[i]
  local c = self.humanOrder[i]
  if self.focused and c and c.id == self.focused.id then x = handfan.lifted(x, HAND) end
  return x
end

function View:layoutHuman(seconds)
  local n = #self.humanOrder
  for i, c in ipairs(self.humanOrder) do self:hold(self.humanSeat, c, self:humanSlot(i, n), seconds) end
end

-- No modo só de bots o assento 1 também é um bot (as cartas na mão do seu personagem).
function View:layoutBot(seat, seconds)
  local hand = self.round.hands[seat]
  if not hand then return end
  local slots = handfan.slots(#hand, HAND)
  for i, c in ipairs(hand) do self:hold(seat, c, slots[i], seconds) end
end

function View:layoutSeat(seat, seconds)
  if seat == self.humanSeat then self:layoutHuman(seconds) else self:layoutBot(seat, seconds) end
end

-- Foco e ordem da mão ------------------------------------------------------------------

-- focus = { kind = "card", card } | { kind = "pile", pile } | nil: a carta em foco sobe no leque;
-- a pilha em foco sobe a carta do topo.
function View:focus(f)
  local card = f and f.kind == "card" and f.card or nil
  local pile = f and f.kind == "pile" and f.pile or nil
  local cardChanged = (self.focused and self.focused.id) ~= (card and card.id)
  local pileChanged = self.focusedPile ~= pile
  self.focused, self.focusedPile = card, pile
  if not self.round or self.dealing then return end
  if cardChanged then self:layoutHuman(FOCUS_MOVE) end
  if pileChanged then
    self:layoutPileTops(FOCUS_MOVE)
    self:showAura()
  end
end

-- A aura amarela fica na pilha em foco (a sua compra); sem pilha em foco, some.
function View:showAura()
  local pile = self.focusedPile
  cardview.aura(pile and self.tbl[pile] or nil, AURA_POSE)
end

-- Leva uma carta da sua mão para a posição toIndex. Ignorado enquanto distribui.
function View:reorder(cardId, toIndex)
  if not self.round or self.dealing then return end
  self.humanOrder = handorder.move(self.humanOrder, cardId, toIndex)
  self:layoutHuman(FOCUS_MOVE)
  self.onHand(self.humanOrder)
end

-- Alvos clicáveis, do topo para baixo: sua mão (da direita para a esquerda), lixo, monte.
function View:candidates()
  local list = {}
  if not self.round or self.dealing then return list end
  for i = #self.humanOrder, 1, -1 do
    local c = self.humanOrder[i]
    list[#list + 1] = { card = c, target = { kind = "card", card = c } }
  end
  local lixo, monte = self.round.lixo, self.round.monte
  if #lixo > 0 then list[#list + 1] = { card = lixo[#lixo], target = { kind = "pile", pile = "lixo" } } end
  if #monte > 0 then list[#list + 1] = { card = monte[#monte], target = { kind = "pile", pile = "monte" } } end
  return list
end

-- Interface View -------------------------------------------------------------------

function View:roundStarted(round, match)
  self.token = self.token + 1
  self.round = round
  if type(match) == "table" then self.match = match end
  self.focused, self.focusedPile = nil, nil
  self:showAura()
  self.humanOrder = {}
  self.dealing = true
  -- a distribuição é uma a uma, em rodízio a partir de quem vem depois do carteador
  local order, n = {}, #round.hands[round.seats[1]]
  local start = 1
  for i, s in ipairs(round.seats) do if s == round.turn then start = i end end
  for j = 1, n do
    for t = 0, #round.seats - 1 do
      local seat = round.seats[(start - 1 + t) % #round.seats + 1]
      order[#order + 1] = { seat = seat, j = j }
    end
  end

  -- todas as cartas vão para o monte, de costas: primeiro as que serão dadas, na ordem em que saem
  -- (por baixo do monte até serem dadas), depois as do monte, já no lugar delas; até PLACE_PER_STEP
  -- por quadro. A primeira é dada no quadro seguinte e as de cada lote novo bem depois do lote chegar.
  -- A vira fica de frente na âncora dela.
  local queue = {}
  for k, o in ipairs(order) do queue[#queue + 1] = { card = round.hands[o.seat][o.j], xf = stacked(k) } end
  local monte = round.monte
  -- a mesa fica só com as cartas desta rodada (online, os ids e as provisórias do monte mudam a cada rodada)
  local ids = { [round.vira.id] = true }
  for _, q in ipairs(queue) do ids[q.card.id] = true end
  for _, c in ipairs(monte) do ids[c.id] = true end
  for _, c in ipairs(round.lixo or {}) do ids[c.id] = true end
  cardview.keepOnly(ids)
  for k, c in ipairs(monte) do queue[#queue + 1] = { card = c, xf = self:pileSlot("monte", k, #monte) } end
  cardview.place(round.vira, self.tbl.vira, stacked(0), true, 0)
  local function placeFrom(first)
    for i = first, math.min(first + PLACE_PER_STEP - 1, #queue) do
      cardview.place(queue[i].card, self.tbl.monte, queue[i].xf, false, 0)
    end
    if first + PLACE_PER_STEP <= #queue then self:later(0, function() placeFrom(first + PLACE_PER_STEP) end) end
  end
  placeFrom(1)
  sounds.play("shuffle")

  local slots = handfan.slots(n, HAND)
  for step, o in ipairs(order) do
    self:later((step - 1) * DEAL_STEP, function()
      if step % DEAL_SOUND_EVERY == 1 then sounds.play("deal") end
      local seat, j = o.seat, o.j
      local c = (seat == self.humanSeat) and self.humanOrder[j] or round.hands[seat][j]
      if c then self:hold(seat, c, slots[j], DEAL_MOVE) end
    end)
  end
  local total = #order * DEAL_STEP + DEAL_EXTRA
  self:later(total - DEAL_EXTRA + DEAL_MOVE, function()
    self.dealing = false
    if self.humanSeat and round.hands[self.humanSeat] then self:layoutHuman(RELAYOUT) end
    self.coringaShown = hud.coringa(round.vira, round.coringaRank)
  end)
  return total + DEAL_MOVE
end

function View:drew(seat, card, source, reshuffled)
  if reshuffled then
    sounds.play("shuffle")
    self:layoutMonte(0)
    self:layoutLixo(0)
  end
  if seat == self.humanSeat then
    -- vai para a ponta direita do leque; o handChanged que vem logo depois reorganiza a mão
    local n = #self.round.hands[seat]
    self:hold(seat, card, handfan.slots(n, HAND)[n], MOVE)
  else
    self:layoutBot(seat, MOVE)
  end
  return MOVE
end

function View:discarded(seat, card)
  local k = #self.round.lixo
  sounds.play("play")
  cardview.place(card, self.tbl.lixo, self:pileSlot("lixo", k, k, jitter(card)), true, MOVE)
  if seat ~= self.humanSeat then self:layoutBot(seat, RELAYOUT) end
  return MOVE
end

function View:handChanged(seat, hand)
  if seat ~= self.humanSeat then return end
  -- a ordem que você escolheu fica; carta nova entra na ponta direita
  self.humanOrder = handorder.sync(self.humanOrder, hand)
  if self.focused and not handorder.indexOf(self.humanOrder, self.focused.id) then self.focused = nil end
  self.onHand(self.humanOrder)
  if not self.dealing then self:layoutHuman(RELAYOUT) end
end

-- Com o painel do coringa na tela, a linha não repete o coringa.
function View:status(text, withCoringa)
  if withCoringa and self.round and not self.coringaShown then text = texts.withCoringa(text, self.round.coringaRank) end
  hud.status(text)
end
function View:notice(text) hud.notice(text) end
-- Os bots olham as cartas na vez deles e baixam a mão depois. Só os bots: online o anfitrião é o
-- servidor, e o que ele faz no personagem de uma pessoa vai para o PC dela (a mão é do Espaço dela).
function View:seatsChanged(seats)
  hud.seats(seats)
  for i, s in ipairs(seats) do
    if i ~= self.humanSeat and s.bot then self:botLook(i, s.turn and not s.out) end
  end
end

-- Fase da sua vez: vai para os controles e para a linha de dicas.
function View:humanTurn(turn)
  self.onTurn(turn)
  hud.hint(texts.hint(turn))
end

-- Abre os jogos de quem bateu na mesa (tbl.meldArea), uma fileira por jogo.
function View:roundEnded(result, match)
  self.focused, self.focusedPile = nil, nil
  self:showAura()
  self.coringaShown = hud.coringa(nil)
  if result.draw then return DRAWN_ROUND end
  local rows = #result.melds
  for j, meld in ipairs(result.melds) do
    local y = (j - (rows + 1) / 2) * MELD_STEP_Y
    for k, c in ipairs(meld) do
      local x = (k - (#meld + 1) / 2) * MELD_STEP_X
      local l = { loc = { X = x, Y = y, Z = j * 0.3 + k * STACK }, rot = ZERO_ROT }
      cardview.place(c, self.tbl.meldArea, l, true, MOVE)
    end
  end
  log("rodada: " .. (result.ten and "batida de 10" or "batida") .. " do assento " .. tostring(result.seat))
  return ROUND_END
end

-- Online (Tarefa 8) -------------------------------------------------------------------

-- A carta ganhou (ou perdeu) a face: no convidado, as dos outros chegam sem face.
function View:reveal(card) cardview.setFace(card) end

-- A carta mudou de id (as provisórias do monte do convidado ganham o id da rede ao serem compradas).
function View:rename(fromId, toId) cardview.rename(fromId, toId) end

-- O relógio da vez de um humano (seconds = nil: some). Na sua vez, "Sua vez"; na dos outros, o nome.
function View:turnTimer(seat, seconds)
  if not seconds then hud.timer(nil); return end
  local p = self.match and self.match.players and self.match.players[seat]
  local label = seat == self.humanSeat and texts.yourTurn() or texts.turnOf(p and p.name or "?")
  hud.timer(seconds, label)
end

function View:matchOver(winnerSeat, match)
  log("partida: vencedor assento " .. tostring(winnerSeat))
  return MATCH_OVER
end

return View
