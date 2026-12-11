-- Q2: o BP_CardCharacter tem lookingAtCards (replicado) e o evento "Set Looking At Cards".
local pc = FindFirstOf("CapoteTrucoGameMode"):GetControllerForSeat(0); local pawn = pc.Pawn
local cls = pawn:GetClass(); local chain = {}
while cls and cls:IsValid() do chain[#chain + 1] = cls:GetFName():ToString(); cls = cls:GetSuperStruct() end
p("classes", table.concat(chain, " < "))
p("lookingAtCards antes", tostring(pawn.lookingAtCards))
local ok, err = pcall(function() pawn["Set Looking At Cards"](pawn, true) end)
p("Set Looking At Cards(true)", ok, err)
p("lookingAtCards depois", tostring(pawn.lookingAtCards))
