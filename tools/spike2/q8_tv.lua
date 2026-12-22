-- Q8: TV do bar (YouTube): configuração, estado do painel e teclas de console do UE4SS.
local s = StaticFindObject("/Script/CapoteExternalMusic.Default__CapoteExternalMusicSettings")
p("settings", s and s:IsValid())
if s and s:IsValid() then
  local ok, k = pcall(function() return s.TogglePanelKey.KeyName:ToString() end); p("TogglePanelKey", ok and k or tostring(k))
  local ok2, e = pcall(function() return s.bFeatureEnabled end); p("bFeatureEnabled", tostring(e))
end
local sub = FindFirstOf("CapoteExternalMusicSubsystem"); p("sub", sub and sub:IsValid())
if sub and sub:IsValid() then p("expanded", tostring(sub:IsPanelExpanded())) end
local is = StaticFindObject("/Script/Engine.Default__InputSettings")
local keys = {}; for i = 1, #is.ConsoleKeys do keys[#keys + 1] = is.ConsoleKeys[i].KeyName:ToString() end
p("ConsoleKeys", table.concat(keys, ","))
p("pausa aberta", tostring(FindFirstOf("CapoteRivePause").Board:IsVisible()))
