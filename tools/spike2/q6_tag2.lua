local w = FindAllOf("CapoteRiveSeatTagWidget")[3]
local ab = w.Board.RiveArtboard; local s = ab.BoundViewModel
p("vm", s and s:IsValid() and s:GetFullName())
local t = {}; s.PropertyNameMap:ForEach(function(k) t[#t + 1] = k:get():ToString() end); table.sort(t); p(table.concat(t, " "))
local vals = {}
for _, f in ipairs(t) do
  local o, b, n = {}, {}, {}
  if pcall(function() s:GetStringValue(f, o) end) and o.OutString and o.OutString:ToString() ~= "" then vals[#vals + 1] = f .. "='" .. o.OutString:ToString() .. "'"
  elseif pcall(function() s:GetNumberValue(f, n) end) and n.OutNumber and n.OutNumber ~= 0 then vals[#vals + 1] = f .. "=" .. n.OutNumber
  elseif pcall(function() s:GetBoolValue(f, b) end) and b.OutValue then vals[#vals + 1] = f .. "=true" end
end
p(table.concat(vals, " | "))
local vm = FindFirstOf("CapoteRiveTrucoHud").VM
for _, f in ipairs({ "seatLeft", "seatTop", "seatRight" }) do local o = {}; vm:GetViewModelValue(f, o); p(f, o.OutViewModel:GetFullName() == s:GetFullName() and "== tag" or o.OutViewModel:GetFullName()) end
