-- Jogos da Cacheta (trinca e sequência, com coringa) e busca da melhor arrumação da mão.
local config = require("cacheta.config")

local melds = {}

local SUIT_ORDER = { C = 1, D = 2, H = 3, S = 4 }

-- Trinca: naturais do mesmo valor e naipes diferentes; 3 ou 4 cartas no total.
local function trincaOk(naturals, n)
  if n < 3 or n > 4 then return false end
  local rank, suits = naturals[1].rank, {}
  for _, c in ipairs(naturals) do
    if c.rank ~= rank or suits[c.suit] then return false end
    suits[c.suit] = true
  end
  return true
end

-- Sequência: naturais do mesmo naipe, valores distintos; os coringas cobrem os buracos
-- numa janela de 1..14 (Ás vale 1 ou 14, sem dar a volta).
local function sequenciaOk(naturals, n)
  if n < 3 or n > 14 then return false end
  local suit = naturals[1].suit
  for _, c in ipairs(naturals) do
    if c.suit ~= suit then return false end
  end
  for _, aceHigh in ipairs({ false, true }) do
    local seen, lo, hi, ok = {}, 99, 0, true
    for _, c in ipairs(naturals) do
      local r = (c.rank == 1 and aceHigh) and 14 or c.rank
      if seen[r] then ok = false; break end
      seen[r] = true
      if r < lo then lo = r end
      if r > hi then hi = r end
    end
    if ok and hi - lo + 1 <= n then return true end
  end
  return false
end

local function fits(naturals, n)
  if #naturals < 2 then return false end
  return trincaOk(naturals, n) or sequenciaOk(naturals, n)
end

function melds.isMeld(cs, coringaRank)
  local n = #cs
  if n < 3 then return false end
  local all, wildIdx = {}, {}
  for i, c in ipairs(cs) do
    all[i] = c
    if c.rank == coringaRank then wildIdx[#wildIdx + 1] = i end
  end
  -- nenhum coringa: todas naturais
  if fits(all, n) then return true end
  if config.MAX_WILDS_PER_MELD < 1 then return false end
  -- exatamente um coringa (config.MAX_WILDS_PER_MELD = 1); com limite maior, tenta pares também
  local function without(skip)
    local out = {}
    for i, c in ipairs(cs) do if not skip[i] then out[#out + 1] = c end end
    return out
  end
  for _, i in ipairs(wildIdx) do
    if fits(without({ [i] = true }), n) then return true end
  end
  if config.MAX_WILDS_PER_MELD >= 2 then
    for a = 1, #wildIdx do
      for b = a + 1, #wildIdx do
        if fits(without({ [wildIdx[a]] = true, [wildIdx[b]] = true }), n) then return true end
      end
    end
  end
  return false
end

local function popcount(m)
  local n = 0
  while m ~= 0 do n = n + (m & 1); m = m >> 1 end
  return n
end

-- Todas as submáscaras da mão que formam jogo. Em vez de testar as 2^n combinações, parte dos
-- grupos que podem ser as naturais de um jogo (mesmo valor ou mesmo naipe) e acrescenta coringas.
function melds.candidates(hand, coringaRank)
  local n = #hand
  local groups, byRank, bySuit = {}, {}, {}
  local wild = {}
  for i, c in ipairs(hand) do
    byRank[c.rank] = byRank[c.rank] or {}
    table.insert(byRank[c.rank], i)
    bySuit[c.suit] = bySuit[c.suit] or {}
    table.insert(bySuit[c.suit], i)
    if c.rank == coringaRank then wild[#wild + 1] = i end
  end
  for _, g in pairs(byRank) do if #g >= 2 then groups[#groups + 1] = g end end
  for _, g in pairs(bySuit) do if #g >= 2 then groups[#groups + 1] = g end end

  -- combinações de coringas (até MAX_WILDS_PER_MELD), como máscaras
  local wildCombos = { 0 }
  local maxW = config.MAX_WILDS_PER_MELD
  local function addCombos(from, mask, k)
    if k == 0 then return end
    for j = from, #wild do
      local m = mask | (1 << (wild[j] - 1))
      wildCombos[#wildCombos + 1] = m
      addCombos(j + 1, m, k - 1)
    end
  end
  addCombos(1, 0, maxW)

  local seen, out = {}, {}
  for _, g in ipairs(groups) do
    for sub = 1, (1 << #g) - 1 do
      local naturals, nmask = {}, 0
      for j = 1, #g do
        if sub & (1 << (j - 1)) ~= 0 then
          naturals[#naturals + 1] = hand[g[j]]
          nmask = nmask | (1 << (g[j] - 1))
        end
      end
      if #naturals >= 2 then
        for _, wm in ipairs(wildCombos) do
          if wm & nmask == 0 then
            local mask = nmask | wm
            if not seen[mask] then
              local total = #naturals
              local x = wm
              while x ~= 0 do total = total + (x & 1); x = x >> 1 end
              if total >= 3 and fits(naturals, total) then
                seen[mask] = true
                out[#out + 1] = mask
              end
            end
          end
        end
      end
    end
  end
  return out
end

-- Analisa a mão uma vez: covered(mask) = máximo de cartas em jogos dentro da máscara;
-- rebuild(mask) = jogos e soltas dessa melhor arrumação. Reaproveitado entre máscaras.
function melds.analyze(hand, coringaRank)
  local n = #hand
  local byBit = {}
  for i = 1, n do byBit[1 << (i - 1)] = {} end
  for _, c in ipairs(melds.candidates(hand, coringaRank)) do
    local size = popcount(c)
    local low = c & -c
    -- o DP escolhe sempre a carta de menor índice; basta indexar pelo bit mais baixo do candidato
    table.insert(byBit[low], { mask = c, size = size })
  end
  local memo, choice = {}, {}
  local function covered(mask)
    if mask == 0 then return 0 end
    local v = memo[mask]
    if v then return v end
    local low = mask & -mask
    local best, pick = covered(mask & ~low), false
    for _, c in ipairs(byBit[low]) do
      if c.mask & mask == c.mask then
        local s = c.size + covered(mask & ~c.mask)
        if s > best then best, pick = s, c.mask end
      end
    end
    memo[mask], choice[mask] = best, pick
    return best
  end
  local function rebuild(mask)
    local ms, loose = {}, {}
    while mask ~= 0 do
      covered(mask)
      local c = choice[mask]
      if c then
        local m = {}
        for i = 1, n do if c & (1 << (i - 1)) ~= 0 then m[#m + 1] = hand[i] end end
        ms[#ms + 1] = m
        mask = mask & ~c
      else
        local low = mask & -mask
        for i = 1, n do if low == (1 << (i - 1)) then loose[#loose + 1] = hand[i] end end
        mask = mask & ~low
      end
    end
    return ms, loose
  end
  return { hand = hand, covered = covered, rebuild = rebuild, full = (1 << n) - 1 }
end

local function solver(hand, coringaRank)
  local a = melds.analyze(hand, coringaRank)
  return a.covered, a.rebuild, a.full
end

function melds.best(hand, coringaRank)
  local _, rebuild, full = solver(hand, coringaRank)
  local ms, loose = rebuild(full)
  return { melds = ms, loose = loose }
end

-- forbiddenId (opcional): carta que não pode ser o descarte (a que acabou de vir do lixo).
function melds.findBatida(hand, coringaRank, forbiddenId)
  local f, rebuild, full = solver(hand, coringaRank)
  local n = #hand
  if f(full) == n then
    local ms = rebuild(full)
    return { melds = ms, discard = nil, ten = true }
  end
  -- descarta uma carta e o resto fecha em jogos; prefere não descartar coringa, depois o maior valor
  local bestI
  for i = 1, n do
    local rest = full & ~(1 << (i - 1))
    if hand[i].id ~= forbiddenId and f(rest) == n - 1 then
      local c, b = hand[i], bestI and hand[bestI]
      local better = not b
        or (b.rank == coringaRank and c.rank ~= coringaRank)
        or ((b.rank == coringaRank) == (c.rank == coringaRank) and c.rank > b.rank)
      if better then bestI = i end
    end
  end
  if not bestI then return nil end
  local ms = rebuild(full & ~(1 << (bestI - 1)))
  return { melds = ms, discard = hand[bestI], ten = false }
end

local function byRank(a, b)
  if a.rank ~= b.rank then return a.rank < b.rank end
  return SUIT_ORDER[a.suit] < SUIT_ORDER[b.suit]
end

function melds.sortForDisplay(hand, coringaRank)
  local b = melds.best(hand, coringaRank)
  local out = {}
  for _, m in ipairs(b.melds) do
    local sorted = { table.unpack(m) }
    table.sort(sorted, byRank)
    for _, c in ipairs(sorted) do out[#out + 1] = c end
  end
  local plain, wild = {}, {}
  for _, c in ipairs(b.loose) do
    if c.rank == coringaRank then wild[#wild + 1] = c else plain[#plain + 1] = c end
  end
  table.sort(plain, function(x, y)
    if x.suit ~= y.suit then return SUIT_ORDER[x.suit] < SUIT_ORDER[y.suit] end
    return x.rank < y.rank
  end)
  table.sort(wild, byRank)
  for _, c in ipairs(plain) do out[#out + 1] = c end
  for _, c in ipairs(wild) do out[#out + 1] = c end
  return out
end

return melds
