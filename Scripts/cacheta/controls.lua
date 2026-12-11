-- Traduz cliques e teclas em ações do jogo. Inativo fora da partida: aí nada acontece.
-- Clique numa pilha compra; 1º clique numa carta seleciona, 2º clique na mesma descarta.
local controls = {}
controls.__index = controls

-- handlers = { onDraw(pile), onSelect(card), onDiscard(card), onBater(), onQuit() }
function controls.new(handlers)
  return setmetatable({ h = handlers, active = false, selected = nil }, controls)
end

function controls:setActive(on)
  self.active = on and true or false
  self.selected = nil
end

function controls:clearSelection() self.selected = nil end

-- target = { kind = "card", card } | { kind = "pile", pile = "monte"|"lixo" } | nil
function controls:click(target)
  if not self.active then return end
  if not target then
    self.selected = nil
    return
  end
  if target.kind == "pile" then
    self.selected = nil
    self.h.onDraw(target.pile)
  elseif target.kind == "card" then
    if self.selected and self.selected.id == target.card.id then
      self.selected = nil
      self.h.onDiscard(target.card)
    else
      self.selected = target.card
      self.h.onSelect(target.card)
    end
  end
end

function controls:key(k)
  if not self.active then return end
  if k == "B" then
    self.h.onBater()
  elseif k == "F10" then
    self.h.onQuit()
  end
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
