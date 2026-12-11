-- Q6: plaquinha do assento da frente (seatTop): nome, vidas, sem "parceiro".
local vm = FindFirstOf("CapoteRiveTrucoHud").VM
local o = {}; vm:GetViewModelValue("seatTop", o); local s = o.OutViewModel
local function bool(f) local b = {}; pcall(function() s:GetBoolValue(f, b) end); return tostring(b.OutValue) end
local function num(f) local n = {}; pcall(function() s:GetNumberValue(f, n) end); return tostring(n.OutNumber) end
p("antes", "Lives=" .. num("Lives"), "partner=" .. bool("partner"), "Held=" .. bool("Held"), "Hidden=" .. bool("Hidden"), "Turn=" .. bool("Turn"), "pe=" .. bool("pe"), "crown=" .. bool("crown"))
if SET then
  s:SetStringValue("Name", "Cida"); s:SetNumberValue("Lives", 3); s:SetBoolValue("partner", false)
  s:SetStringValue("Status", "3 vidas")
end
