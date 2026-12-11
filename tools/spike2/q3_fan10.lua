-- Q3: leque de N cartas (padrão 10) no card_socket_l pela fórmula candidata.
-- Globais: N, SPREAD (abertura máx.), LIFTI (carta levantada, 1-based), LIFT_AXIS, LIFT.
local cards = require("cacheta.cards")
local gm = FindFirstOf("CapoteTrucoGameMode"); local pawn = gm:GetControllerForSeat(0).Pawn; local d = gm.TrucoDeck
local cfg = d.HandFanConfig
local cls = StaticFindObject("/Game/0_Game/Betejack/Actors/BP_CardBeteJack.BP_CardBeteJack_C")
local w = gm:GetWorld()
local n = N or 10; local maxSpread = SPREAD or 54; local K = 0.298
for _, t in ipairs(G.q3) do t:SetActorHiddenInGame(true) end
for _, a in ipairs(G.q3h or {}) do if a:IsValid() then a:SetActorHiddenInGame(true) end end
G.q10 = G.q10 or {}
local R = cfg.MultiCardForwardOffset * cfg.FanTransformScale.X
local base = cfg.FanAngleMultiplier * 1.5
local center = cfg.FanAngleMultiplier * (1.5 * (3 - 1) / 2 - cfg.FanAngleStartIndexOffset)
local step = n > 1 and math.min(base, maxSpread / (n - 1)) or 0
local ranks = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13 }
for i = 1, 12 do if G.q10[i] and G.q10[i]:IsValid() then G.q10[i]:SetActorHiddenInGame(i > n) end end
for i = 1, n do
  local a = G.q10[i]
  if not (a and a:IsValid()) then
    a = w:SpawnActor(cls, { X = 0, Y = 0, Z = -1000 }, { Pitch = 0, Yaw = 0, Roll = 0 }); G.q10[i] = a
    a.CardMesh:SetCustomPrimitiveDataFloat(0, cards.atlasIndex({ rank = ranks[i], suit = (i % 2 == 0) and "H" or "S" }))
  end
  a:SetActorHiddenInGame(false)
  a:K2_AttachToComponent(pawn.Mesh, cfg.SocketName, 2, 2, 2, true)
  local k = (i - 1) - (n - 1) / 2
  local th = center + k * step
  local loc = { X = R * math.sin(math.rad(th)) - cfg.PostFanSubtractOffset.X,
                Y = -R * math.cos(math.rad(th)) - cfg.PostFanSubtractOffset.Y,
                Z = k * cfg.PerCardZOffset - cfg.PostFanSubtractOffset.Z }
  if LIFTI == i then loc[LIFT_AXIS or "Y"] = loc[LIFT_AXIS or "Y"] + (LIFT or -1.5) end
  a.RootComponent:K2_SetRelativeLocationAndRotation(loc, { Pitch = 0, Yaw = th, Roll = 0 }, false, {}, false)
  a:SetActorScale3D({ X = 0.18321 * K, Y = 0.26743 * K, Z = 0.18321 * K })
end
p("n", n, "step", step, "center", center, "R", R)
