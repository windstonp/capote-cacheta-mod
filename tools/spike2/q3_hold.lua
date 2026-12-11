-- Q3: põe 3 cartas do 21 da Bete exatamente onde estão as 3 do Truco (mesmo socket e slots), com faceFix.
-- Uso: FACEFIX = {Pitch,Yaw,Roll} (global) antes de rodar.
local cards = require("cacheta.cards")
local gm = FindFirstOf("CapoteTrucoGameMode"); local pawn = gm:GetControllerForSeat(0).Pawn
local cls = StaticFindObject("/Game/0_Game/Betejack/Actors/BP_CardBeteJack.BP_CardBeteJack_C")
local w = gm:GetWorld(); local km = StaticFindObject("/Script/Engine.Default__KismetMathLibrary")
local fix = FACEFIX or { Pitch = 0, Yaw = 0, Roll = 0 }
G.q3h = G.q3h or {}
local demo = { { rank = 1, suit = "S" }, { rank = 7, suit = "H" }, { rank = 13, suit = "D" } }
local K = SCALE or 0.298
for i, t in ipairs(G.q3) do
  t:SetActorHiddenInGame(HIDE_TRUCO ~= false)
  local a = G.q3h[i]
  if not (a and a:IsValid()) then
    a = w:SpawnActor(cls, { X = 0, Y = 0, Z = -1000 }, { Pitch = 0, Yaw = 0, Roll = 0 }); G.q3h[i] = a
    a.CardMesh:SetCustomPrimitiveDataFloat(0, cards.atlasIndex(demo[i]))
  end
  a:K2_AttachToComponent(pawn.Mesh, FName("card_socket_l"), 2, 2, 2, true)
  local r = t.RootComponent
  local rot = km:ComposeRotators(fix, r.RelativeRotation)
  a.RootComponent:K2_SetRelativeLocationAndRotation(r.RelativeLocation, rot, false, {}, false)
  a:SetActorScale3D({ X = 0.18321 * K * 0.9, Y = 0.26743 * K * 0.9, Z = 0.18321 * K * 0.9 })
end
p("ok", fix.Pitch, fix.Yaw, fix.Roll)
