-- Q6: cria o HUD do modo Capote (Fodinha) na mesa e grava o VM e o ValidationState.
local gm = FindFirstOf("CapoteTrucoGameMode"); local pc = gm:GetControllerForSeat(0)
local wbl = StaticFindObject("/Script/UMG.Default__WidgetBlueprintLibrary")
local cls = StaticFindObject("/Script/CapoteUI.CapoteRiveCapoteHud")
if not (G.q6cap and G.q6cap:IsValid()) then
  G.q6cap = wbl:Create(pc, cls, pc)
  G.q6cap:AddToViewport(10)
end
p("hud", G.q6cap:GetFullName(), "vm", tostring(G.q6cap.VM and G.q6cap.VM:IsValid()))
