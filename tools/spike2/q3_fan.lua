-- Q3: HandFanConfig, as cartas do Truco do assento 0 relativas ao CardsParent e ao socket, escala.
local gm = FindFirstOf("CapoteTrucoGameMode"); local pc = gm:GetControllerForSeat(0); local pawn = pc.Pawn; local d = gm.TrucoDeck
local cfg = d.HandFanConfig
local function v3(x) return ("{X=%.3f,Y=%.3f,Z=%.3f}"):format(x.X, x.Y, x.Z) end
local function r3(x) return ("{Pitch=%.3f,Yaw=%.3f,Roll=%.3f}"):format(x.Pitch, x.Yaw, x.Roll) end
p("bUseCharacterHandFan", tostring(d.bUseCharacterHandFan))
p("SocketName", cfg.SocketName:ToString(), "MoveDuration", cfg.MoveDuration)
p("MultiCardForwardOffset", cfg.MultiCardForwardOffset, "SingleCardForwardOffset", cfg.SingleCardForwardOffset)
p("PostFanSubtractOffset", v3(cfg.PostFanSubtractOffset), "FanTransformScale", v3(cfg.FanTransformScale))
p("PerCardZOffset", cfg.PerCardZOffset, "FanAngleMultiplier", cfg.FanAngleMultiplier, "FanAngleStartIndexOffset", cfg.FanAngleStartIndexOffset)
p("SingleCardYaw", cfg.SingleCardYaw, "RotationOffset", r3(cfg.RotationOffset))
local cp = pawn.CardsParent; local km = StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
local cpT = cp:K2_GetComponentToWorld()
p("CardsParent", v3(cp:K2_GetComponentLocation()), r3(cp:K2_GetComponentRotation()), "socket", cp:GetAttachSocketName():ToString())
local mine = {}
for _, c in ipairs(FindAllOf("CapoteTrucoCard") or {}) do
  if c:IsValid() and c.RootComponent:GetAttachParent() ~= nil and c.RootComponent:GetAttachParent():IsValid() then
    local par = c.RootComponent:GetAttachParent()
    if par:GetOwner() == pawn then mine[#mine + 1] = c end
  end
end
p("cartas presas ao pawn", #mine)
for i, c in ipairs(mine) do
  local root = c.RootComponent
  local rel = km:MakeRelativeTransform(c:GetTransform(), cpT)
  p(i, c:GetFName():ToString(), "pai=" .. root:GetAttachParent():GetFName():ToString(), "sock=" .. root:GetAttachSocketName():ToString(), "slot=" .. tostring(c.HandSlotIndex))
  p("  relLoc", v3(root.RelativeLocation), "relRot", r3(root.RelativeRotation), "relScale", v3(root.RelativeScale3D))
  p("  vsCardsParent", v3(rel.Translation), "scale", v3(rel.Scale3D))
  p("  world", v3(c:K2_GetActorLocation()), r3(c:K2_GetActorRotation()), "scale", v3(c:GetActorScale3D()))
end
G.q3 = mine
