-- Q2: a que as câmeras do pawn estão presas, e o estado da animação.
local pc = FindFirstOf("CapoteTrucoGameMode"):GetControllerForSeat(0); local pawn = pc.Pawn
local comps = pawn:K2_GetComponentsByClass(StaticFindObject("/Script/Engine.SceneComponent"))
for i = 1, #comps do
  local c = comps[i]:get(); local par = c:GetAttachParent()
  local r = c:K2_GetComponentRotation(); local l = c:K2_GetComponentLocation()
  p(c:GetClass():GetFName():ToString(), c:GetFName():ToString(), "pai=" .. ((par and par:IsValid()) and par:GetFName():ToString() or "-"),
    "sock=" .. c:GetAttachSocketName():ToString(), ("%.0f %.0f %.0f / %.0f %.0f %.0f"):format(l.X, l.Y, l.Z, r.Pitch, r.Yaw, r.Roll))
end
local cr = pc:GetControlRotation(); p("control", cr.Pitch, cr.Yaw, cr.Roll)
local ai = pawn.Mesh:GetAnimInstance(); p("anim", ai:GetClass():GetFullName())
