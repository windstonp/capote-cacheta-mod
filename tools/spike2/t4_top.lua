-- T4: câmera de cima da mesa (ON=false volta para o personagem).
local gm = FindFirstOf("CapoteTrucoGameMode"); local pc = gm:GetControllerForSeat(0)
if ON == false then pc:SetViewTargetWithBlend(pc.Pawn, 0, 0, 0, false); p("personagem"); return end
local c = gm.TrucoDeck.TableCenter:K2_GetComponentLocation()
local loc = { X = c.X, Y = c.Y, Z = c.Z + (H or 90) }
local rot = { Pitch = -90, Yaw = 90, Roll = 0 }
if not (G.topcam and G.topcam:IsValid()) then
  G.topcam = gm:GetWorld():SpawnActor(StaticFindObject("/Script/Engine.CameraActor"), loc, rot)
end
G.topcam:K2_SetActorLocationAndRotation(loc, rot, false, {}, false)
pc:SetViewTargetWithBlend(G.topcam, 0, 0, 0, false)
local head = pc.Pawn.Mesh:GetSocketLocation(FName("head"))
p("centro", c.X, c.Y, "cabeca", head.X, head.Y)
