-- Bots de Cacheta: decidem de onde comprar e o que descartar. Bater fica com o director.
local melds = require("cacheta.melds")

local bot = {}

-- Par próximo: duas soltas do mesmo valor (naipes diferentes) ou do mesmo naipe a até 2 de distância.
local function nearPairs(loose)
  local n = 0
  for i = 1, #loose do
    for j = i + 1, #loose do
      local a, b = loose[i], loose[j]
      if a.rank == b.rank then
        if a.suit ~= b.suit then n = n + 1 end
      elseif a.suit == b.suit then
        local d = math.abs(a.rank - b.rank)
        if a.rank == 1 or b.rank == 1 then d = math.min(d, math.abs(14 - math.max(a.rank, b.rank))) end
        if d <= 2 then n = n + 1 end
      end
    end
  end
  return n
end

function bot.chooseDraw(hand, lixoTop, coringaRank)
  if not lixoTop then return "monte" end
  if lixoTop.rank == coringaRank then return "lixo" end
  local with = { table.unpack(hand) }
  with[#with + 1] = lixoTop
  local a = melds.analyze(with, coringaRank)
  local withoutTop = a.full & ~(1 << (#with - 1))
  if a.covered(a.full) > a.covered(withoutTop) then return "lixo" end
  return "monte"
end

function bot.chooseDiscard(hand, coringaRank, forbiddenId)
  local options = {}
  for i, c in ipairs(hand) do
    if c.id ~= forbiddenId and c.rank ~= coringaRank then options[#options + 1] = i end
  end
  if #options == 0 then
    for i, c in ipairs(hand) do
      if c.id ~= forbiddenId then options[#options + 1] = i end
    end
  end
  local a = melds.analyze(hand, coringaRank)
  local bestCard, bestScore
  for _, i in ipairs(options) do
    local c = hand[i]
    local mask = a.full & ~(1 << (i - 1))
    local _, loose = a.rebuild(mask)
    local s = 3 * a.covered(mask) + nearPairs(loose)
    if not bestScore or s > bestScore or (s == bestScore and c.rank > bestCard.rank) then
      bestCard, bestScore = c, s
    end
  end
  return bestCard and bestCard.id
end

return bot
