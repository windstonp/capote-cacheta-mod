local t = require("t"); local fan = require("cacheta.fan"); local fan_data = require("cacheta.fan_data")

t.test("slots_9_match_data", function()
  t.eq(#fan_data.slots, 9)
  t.eq(fan.slots(9), fan_data.slots)
end)

t.test("slots_10_extends_monotonic_yaw", function()
  local s = fan.slots(10)
  t.eq(#s, 10)
  local dir = s[2].rot.Yaw - s[1].rot.Yaw
  t.ok(dir ~= 0, "passo zero")
  for i = 2, 10 do
    local d = s[i].rot.Yaw - s[i - 1].rot.Yaw
    t.ok(d * dir > 0, "Yaw não monótono em " .. i)
  end
  for i = 1, 9 do t.eq(s[i], fan_data.slots[i]) end
end)

t.test("slots_1_is_center", function()
  t.eq(fan.slots(1), { fan_data.slots[5] })
  t.eq(fan.slots(3), { fan_data.slots[4], fan_data.slots[5], fan_data.slots[6] })
end)

t.test("slots_are_copies", function()
  local s = fan.slots(9)
  s[1].loc.X = 999
  t.ok(fan_data.slots[1].loc.X ~= 999)
end)
