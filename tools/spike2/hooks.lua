-- Q2/Q4/Q12: ganchos que só gravam no events.txt do CachetaDev (L). Rode uma vez por sessão do jogo.
if G.spikeHooks then p("ja registrados"); return end
G.spikeHooks = true
local names = {
  "/Script/Capote.CapotePlayerController:RouteLookAtCardsInput",
  "/Script/Capote.CapotePlayerController:BP_RouteLookAtCardsInput",
  "/Script/Capote.CapoteCharacter:BP_OnTrucoLookingAtHandChanged",
  "/Script/Capote.CapotePlayerController:TrucoSelectNextCard",
  "/Script/Capote.CapotePlayerController:TrucoSelectPreviousCard",
  "/Script/Capote.CapotePlayerController:TrucoSelectCardDelta",
  "/Script/Capote.CapotePlayerController:TrucoConfirmSelectedCard",
  "/Script/Capote.CapotePlayerController:TrucoToggleCardSelection",
  "/Script/Capote.CapotePlayerController:RoutePauseInput",
  "/Script/Capote.CapoteCharacter:BP_OnTrucoCardSelectionMoved",
  "/Script/Capote.CapoteCharacter:BP_OnTrucoCardArrowsVisibilityChanged",
}
for _, n in ipairs(names) do
  local ok, err = pcall(RegisterHook, n, function(ctx, a1)
    local extra = ""
    if a1 ~= nil then pcall(function() extra = " arg=" .. tostring(a1:get()) end) end
    L("hook " .. n:match(":(.*)") .. extra)
  end)
  p(n:match(":(.*)"), ok and "ok" or ("falhou: " .. tostring(err)))
end
local ok, err = pcall(RegisterLoadMapPreHook, function()
  local gi = FindFirstOf("CapoteGameInstance")
  L("loadmap pre; gi valido=" .. tostring(gi ~= nil and gi:IsValid()))
end)
p("LoadMapPreHook", ok and "ok" or tostring(err))
