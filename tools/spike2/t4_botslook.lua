-- T4: bots levantam (ON=true) ou abaixam a mão, como no Truco.
local gm = FindFirstOf("CapoteTrucoGameMode")
for i = 1, 3 do
  local pawn = gm:GetControllerForSeat(i).Pawn
  pawn:BP_OnTrucoLookingAtHandChanged(ON ~= false)
end
p("bots olhando", tostring(ON ~= false))
