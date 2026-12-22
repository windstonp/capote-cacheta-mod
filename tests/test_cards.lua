local t = require("t"); local cards = require("cacheta.cards"); local rng = require("cacheta.rng")
t.test("shoe_has_104_cards_two_of_each", function()
  local s = cards.newShoe(2); t.eq(#s, 104)
  local seen, ids = {}, {}
  for _, c in ipairs(s) do local k = c.rank .. c.suit; seen[k] = (seen[k] or 0) + 1; ids[c.id] = true end
  for _, n in pairs(seen) do t.eq(n, 2) end
  for i = 1, 104 do t.ok(ids[i]) end
end)
t.test("shuffle_is_deterministic_per_seed", function()
  local a = cards.shuffle(cards.newShoe(2), rng.new(7)); local b = cards.shuffle(cards.newShoe(2), rng.new(7))
  local c = cards.shuffle(cards.newShoe(2), rng.new(8))
  t.eq(a[1].id .. "," .. a[10].id, b[1].id .. "," .. b[10].id); t.ok(a[1].id ~= c[1].id or a[2].id ~= c[2].id)
end)
t.test("rng_stays_in_range_and_covers_it", function()
  local r, hit = rng.new(1), {}
  for _ = 1, 1000 do local v = r(6); t.ok(v >= 1 and v <= 6); hit[v] = true end
  for v = 1, 6 do t.ok(hit[v]) end
end)
t.test("asset_paths", function()
  t.eq(cards.assetPath({ rank = 1, suit = "S" }), "/Game/0_Game/Betejack/Data/Cards/Spades/DA_Card_A_Spades.DA_Card_A_Spades")
  t.eq(cards.assetPath({ rank = 10, suit = "H" }), "/Game/0_Game/Betejack/Data/Cards/Hearts/DA_Card_10_Hearts.DA_Card_10_Hearts")
  t.eq(cards.assetPath({ rank = 12, suit = "D" }), "/Game/0_Game/Betejack/Data/Cards/Diamonds/DA_Card_Q_Diamonds.DA_Card_Q_Diamonds")
end)
t.test("hand_parser_and_ranks", function()
  local h = cards.hand("10H QD AS")
  t.eq({ h[1].rank, h[2].rank, h[3].rank }, { 10, 12, 1 }); t.eq({ h[1].suit, h[2].suit, h[3].suit }, { "H", "D", "S" })
  t.eq(cards.nextRank(13), 1); t.eq(cards.nextRank(1), 2); t.eq(cards.rankLabel(11), "J")
end)

t.test("atlas_index_matches_game_atlas", function()
  local h = cards.hand("AD AH AC 2S KC")
  t.eq(cards.atlasIndex(h[1]), 0); t.eq(cards.atlasIndex(h[2]), 2); t.eq(cards.atlasIndex(h[3]), 3)
  t.eq(cards.atlasIndex(h[4]), 5); t.eq(cards.atlasIndex(h[5]), 51)
end)
