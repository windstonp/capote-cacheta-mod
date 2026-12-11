-- Q7: abre a pausa pelo jogo e procura textos com "tutorial" no VM do CapoteRivePause.
local OUT = "E:/steam/steamapps/common/Capote/Capote/Binaries/Win64/ue4ss/Mods/Cacheta/tools/spike2/out/"
local pc = FindFirstOf("CapoteTrucoGameMode"):GetControllerForSeat(0)
if OPEN then pc:RoutePauseInput() end
local w = FindFirstOf("CapoteRivePause")
local js = "-"; pcall(function() js = w:ValidationState():ToString() end)
local f = io.open(OUT .. "pause_state.json", "w"); f:write(js); f:close()
local lines = {}
local function scan(vm, path, depth)
  if depth > 3 or not (vm and vm:IsValid()) then return end
  local t = {}; vm.PropertyNameMap:ForEach(function(k) t[#t + 1] = k:get():ToString() end); table.sort(t)
  for _, n in ipairs(t) do
    local o = {}
    if pcall(function() vm:GetStringValue(n, o) end) and o.OutString and o.OutString:ToString() ~= "" then
      lines[#lines + 1] = path .. "." .. n .. " = " .. o.OutString:ToString()
    end
    local sv = {}
    if pcall(function() vm:GetViewModelValue(n, sv) end) and sv.OutViewModel and sv.OutViewModel:IsValid() then scan(sv.OutViewModel, path .. "." .. n, depth + 1) end
  end
end
local props = {}
props[#props + 1] = "Board"; scan(w.Board.RiveArtboard.BoundViewModel, "Board", 0)
for _, n in ipairs({ "InputVM" }) do
  local ok, vm = pcall(function() return w[n] end)
  if ok and vm and vm.IsValid and vm:IsValid() then props[#props + 1] = n; scan(vm, n, 0) end
end
local fh = io.open(OUT .. "pause_strings.txt", "w"); fh:write(table.concat(lines, "\n")); fh:close()
p("vms", table.concat(props, ","), "#strings", #lines, "board visível", tostring(w.Board:IsVisible()))
