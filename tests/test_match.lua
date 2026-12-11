local t = require("t"); local rng = require("cacheta.rng"); local Match = require("cacheta.match")

local function newMatch(firstDealer)
  return Match.new({
    players = { { name = "Você", bot = false }, { name = "Zé", bot = true }, { name = "Cida", bot = true }, { name = "Tião", bot = true } },
    rand = rng.new(21), firstDealer = firstDealer,
  })
end

t.test("lives_start_at_config", function()
  local m = newMatch()
  t.eq(m.lives, { 5, 5, 5, 5 }); t.eq(m:alive(), { 1, 2, 3, 4 }); t.eq(m.over, false)
end)

t.test("normal_batida_costs_one", function()
  local m = newMatch(); m:startRound()
  local out = m:finishRound({ seat = 2, livesLost = 1 })
  t.eq(m.lives, { 4, 5, 4, 4 }); t.eq(out.eliminated, {}); t.eq(out.winner, nil)
end)

t.test("ten_costs_two", function()
  local m = newMatch(); m:startRound()
  m:finishRound({ seat = 2, livesLost = 2 })
  t.eq(m.lives, { 3, 5, 3, 3 })
end)

t.test("zero_lives_eliminates_and_last_wins", function()
  local m = newMatch(); m:startRound()
  m.lives = { 1, 1, 5, 1 }
  local out = m:finishRound({ seat = 3, livesLost = 2 })
  t.eq(out.eliminated, { 1, 2, 4 }); t.eq(out.winner, 3)
  t.eq(m.winner, 3); t.eq(m.over, true); t.eq(m.lives, { 0, 0, 5, 0 })
end)

t.test("draw_round_changes_nothing", function()
  local m = newMatch(); m:startRound()
  local out = m:finishRound({ draw = true })
  t.eq(m.lives, { 5, 5, 5, 5 }); t.eq(out.eliminated, {}); t.eq(out.winner, nil)
end)

t.test("dealer_rotates_skipping_eliminated", function()
  local m = newMatch(1)
  local r1 = m:startRound(); t.eq(m.dealer, 1); t.eq(r1.turn, 2)
  m.lives[2] = 0
  local r2 = m:startRound()
  t.eq(m.dealer, 3); t.eq(r2.hands[2], nil); t.eq(m.round, r2); t.eq(r2.turn, 4)
end)

t.test("first_dealer_is_drawn_when_not_given", function()
  local m = newMatch(); m:startRound()
  t.ok(m.dealer >= 1 and m.dealer <= 4)
end)
