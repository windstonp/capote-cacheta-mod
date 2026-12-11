-- Q6: cria linhas próprias com o widget de objetivo do jogo (W_TutorialEntry_C) e posiciona no canto.
local pc = FindFirstOf("CapoteTrucoGameMode"):GetControllerForSeat(0)
local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
local cls = StaticFindObject("/Game/0_Game/Shared/Tutorial/W_TutorialEntry.W_TutorialEntry_C")
if not (cls and cls:IsValid()) then cls = LoadAsset("/Game/0_Game/Shared/Tutorial/W_TutorialEntry.W_TutorialEntry_C") end
G.q6lines = G.q6lines or {}
local texts = LINES or { "Sua vez: compre do monte ou do lixo  ·  Coringa: J", "A/D: escolher  ·  E: comprar  ·  Espaço: ver a mão", "Essa carta veio do lixo: descarte outra" }
for i, t in ipairs(texts) do
  local w = G.q6lines[i]
  if not (w and w:IsValid()) then w = wbl:Create(pc, cls, pc); w:AddToViewport(20); G.q6lines[i] = w end
  w.TextBlock_105:SetText(FText(t))
  w:SetPositionInViewport({ X = 60, Y = 120 + (i - 1) * 70 }, true)
  w:SetVisibility(4)
end
p("linhas", #texts)
