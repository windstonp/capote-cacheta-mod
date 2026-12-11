local vm = FindFirstOf("CapoteRiveTrucoHud").VM
for _, f in ipairs({ "layout", "intro", "observer", "countdown", "yourTurn", "tournament", "trick1" }) do
  local o = {}; local ok = pcall(function() vm:GetEnumValue(f, o) end)
  local b = {}; local okb = pcall(function() vm:GetBoolValue(f, b) end)
  local n = {}; local okn = pcall(function() vm:GetNumberValue(f, n) end)
  p(f, "enum=" .. tostring(ok and o.EnumValue and o.EnumValue:ToString()), "bool=" .. tostring(okb and b.OutValue), "num=" .. tostring(okn and n.OutNumber))
end
