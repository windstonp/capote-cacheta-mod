local t = require("t"); local cards = require("cacheta.cards"); local melds = require("cacheta.melds"); local rng = require("cacheta.rng")
local W = 5
local function M(s, w) return melds.isMeld(cards.hand(s), w or W) end
local function ids(list) local out = {}; for _, c in ipairs(list) do out[#out + 1] = c.id end; table.sort(out); return out end
local function count(ms) local n = 0; for _, m in ipairs(ms) do n = n + #m end; return n end

t.test("trincas", function()
  t.ok(M("7C 7D 7H"), "7C 7D 7H"); t.ok(M("7C 7D 7H 7S"), "7C 7D 7H 7S")
  t.ok(not M("7C 7C 7D"), "naipe repetido"); t.ok(not M("7C 7D"), "duas cartas"); t.ok(not M("7C 7D 7H 7S 9C"), "cinco cartas")
  t.ok(M("7C 7D 5H"), "coringa completa trinca"); t.ok(not M("7C 5D 5H"), "dois coringas")
end)

t.test("sequencias", function()
  t.ok(M("3H 4H 5S 6H"), "coringa no meio"); t.ok(not M("3H 4H 6H"), "buraco sem coringa")
  t.ok(M("9S 10S JS QS KS AS"), "sequência longa até o Ás")
  t.ok(not M("3H 4D 6H"), "naipes misturados"); t.ok(not M("3H 3H 4H"), "valor repetido")
end)

t.test("ace_high_low_and_natural_coringa", function()
  t.ok(M("AH 2H 3H"), "Ás baixo"); t.ok(M("QH KH AH"), "Ás alto"); t.ok(not M("KH AH 2H"), "não dá a volta")
  t.ok(M("4H 5H 6H"), "5H natural"); t.ok(M("4H 5H 6H 5C"), "5H natural e 5C coringa")
end)

t.test("best_counts_covered_cards", function()
  local b = melds.best(cards.hand("7C 7D 7H 2S 3S 4S 9D 9H KC"), W)
  t.eq(count(b.melds), 6); t.eq(#b.loose, 3)
end)

t.test("batida_with_discard", function()
  local h = cards.hand("7C 7D 7H 2S 3S 4S 9D 9H 9C KC")
  local b = melds.findBatida(h, W)
  t.ok(b, "devia bater"); t.eq(b.discard.id, h[10].id); t.eq(b.ten, false); t.eq(count(b.melds), 9)
end)

t.test("batida_of_ten", function()
  local b = melds.findBatida(cards.hand("7C 7D 7H 2S 3S 4S 9D 9H 9C 5H"), W)
  t.ok(b, "devia bater de 10"); t.eq(b.ten, true); t.eq(b.discard, nil); t.eq(count(b.melds), 10)
end)

t.test("no_batida_with_two_loose", function()
  t.eq(melds.findBatida(cards.hand("7C 7D 7H 2S 3S 4S 9D 9H KC QD"), W), nil)
end)

t.test("sort_puts_melds_first", function()
  local h = cards.hand("9D KC 7C 2S 9H 7D 3S 7H 4S")
  local sorted = melds.sortForDisplay(h, W)
  t.eq(#sorted, 9)
  local first6 = {}; for i = 1, 6 do first6[i] = sorted[i] end
  t.eq(ids(first6), ids({ h[3], h[6], h[8], h[4], h[7], h[9] }))
end)

t.test("fast_enough", function()
  local r = rng.new(3)
  local start = os.clock()
  for _ = 1, 200 do
    local shoe = cards.shuffle(cards.newShoe(2), r)
    local hand = {}; for i = 1, 10 do hand[i] = shoe[i] end
    melds.findBatida(hand, r(13))
  end
  local took = os.clock() - start
  t.ok(took < 2, "levou " .. took .. " s")
end)

t.test("candidates_match_bruteforce", function()
  local r = rng.new(17)
  for _ = 1, 60 do
    local shoe = cards.shuffle(cards.newShoe(2), r)
    local hand = {}; for i = 1, 10 do hand[i] = shoe[i] end
    local w = r(13)
    local brute = {}
    for mask = 1, (1 << 10) - 1 do
      local cs = {}
      for i = 1, 10 do if mask & (1 << (i - 1)) ~= 0 then cs[#cs + 1] = hand[i] end end
      if #cs >= 3 and melds.isMeld(cs, w) then brute[#brute + 1] = mask end
    end
    local fast = melds.candidates(hand, w)
    table.sort(brute); table.sort(fast)
    t.eq(fast, brute)
  end
end)

t.test("analyze_shares_work_between_removals", function()
  local h = cards.hand("7C 7D 7H 2S 3S 4S 9D 9H 9C KC")
  local a = melds.analyze(h, W)
  t.eq(a.covered(a.full), 9)
  t.eq(a.covered(a.full & ~(1 << 9)), 9)   -- sem o KC, tudo em jogos
  t.eq(a.covered(a.full & ~(1 << 0)), 6)   -- sem o 7C, a trinca de 7 cai
  local ms, loose = a.rebuild(a.full)
  t.eq(#loose, 1); t.eq(loose[1].id, h[10].id); t.eq(#ms, 3)
end)
