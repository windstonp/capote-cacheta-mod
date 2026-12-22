-- Q1: onde estão o deck, o centro da mesa, a cabeça do assento 0 e as câmeras do pawn.
local gm = FindFirstOf("CapoteTrucoGameMode"); local pc = gm:GetControllerForSeat(0); local d = gm.TrucoDeck
local function v(l) return ("%.0f %.0f %.0f"):format(l.X, l.Y, l.Z) end
p("deck", v(d:K2_GetActorLocation()), "centro", v(d.TableCenter:K2_GetComponentLocation()))
p("slot0", v(d.Seat0CameraSlot:K2_GetComponentLocation()), "anchor0", v(d.Seat0Anchor:K2_GetComponentLocation()))
local pawn = pc.Pawn
p("pawn", pawn:GetFullName(), v(pawn:K2_GetActorLocation()))
p("head", v(pawn.Mesh:GetSocketLocation(FName("head"))))
local comps = pawn:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.CameraComponent"))
for i = 1, #comps do local c = comps[i]:get(); p("cam", c:GetFName():ToString(), v(c:K2_GetComponentLocation()), tostring(c:IsActive())) end
p("possessed", tostring(pc.Pawn == gm:GetControllerForSeat(0).Pawn))
