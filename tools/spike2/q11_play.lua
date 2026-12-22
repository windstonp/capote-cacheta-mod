-- Q11: toca um MetaSound do jogo pelo caminho.
local path = PATH or "/Game/0_Game/Sound/MS_PlayCard.MS_PlayCard"
local s = StaticFindObject(path); if not (s and s:IsValid()) then s = LoadAsset(path) end
local gs = StaticFindObject("/Script/Engine.Default__GameplayStatics")
gs:PlaySound2D(FindFirstOf("CapoteTrucoGameMode"):GetWorld(), s, 1, 1, 0, nil, nil, true)
p("tocou", s:GetFullName())
