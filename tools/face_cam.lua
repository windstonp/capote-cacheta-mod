-- Põe G.card na frente da câmera, em pé, de frente para ela (teste do atlas). Use V = índice.
local a = G.card
local pcm = FindFirstOf("PlayerCameraManager")
local l, r = pcm:GetCameraLocation(), pcm:GetCameraRotation()
local km = StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
local f = km:GetForwardVector({ Pitch = 0, Yaw = r.Yaw, Roll = 0 })
a:K2_SetActorLocationAndRotation({ X = l.X + f.X * 45, Y = l.Y + f.Y * 45, Z = l.Z - 3 }, { Pitch = 0, Yaw = r.Yaw + 90, Roll = 90 }, false, {}, false)
G.mid:SetScalarParameterValue(FName("CardMaterialValue"), V or 1)
p("ok", V)
