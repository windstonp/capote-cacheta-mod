-- Q3: tamanho real da carta do Truco (na mão) e da carta do 21 da Bete (caixa do mesh × escala do componente).
local function size(meshComp)
  local sm = meshComp.StaticMesh
  local b = sm:GetBounds(); local e = b.BoxExtent
  local s = meshComp:K2_GetComponentScale()
  return ("mesh %s extent %.2f %.2f %.2f, escala mundo %.3f %.3f %.3f -> %.1f x %.1f x %.1f cm"):format(
    sm:GetFName():ToString(), e.X, e.Y, e.Z, s.X, s.Y, s.Z, 2 * e.X * s.X, 2 * e.Y * s.Y, 2 * e.Z * s.Z)
end
local t = G.q3[1]; p("truco", size(t.CardMesh)); p("truco actor scale", t:GetActorScale3D().X)
local cls = StaticFindObject("/Game/0_Game/Betejack/Actors/BP_CardBeteJack.BP_CardBeteJack_C")
if not (cls and cls:IsValid()) then cls = LoadAsset("/Game/0_Game/Betejack/Actors/BP_CardBeteJack.BP_CardBeteJack_C") end
local a = G.q3bete
if not (a and a:IsValid()) then
  a = FindFirstOf("GameModeBase"):GetWorld():SpawnActor(cls, { X = 0, Y = 0, Z = -1000 }, { Pitch = 0, Yaw = 0, Roll = 0 })
end
p("bete", size(a.CardMesh)); local s = a:GetActorScale3D(); p("bete actor scale", s.X, s.Y, s.Z)
G.q3bete = a
