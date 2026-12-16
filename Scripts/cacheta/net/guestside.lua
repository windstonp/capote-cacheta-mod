--[[
  O lado do convidado: guarda uma cópia pública da rodada (lugares globais) e repete na view anexada as
  chamadas que o anfitrião manda, com os lugares trocados pelo turned.
  A cópia muda antes da view ser chamada, como o Round faz antes do diretor. O monte é de cartas
  provisórias, de costas, com ids negativos: numa compra, a provisória ganha o id da rede (view:rename) e,
  se a carta veio com face, a face (view:reveal).
]]
local Hostside = require("cacheta.net.hostside")
local turned = require("cacheta.net.turned")

local Guestside = {}
Guestside.__index = Guestside

local ALLOWED = {}
for _, m in ipairs(Hostside.VIEW_METHODS) do ALLOWED[m] = true end

local MAX_LOGGED = 50

function Guestside.new(opts)
  return setmetatable({
    host = opts.host,
    send = opts.send,
    log = opts.log or function() end, logged = 0,
    round = nil,
    view = nil, tv = nil,
    queue = {},
    nextPlaceholder = 0,
  }, Guestside)
end

function Guestside:placeholder()
  self.nextPlaceholder = self.nextPlaceholder - 1
  return { id = self.nextPlaceholder }
end

local function findIn(list, id)
  for i, c in ipairs(list) do if c.id == id then return c, i end end
end

-- A provisória (ou carta escondida) passa a ter a face que chegou.
function Guestside:showFace(obj, card)
  if obj.rank == nil and card.rank ~= nil then
    obj.rank, obj.suit = card.rank, card.suit
    self.view:reveal(obj)
  end
end

local function nextSeat(round, seat)
  for i, s in ipairs(round.seats) do
    if s == seat then return round.seats[i % #round.seats + 1] end
  end
  return round.turn
end

-- Cada método: muda a cópia e devolve os argumentos da view (com objetos da cópia).
local APPLY = {
  roundStarted = function(self, pr, match)
    local r = {
      seats = pr.seats, dealer = pr.dealer, turn = pr.turn, phase = pr.phase or "draw",
      vira = pr.vira, coringaRank = pr.coringaRank, lixo = pr.lixo or {}, monte = {}, hands = {},
    }
    for s, hand in pairs(pr.hands or {}) do r.hands[s] = hand end
    for _ = 1, (math.type(pr.monte) == "integer" and pr.monte or 0) do r.monte[#r.monte + 1] = self:placeholder() end
    self.round = r
    return r, match
  end,
  drew = function(self, seat, card, pile, reshuffled)
    local r = self.round
    local hand = r.hands[seat]
    if not hand then return nil end
    local obj
    if pile == "lixo" then
      obj = table.remove(r.lixo)
      if not obj then return nil end
      self:showFace(obj, card)
    else
      if reshuffled then
        -- o lixo, menos a do topo, vira o monte, de costas e com ids novos
        local top = table.remove(r.lixo)
        for _, c in ipairs(r.lixo) do
          local ph = self:placeholder()
          self.view:rename(c.id, ph.id)
          c.id, c.rank, c.suit = ph.id, nil, nil
          self.view:reveal(c)
          r.monte[#r.monte + 1] = c
        end
        r.lixo = { top }
      end
      obj = table.remove(r.monte)
      if not obj then return nil end
      local old = obj.id
      obj.id = card.id
      self.view:rename(old, card.id)
      self:showFace(obj, card)
    end
    hand[#hand + 1] = obj
    r.phase = "discard"
    return seat, obj, pile, reshuffled
  end,
  discarded = function(self, seat, card)
    local r = self.round
    local hand = r.hands[seat]
    if not hand then return nil end
    local obj, i = findIn(hand, card.id)
    if obj then
      table.remove(hand, i)
      self:showFace(obj, card)
    else
      obj = card
    end
    r.lixo[#r.lixo + 1] = obj
    r.turn, r.phase = nextSeat(r, seat), "draw"
    return seat, obj
  end,
  handChanged = function(self, seat, cardsIn)
    local hand = self.round and self.round.hands[seat]
    local out = {}
    for i, c in ipairs(cardsIn) do
      local obj = hand and findIn(hand, c.id)
      if obj then self:showFace(obj, c) end
      out[i] = obj or c
    end
    return seat, out
  end,
  roundEnded = function(self, result, match)
    local hand = self.round and result.seat and self.round.hands[result.seat]
    if hand and result.melds then
      for _, meld in ipairs(result.melds) do
        for j, c in ipairs(meld) do
          local obj = findIn(hand, c.id)
          if obj then self:showFace(obj, c); meld[j] = obj end
        end
      end
    end
    if self.round then self.round.phase = "over" end
    return result, match
  end,
}

-- O que o convidado descarta vai para o log (até MAX_LOGGED linhas por partida).
function Guestside:drop(text)
  if self.logged >= MAX_LOGGED then return end
  self.logged = self.logged + 1
  self.log(text)
end

function Guestside:apply(msg)
  local m = msg.m
  if not ALLOWED[m] or type(msg.a) ~= "table" then
    return self:drop("convidado: descartado: método " .. tostring(m))
  end
  local a = msg.a
  local fn = APPLY[m]
  if fn then
    if m ~= "roundStarted" and not self.round then return self:drop("convidado: descartado antes da rodada: " .. m) end
    local ok, r1, r2, r3, r4 = pcall(fn, self, table.unpack(a, 1, a.n or #a))
    if not ok then
      self.lastError = r1
      return self:drop("erro: convidado: " .. m .. ": " .. tostring(r1))
    end
    if r1 == nil then return end
    self.tv[m](self.tv, r1, r2, r3, r4)
  else
    self.tv[m](self.tv, table.unpack(a, 1, a.n or #a))
  end
end

function Guestside:attach(view, map)
  self.view, self.tv = view, turned.view(view, map)
  local q = self.queue
  self.queue = {}
  for _, msg in ipairs(q) do self:apply(msg) end
end

function Guestside:receive(peer, msg)
  if type(msg) ~= "table" then return end
  if peer ~= self.host then
    if msg.t == "v" then self:drop("convidado: descartado: não é do anfitrião (" .. tostring(peer) .. ")") end
    return
  end
  if msg.t == "v" then
    if self.tv then self:apply(msg) else self.queue[#self.queue + 1] = msg end
  end
end

function Guestside:draw(pile) self.send(self.host, { t = "act", k = "draw", pile = pile }) end
function Guestside:discard(wireId) self.send(self.host, { t = "act", k = "discard", id = wireId }) end
function Guestside:ready() self.send(self.host, { t = "ready" }) end
function Guestside:bater() self.send(self.host, { t = "act", k = "bater" }) end
-- Onde o convidado quer a mão (Espaço): o anfitrião, que é o servidor, a segura assim (handguard).
function Guestside:look(on) self.send(self.host, { t = "look", on = on }) end

return Guestside
