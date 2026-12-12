--[[
  Traduz teclas e mouse em ações do jogo. Inativo fora da partida: aí nada acontece.
  Há sempre um foco (uma pilha ou uma carta da sua mão), que a View realça.
  - compra (draw): A/D alternam monte e lixo; E compra a pilha em foco; clique na pilha compra.
  - descarte (discard): A/D andam pelas cartas; E descarta a carta em foco; 1º clique foca, 2º descarta; B bate.
  - espera (wait): A/D andam pelas cartas; clique só foca.
  - em qualquer fase menos "over": Shift + A/D e arrastar mudam a ordem da mão.
]]
local controls = {}
controls.__index = controls

-- h = { onDraw(pile), onDiscard(card), onBater(), onFocus(focus|nil), onReorder(cardId, toIndex) }
function controls.new(h)
  return setmetatable({ h = h, active = false, turn = { phase = "wait" }, hand = {}, focus = nil }, controls)
end

local function sameFocus(a, b)
  if a == nil or b == nil then return a == b end
  if a.kind ~= b.kind then return false end
  if a.kind == "pile" then return a.pile == b.pile end
  return a.card.id == b.card.id
end

local function indexOf(hand, id)
  for i, c in ipairs(hand) do
    if c.id == id then return i end
  end
  return nil
end

function controls:setFocus(f)
  if sameFocus(self.focus, f) then return end
  self.focus = f
  if self.active then self.h.onFocus(f) end
end

local function cardFocus(hand, i)
  local c = hand[i]
  return c and { kind = "card", card = c } or nil
end

function controls:setActive(on)
  self.active = on and true or false
  self.focus = nil
  self.turn = { phase = "wait" }
end

function controls:setTurn(turn)
  if not self.active then return end
  self.turn = turn
  local phase = turn.phase
  if phase == "draw" then
    self:setFocus({ kind = "pile", pile = "monte" })
  elseif phase == "discard" then
    self:setFocus(cardFocus(self.hand, #self.hand))
  elseif phase == "over" then
    self:setFocus(nil)
  elseif self.focus and (self.focus.kind ~= "card" or not indexOf(self.hand, self.focus.card.id)) then
    self:setFocus(nil)
  end
end

function controls:setHand(order)
  local before = self.focus and self.focus.kind == "card" and indexOf(self.hand, self.focus.card.id)
  self.hand = order
  if not (self.focus and self.focus.kind == "card") then return end
  local now = indexOf(order, self.focus.card.id)
  if now then
    self.focus = { kind = "card", card = order[now] }
  elseif #order == 0 then
    self:setFocus(nil)
  else
    self:setFocus(cardFocus(order, math.max(1, math.min(#order, before or #order))))
  end
end

local function step(self, delta)
  local phase = self.turn.phase
  if phase == "draw" then
    -- só há duas pilhas: qualquer lado alterna (o lixo vazio não pode ser comprado). Com o foco
    -- fora delas (um clique numa carta ou fora), A/D voltam ao monte.
    local f = self.focus
    if not (f and f.kind == "pile") then
      self:setFocus({ kind = "pile", pile = "monte" })
    elseif self.turn.lixo then
      self:setFocus({ kind = "pile", pile = f.pile == "monte" and "lixo" or "monte" })
    end
    return
  end
  if #self.hand == 0 then return end
  local i = self.focus and self.focus.kind == "card" and indexOf(self.hand, self.focus.card.id)
  if not i then
    self:setFocus(cardFocus(self.hand, #self.hand))
    return
  end
  self:setFocus(cardFocus(self.hand, math.max(1, math.min(#self.hand, i + delta))))
end

local function move(self, delta)
  if not (self.focus and self.focus.kind == "card") then return end
  local i = indexOf(self.hand, self.focus.card.id)
  if not i then return end
  local to = i + delta
  if to < 1 or to > #self.hand then return end
  self.h.onReorder(self.focus.card.id, to)
end

-- action: "left" | "right" | "confirm" | "bater" | "moveLeft" | "moveRight"
function controls:press(action)
  if not self.active or self.turn.phase == "over" then return end
  if action == "left" then
    step(self, -1)
  elseif action == "right" then
    step(self, 1)
  elseif action == "moveLeft" then
    move(self, -1)
  elseif action == "moveRight" then
    move(self, 1)
  elseif action == "confirm" then
    local f = self.focus
    if self.turn.phase == "draw" and f and f.kind == "pile" then
      self.h.onDraw(f.pile)
    elseif self.turn.phase == "discard" and f and f.kind == "card" then
      self.h.onDiscard(f.card)
    end
  elseif action == "bater" then
    if self.turn.phase == "discard" then self.h.onBater() end
  end
end

-- target = { kind = "card", card } | { kind = "pile", pile = "monte"|"lixo" } | nil
function controls:click(target)
  if not self.active or self.turn.phase == "over" then return end
  if not target then
    self:setFocus(nil)
    return
  end
  local phase = self.turn.phase
  if target.kind == "pile" then
    if phase == "draw" then self.h.onDraw(target.pile) end
    return
  end
  if phase == "discard" and sameFocus(self.focus, target) then
    self.h.onDiscard(target.card)
  else
    self:setFocus({ kind = "card", card = target.card })
  end
end

function controls:drag(from, to)
  if not self.active or self.turn.phase == "over" then return end
  if not (from and to and from.kind == "card" and to.kind == "card") then return end
  local i = indexOf(self.hand, to.card.id)
  if i and from.card.id ~= to.card.id then self.h.onReorder(from.card.id, i) end
end

-- Escolha pela tela: candidates = { { quad = {4 pontos {X,Y}}, target }, ... }, do topo para baixo.
-- Devolve o target do primeiro quadrilátero (convexo, em qualquer sentido) que contém o ponto.
local function inside(pt, q)
  local sign = 0
  for i = 1, #q do
    local a, b = q[i], q[i % #q + 1]
    local cross = (b.X - a.X) * (pt.Y - a.Y) - (b.Y - a.Y) * (pt.X - a.X)
    if cross ~= 0 then
      local s = cross > 0 and 1 or -1
      if sign == 0 then sign = s elseif s ~= sign then return false end
    end
  end
  return true
end

function controls.pick(pt, candidates)
  for _, c in ipairs(candidates) do
    if inside(pt, c.quad) then return c.target end
  end
  return nil
end

return controls
