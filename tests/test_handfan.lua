local t = require("t"); local handfan = require("cacheta.handfan"); local g = require("cacheta.ue.gamerefs")
local function near(a, b, eps) return math.abs(a - b) <= eps end

t.test("ten_cards_fan_is_symmetric_and_capped", function()
  local a = handfan.angles(10, g.hand)
  for i = 1, 5 do t.ok(near(a[i] + a[11 - i], a[1] + a[10], 1e-6), "simetria " .. i) end
  t.ok(a[10] - a[1] <= g.hand.maxSpread + 1e-6, "abertura")
  t.ok(a[1] < a[2], "da esquerda para a direita")
end)
-- A Cacheta nunca deixa 1 carta na mão; a Tarefa 1 não mediu esse caso (ledger): fica no centro do leque.
t.test("single_card_sits_at_fan_center", function()
  t.eq(handfan.angles(1, g.hand), { g.hand.center })
end)
t.test("lifted_moves_only_along_lift_axis", function()
  local s = handfan.slots(9, g.hand)[5]
  local l = handfan.lifted(s, g.hand)
  t.ok(near(l.loc[g.hand.liftAxis] - s.loc[g.hand.liftAxis], g.hand.lift, 1e-6), "sobe")
  for _, k in ipairs({ "X", "Y", "Z" }) do
    if k ~= g.hand.liftAxis then t.ok(near(l.loc[k], s.loc[k], 1e-9), "parado em " .. k) end
  end
end)
t.test("matches_truco_three_cards", function()
  local got = handfan.slots(3, g.hand)
  for i = 1, 3 do
    local w, s = g.hand.trucoThree[i], got[i]
    for _, k in ipairs({ "X", "Y", "Z" }) do t.ok(near(s.loc[k], w.loc[k], 0.5), ("carta %d loc.%s"):format(i, k)) end
    for _, k in ipairs({ "Pitch", "Yaw", "Roll" }) do t.ok(near(s.rot[k], w.rot[k], 1), ("carta %d rot.%s"):format(i, k)) end
  end
end)
