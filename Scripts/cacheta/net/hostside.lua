--[[
  O lado do anfitrião: cada convidado é uma view na plateia do diretor que vira mensagens, e as jogadas
  dos convidados voltam ao diretor.
  Privacidade: a carta vai com face só para quem pode vê-la (o dono, quem compra do lixo, o espectador
  que vê tudo, e todos depois de descartada). Na rede, cada carta tem um id embaralhado a cada rodada
  (os ids do núcleo seguem a ordem do baralho e entregariam a carta); o monte vai como quantidade.
]]
local config = require("cacheta.config")
local cards = require("cacheta.cards")

local Hostside = {}
Hostside.__index = Hostside

Hostside.VIEW_METHODS = {
  "roundStarted", "drew", "discarded", "handChanged", "status", "notice", "seatsChanged",
  "humanTurn", "roundEnded", "matchOver", "turnTimer",
}

local N = 52 * config.DECKS

function Hostside.new(opts)
  return setmetatable({
    send = opts.send,
    rand = opts.rand,
    after = opts.after,
    permute = opts.permute,
    onLook = opts.onLook, -- fun(seat, on): onde o convidado do lugar quer a mão
    peers = {},       -- peer -> { seat, seesAll }
    round = nil,      -- o round dos ids atuais
    toWire = {}, toReal = {},
    nextFresh = N + 1,
    reshuffledFor = nil, -- a carta do reembaralho já tratado (um evento chega a cada view)
    director = nil,
    wait = nil,
  }, Hostside)
end

function Hostside:bind(director) self.director = director end

function Hostside:wireId(realId) return self.toWire[realId] end

-- Ids novos e embaralhados para a rodada.
function Hostside:newIds(round)
  local perm = self.permute and self.permute(N)
  if not perm then
    perm = {}
    for i = 1, N do perm[i] = i end
    perm = cards.shuffle(perm, self.rand)
  end
  self.round, self.toWire, self.toReal, self.nextFresh = round, {}, {}, N + 1
  for k = 1, N do
    self.toWire[k] = perm[k]
    self.toReal[perm[k]] = k
  end
end

-- Um id nunca usado na rodada para a carta (o anterior deixa de valer).
function Hostside:freshId(card)
  local old = self.toWire[card.id]
  if old then self.toReal[old] = nil end
  self.toWire[card.id], self.toReal[self.nextFresh] = self.nextFresh, card.id
  self.nextFresh = self.nextFresh + 1
end

local function visible(self, c) return { id = self.toWire[c.id], rank = c.rank, suit = c.suit } end
local function hidden(self, c) return { id = self.toWire[c.id] } end

local function cardList(self, list, seen)
  local out = {}
  for i, c in ipairs(list) do out[i] = seen and visible(self, c) or hidden(self, c) end
  return out
end

local function publicMatch(match)
  local players = {}
  for i, p in ipairs(match.players or {}) do players[i] = { name = p.name } end
  local lives = {}
  for i, n in pairs(match.lives or {}) do lives[i] = n end
  return { players = players, lives = lives }
end

-- Cada método da view: (host, quem assiste, argumentos) -> argumentos para a rede, ou nil para não mandar.
local function canSee(w, seat) return w.seesAll or (w.seat ~= nil and w.seat == seat) end

local CONVERT = {
  roundStarted = function(self, w, round, match)
    if self.round ~= round then self:newIds(round) end
    local hands = {}
    for s, hand in pairs(round.hands) do hands[s] = cardList(self, hand, canSee(w, s)) end
    local seats = {}
    for i, s in ipairs(round.seats) do seats[i] = s end
    local pr = {
      seats = seats, dealer = round.dealer, turn = round.turn, phase = round.phase,
      vira = visible(self, round.vira), coringaRank = round.coringaRank,
      lixo = cardList(self, round.lixo, true), monte = #round.monte, hands = hands,
    }
    return table.pack(pr, publicMatch(match))
  end,
  drew = function(self, w, seat, card, pile, reshuffled)
    if reshuffled and self.reshuffledFor ~= card then
      for _, c in ipairs(self.round.monte) do self:freshId(c) end
      self:freshId(card)
      self.reshuffledFor = card
    end
    local shown = pile == "lixo" or canSee(w, seat)
    return table.pack(seat, shown and visible(self, card) or hidden(self, card), pile, reshuffled and true or false)
  end,
  discarded = function(self, _, seat, card) return table.pack(seat, visible(self, card)) end,
  handChanged = function(self, w, seat, hand)
    if not canSee(w, seat) then return nil end
    return table.pack(seat, cardList(self, hand, true))
  end,
  roundEnded = function(self, _, result, match)
    local r = { seat = result.seat, ten = result.ten, livesLost = result.livesLost, draw = result.draw }
    if result.melds then
      r.melds = {}
      for i, meld in ipairs(result.melds) do r.melds[i] = cardList(self, meld, true) end
    end
    if result.discard then r.discard = visible(self, result.discard) end
    return table.pack(r, publicMatch(match))
  end,
  matchOver = function(_, _, winner, match) return table.pack(winner, publicMatch(match)) end,
}

-- A view de um convidado (seat = nil: espectador; seesAll: espectador que vê as cartas).
function Hostside:watch(peer, seat, seesAll)
  local w = { seat = seat, seesAll = seesAll and true or false }
  self.peers[peer] = w
  local view = {}
  for _, m in ipairs(Hostside.VIEW_METHODS) do
    view[m] = function(_, ...)
      if not (m == "drew" and select(4, ...)) then self.reshuffledFor = nil end
      local conv = CONVERT[m]
      local args = conv and conv(self, w, ...) or table.pack(...)
      if args then self.send(peer, { t = "v", m = m, a = args }) end
      return 0
    end
  end
  return view
end

function Hostside:forget(peer) self.peers[peer] = nil end

-- Espera o "ready" de cada um; onGo(faltando) quando todos vierem ou o tempo acabar (uma vez só).
function Hostside:waitReady(peers, seconds, onGo)
  local wait = { need = {}, order = {}, onGo = onGo, done = false }
  for _, p in ipairs(peers) do
    if not wait.need[p] then wait.need[p] = true; wait.order[#wait.order + 1] = p end
  end
  self.wait = wait
  local function finish()
    if wait.done then return end
    wait.done = true
    if self.wait == wait then self.wait = nil end
    local missing = {}
    for _, p in ipairs(wait.order) do if wait.need[p] then missing[#missing + 1] = p end end
    onGo(missing)
  end
  wait.finish = finish
  if #wait.order == 0 then return finish() end
  self.after(seconds, finish)
end

function Hostside:receive(peer, msg)
  if type(msg) ~= "table" then return end
  if msg.t == "ready" then
    local wait = self.wait
    if wait and wait.need[peer] then
      wait.need[peer] = nil
      if next(wait.need) == nil then wait.finish() end
    end
    return
  end
  if msg.t == "look" then
    local w = self.peers[peer]
    if w and w.seat ~= nil and type(msg.on) == "boolean" and self.onLook then self.onLook(w.seat, msg.on) end
    return
  end
  if msg.t ~= "act" or not self.director then return end
  local w = self.peers[peer]
  if not w or w.seat == nil then return end
  if msg.k == "draw" and (msg.pile == "monte" or msg.pile == "lixo") then
    self.director:playerDraw(w.seat, msg.pile)
  elseif msg.k == "discard" and math.type(msg.id) == "integer" then
    local real = self.toReal[msg.id]
    if real then self.director:playerDiscard(w.seat, real) end
  elseif msg.k == "bater" then
    self.director:playerBater(w.seat)
  end
end

return Hostside
