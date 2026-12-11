-- Q4: mapeamentos dos contextos de entrada (ação → tecla) e contextos ativos.
local function dump(path)
  local imc = StaticFindObject(path)
  if not imc or not imc:IsValid() then p(path, "NAO ACHADO"); return end
  local maps = imc.DefaultKeyMappings and imc.DefaultKeyMappings.Mappings or imc.Mappings
  p(path, "n=" .. #maps)
  for i = 1, #maps do
    local m = maps[i]
    local a = m.Action; local an = (a and a:IsValid()) and a:GetFName():ToString() or "?"
    p("  ", an, m.Key.KeyName:ToString())
  end
end
dump("/Game/0_Game/Input/IMC_Player.IMC_Player")
dump("/Game/0_Game/Input/Truco/IMC_Truco.IMC_Truco")
local pc = FindFirstOf("CapoteTrucoGameMode"):GetControllerForSeat(0)
for _, n in ipairs({ "TrucoRevealCardsAction", "TrucoLeftAction", "TrucoRightAction", "TrucoActionAction", "TrucoTipsAction", "SharedPlayerInputMappingContext" }) do
  local ok, v = pcall(function() local o = pc[n]; return (o and o:IsValid()) and o:GetFullName() or "nil" end)
  p(n, ok and v or ("erro " .. tostring(v)))
end
