local t = require("t"); local cards = require("cacheta.cards"); local bot = require("cacheta.bot")
local W = 5
local function find(hand, label)
  for _, c in ipairs(hand) do if cards.rankLabel(c.rank) .. c.suit == label then return c end end
end

t.test("takes_lixo_that_completes_trinca", function()
  local h = cards.hand("7C 7D 2S 9H JD KC 3D 8S QH")
  t.eq(bot.chooseDraw(h, cards.hand("7S")[1], W), "lixo")
end)

t.test("always_takes_lixo_coringa", function()
  local h = cards.hand("7C 7D 2S 9H JD KC 3D 8S QH")
  t.eq(bot.chooseDraw(h, cards.hand("5D")[1], W), "lixo")
end)

t.test("monte_when_lixo_empty_or_useless", function()
  local h = cards.hand("7C 7D 2S 9H JD KC 3D 8S QH")
  t.eq(bot.chooseDraw(h, nil, W), "monte")
  t.eq(bot.chooseDraw(h, cards.hand("AH")[1], W), "monte")
end)

t.test("discards_isolated_card", function()
  local h = cards.hand("7C 7D 7H 2S 3S 4S 9D 9H 9C KC")
  t.eq(bot.chooseDiscard(h, W, nil), find(h, "KC").id)
end)

t.test("keeps_coringa", function()
  local h = cards.hand("7C 7D 7H 2S 3S 4S 9D 9H 5C KC")
  t.ok(bot.chooseDiscard(h, W, nil) ~= find(h, "5C").id)
end)

t.test("respects_forbidden", function()
  local h = cards.hand("7C 7D 7H 2S 3S 4S 9D 9H 9C KC")
  local kc = find(h, "KC").id
  local d = bot.chooseDiscard(h, W, kc)
  t.ok(d ~= kc); t.ok(d ~= nil)
end)

t.test("keeps_near_pairs", function()
  local h = cards.hand("7C 7D 7H 7S 2S 3S 4S 9D 9H KC")
  t.eq(bot.chooseDiscard(h, W, nil), find(h, "KC").id)
end)
