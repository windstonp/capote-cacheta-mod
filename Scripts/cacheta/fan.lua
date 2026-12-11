-- Posições do leque para n cartas, a partir de fan_data (9 posições).
local data = require("cacheta.fan_data")

local fan = {}

local function copy(x)
  return {
    loc = { X = x.loc.X, Y = x.loc.Y, Z = x.loc.Z },
    rot = { Pitch = x.rot.Pitch, Yaw = x.rot.Yaw, Roll = x.rot.Roll },
  }
end

function fan.slots(n)
  local base, out = data.slots, {}
  if n <= #base then
    local first = (#base - n) // 2 + 1
    for i = first, first + n - 1 do out[#out + 1] = copy(base[i]) end
    return out
  end
  for i = 1, #base do out[i] = copy(base[i]) end
  local a, b, steps = base[1], base[#base], #base - 1
  for k = 1, n - #base do
    local x = copy(b)
    for _, axis in ipairs({ "X", "Y", "Z" }) do x.loc[axis] = b.loc[axis] + k * (b.loc[axis] - a.loc[axis]) / steps end
    for _, axis in ipairs({ "Pitch", "Yaw", "Roll" }) do x.rot[axis] = b.rot[axis] + k * (b.rot[axis] - a.rot[axis]) / steps end
    out[#out + 1] = x
  end
  return out
end

return fan
