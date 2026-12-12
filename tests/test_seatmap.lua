local t = require("t"); local seatmap = require("cacheta.net.seatmap")

t.test("you_are_seat_one_and_the_rest_follow_the_turn", function()
  local m = seatmap.new(3, 4)
  t.eq({ m.toLocal(3), m.toLocal(4), m.toLocal(1), m.toLocal(2) }, { 1, 2, 3, 4 })
  for g = 1, 4 do t.eq(m.toGlobal(m.toLocal(g)), g) end
end)

t.test("two_players", function()
  local m = seatmap.new(2, 2)
  t.eq({ m.toLocal(2), m.toLocal(1) }, { 1, 2 })
end)

t.test("a_spectator_keeps_the_table_order", function()
  local m = seatmap.new(nil, 4)
  for g = 1, 4 do t.eq(m.toLocal(g), g); t.eq(m.toGlobal(g), g) end
end)
