-- Q5: por 25 s, grava no events.txt cada tecla vista pelo PlayerController (mesmo engolida pelo contexto).
G.q5until = os.clock() + 25
if not G.q5loop then
  G.q5loop = true
  local keys = { "E", "A", "D", "SpaceBar", "LeftShift", "H", "B" }
  LoopInGameThreadWithDelay(30, function()
    if os.clock() > (G.q5until or 0) then return end
    local gm = FindFirstOf("CapoteTrucoGameMode"); if not (gm and gm:IsValid()) then return end
    local pc = gm:GetControllerForSeat(0); if not (pc and pc:IsValid()) then return end
    for _, k in ipairs(keys) do
      if pc:WasInputKeyJustPressed({ KeyName = FName(k) }) then L("tecla vista: " .. k) end
    end
  end)
end
local pc = FindFirstOf("CapoteTrucoGameMode"):GetControllerForSeat(0)
local st = {}; FindFirstOf("TrucoTutorialSubsystem"):GetCurrentStep(st)
p("look", pc:IsTrucoLookingAtHand())
