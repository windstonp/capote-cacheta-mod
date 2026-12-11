-- Ordem da sua mão, escolhida pelo jogador. As funções devolvem listas novas.
local handorder = {}

function handorder.indexOf(order, cardId)
  for i, c in ipairs(order) do
    if c.id == cardId then return i end
  end
  return nil
end

-- Mantém a ordem de `order` para as cartas que seguem em `hand`, tira as que saíram e põe as
-- novas no fim (ponta direita), na ordem em que aparecem em `hand`.
function handorder.sync(order, hand)
  local inHand = {}
  for _, c in ipairs(hand) do inHand[c.id] = c end
  local out, seen = {}, {}
  for _, c in ipairs(order) do
    local now = inHand[c.id]
    if now and not seen[c.id] then
      out[#out + 1] = now
      seen[c.id] = true
    end
  end
  for _, c in ipairs(hand) do
    if not seen[c.id] then
      out[#out + 1] = c
      seen[c.id] = true
    end
  end
  return out
end

-- Leva a carta para a posição toIndex (presa a 1..n); as vizinhas andam uma casa.
function handorder.move(order, cardId, toIndex)
  local out = {}
  for i, c in ipairs(order) do out[i] = c end
  local from = handorder.indexOf(out, cardId)
  if not from then return out end
  local to = math.max(1, math.min(#out, toIndex))
  local c = table.remove(out, from)
  table.insert(out, to, c)
  return out
end

return handorder
