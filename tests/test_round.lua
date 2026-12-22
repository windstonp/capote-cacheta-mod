local t = require("t"); local cards = require("cacheta.cards"); local rng = require("cacheta.rng"); local Round = require("cacheta.round")

local function newRound() return Round.new({ seats = { 1, 2, 3, 4 }, dealer = 4, rand = rng.new(11) }) end
local function allIds(r)
  local ids, n = {}, 0
  local function add(c) t.ok(not ids[c.id], "id repetido " .. c.id); ids[c.id] = true; n = n + 1 end
  for _, h in pairs(r.hands) do for _, c in ipairs(h) do add(c) end end
  for _, c in ipairs(r.monte) do add(c) end
  for _, c in ipairs(r.lixo) do add(c) end
  add(r.vira)
  return n
end

t.test("deal_and_vira", function()
  local r = newRound()
  for s = 1, 4 do t.eq(#r.hands[s], 9) end
  t.eq(#r.monte, 67); t.eq(#r.lixo, 0)
  t.eq(r.coringaRank, cards.nextRank(r.vira.rank))
  t.eq(r.turn, 1); t.eq(r.phase, "draw")
end)

t.test("cards_are_conserved", function()
  local r = newRound()
  for _ = 1, 12 do
    local s = r.turn
    t.ok(r:draw(s, "monte"))
    t.ok(r:discard(s, r.hands[s][1].id))
  end
  t.eq(allIds(r), 104)
end)

t.test("turn_and_phase_errors", function()
  local r = newRound()
  local ok, err = r:draw(2, "monte"); t.eq(ok, nil); t.eq(err, "not_your_turn")
  ok, err = r:discard(1, r.hands[1][1].id); t.eq(ok, nil); t.eq(err, "wrong_phase")
  ok, err = r:draw(1, "lixo"); t.eq(ok, nil); t.eq(err, "lixo_empty")
end)

t.test("draw_then_discard_passes_turn", function()
  local r = newRound()
  local c = r:draw(1, "monte"); t.eq(#r.hands[1], 10)
  t.ok(r:discard(1, c.id)); t.eq(#r.hands[1], 9)
  t.eq(r.lixo[#r.lixo].id, c.id); t.eq(r.turn, 2); t.eq(r.phase, "draw")
end)

t.test("cannot_discard_card_taken_from_lixo", function()
  local r = newRound()
  r:draw(1, "monte"); r:discard(1, r.hands[1][1].id)
  local c = r:draw(2, "lixo")
  local ok, err = r:discard(2, c.id); t.eq(ok, nil); t.eq(err, "cannot_discard_lixo_card")
  local ok2, err2 = r:discard(2, 99999); t.eq(ok2, nil); t.eq(err2, "card_not_in_hand")
end)

t.test("empty_monte_reshuffles_lixo_but_top", function()
  local r = newRound()
  local lixo = cards.hand("2C 3C 4C")
  r.monte, r.lixo = {}, { lixo[1], lixo[2], lixo[3] }
  local c, reshuffled = r:draw(1, "monte")
  t.ok(c.id == lixo[1].id or c.id == lixo[2].id); t.eq(reshuffled, true)
  t.eq(#r.lixo, 1); t.eq(r.lixo[1].id, lixo[3].id); t.eq(#r.monte, 1)
end)

t.test("no_cards_left_draws_round", function()
  local r = newRound()
  r.monte, r.lixo = {}, cards.hand("4C")
  local c, err = r:draw(1, "monte")
  t.eq(c, nil); t.eq(err, "round_drawn"); t.eq(r.phase, "over"); t.eq(r.result.draw, true)
end)

t.test("bater_normal_and_ten", function()
  local r = newRound()
  r.coringaRank = 5
  r.hands[1] = cards.hand("7C 7D 7H 2S 3S 4S 9D 9H 9C")
  local kc = cards.hand("KC")[1]; r.monte[#r.monte + 1] = kc
  r:draw(1, "monte")
  local res = r:bater(1)
  t.ok(res, "devia bater"); t.eq(res.ten, false); t.eq(res.livesLost, 1); t.eq(res.seat, 1)
  t.eq(r.lixo[#r.lixo].id, kc.id); t.eq(r.phase, "over"); t.eq(r.result, res)

  local r2 = newRound()
  r2.coringaRank = 5
  r2.hands[1] = cards.hand("7C 7D 7H 2S 3S 4S 9D 9H 9C")
  r2.monte[#r2.monte + 1] = cards.hand("5H")[1]
  r2:draw(1, "monte")
  local res2 = r2:bater(1)
  t.ok(res2, "devia bater de 10"); t.eq(res2.ten, true); t.eq(res2.livesLost, 2); t.eq(res2.discard, nil)
end)

t.test("bater_without_batida_fails", function()
  local r = newRound()
  r.coringaRank = 5
  r.hands[1] = cards.hand("7C 7D 2S 3S 9D 9H JC QD KH")
  r.monte[#r.monte + 1] = cards.hand("AC")[1]
  r:draw(1, "monte")
  local ok, err = r:bater(1); t.eq(ok, nil); t.eq(err, "not_a_batida")
  t.eq(r:canBater(1), nil)
end)

t.test("batida_cannot_discard_card_taken_from_lixo", function()
  local r = newRound()
  r.coringaRank = 5
  r:draw(1, "monte"); r:discard(1, r.hands[1][1].id)
  r.hands[2] = cards.hand("7C 7D 7H 2S 3S 4S 9D 9H 9C")
  local kc = cards.hand("KC")[1]; r.lixo[#r.lixo + 1] = kc
  r:draw(2, "lixo")
  t.eq(r:canBater(2), nil)
  local ok, err = r:bater(2); t.eq(ok, nil); t.eq(err, "not_a_batida")
end)
