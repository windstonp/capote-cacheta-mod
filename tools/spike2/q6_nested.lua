-- Q6: nomes das propriedades dos VMs aninhados do HUD do Truco.
local OUT = "E:/steam/steamapps/common/Capote/Capote/Binaries/Win64/ue4ss/Mods/Cacheta/tools/spike2/out/"
local vm = FindFirstOf("CapoteRiveTrucoHud").VM
local lines = {}
local function names(v)
  local t = {}; v.PropertyNameMap:ForEach(function(k) t[#t + 1] = k:get():ToString() end); table.sort(t); return table.concat(t, " ")
end
local function str(v, f) local o = {}; local ok = pcall(function() v:GetStringValue(f, o) end); return ok and o.OutString and o.OutString:ToString() or nil end
for _, f in ipairs({ "layout", "strong", "keyRun", "keyHand", "keyOrder", "keyEmotes", "keyZoom", "keyPhrases", "seatLeft", "seatTop", "seatRight", "banner", "yourTurn", "toast", "teamA", "teamB", "order", "timer", "intro", "observer", "voice", "countdown" }) do
  local o = {}; local ok = pcall(function() vm:GetViewModelValue(f, o) end)
  local sub = ok and o.OutViewModel
  if sub and sub:IsValid() then
    local n = names(sub); local vals = {}
    for w in n:gmatch("%S+") do local s = str(sub, w); if s and s ~= "" then vals[#vals + 1] = w .. "=" .. s end end
    lines[#lines + 1] = f .. ": " .. n .. "\n    strings: " .. table.concat(vals, " | ")
  else lines[#lines + 1] = f .. ": (não é VM)" end
end
local fh = io.open(OUT .. "truco_nested.txt", "w"); fh:write(table.concat(lines, "\n")); fh:close(); p("ok", #lines)
