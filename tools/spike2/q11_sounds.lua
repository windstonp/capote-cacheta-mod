-- Q11: sons do deck do Truco; toca um com PlaySound2D.
local d = FindFirstOf("CapoteTrucoGameMode").TrucoDeck
for _, n in ipairs({ "ShuffleSound", "DealCardSound", "PlayCardSound", "ViraRevealSound" }) do
  local ok, s = pcall(function() return d[n] end)
  p(n, ok and s and s:IsValid() and s:GetFullName() or ("nil " .. tostring(s)))
end
local gs = StaticFindObject("/Script/Engine.Default__GameplayStatics")
local w = FindFirstOf("CapoteTrucoGameMode"):GetWorld()
if PLAY then gs:PlaySound2D(w, d[PLAY], 1, 1, 0, nil, nil, true); p("tocou", PLAY) end
