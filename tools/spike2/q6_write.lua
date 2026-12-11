-- Q6: escreve "TESTE çã ·" em campos do VM do HUD do Truco e lê de volta (o C++ pode sobrescrever).
local w = FindFirstOf("CapoteRiveTrucoHud"); local vm = w.VM
local FIELDS = FIELDS or { "teamA", "teamB", "handValue", "turnHint", "turnLabel", "toast", "badge", "badgeSub", "waitingText", "banner" }
for _, f in ipairs(FIELDS) do
  local o = {}; local okg = pcall(function() vm:GetStringValue(f, o) end)
  local before = okg and o.OutString and o.OutString:ToString() or "?"
  local oks = pcall(function() vm:SetStringValue(f, "TESTE " .. f .. " çã ·") end)
  local o2 = {}; pcall(function() vm:GetStringValue(f, o2) end)
  p(f, "antes=" .. before, "set=" .. tostring(oks), "depois=" .. (o2.OutString and o2.OutString:ToString() or "?"))
end
