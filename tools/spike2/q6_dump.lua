-- Q6: nomes de propriedades dos VMs dos HUDs e o ValidationState, gravados em tools/spike2/out/.
local OUT = "E:/steam/steamapps/common/Capote/Capote/Binaries/Win64/ue4ss/Mods/Cacheta/tools/spike2/out/"
local function names(vm)
  local t = {}
  if not (vm and vm:IsValid()) then return "(sem vm)" end
  vm.PropertyNameMap:ForEach(function(k, v) t[#t + 1] = k:get():ToString() .. "=" .. v:get():ToString() end)
  table.sort(t); return table.concat(t, "\n")
end
local function save(name, text) local f = io.open(OUT .. name, "w"); f:write(text); f:close() end
for _, cn in ipairs(CLASSES or { "CapoteRiveTrucoHud", "CapoteRiveCapoteHud", "CapoteRiveTrucoHudShell" }) do
  for i, w in ipairs(FindAllOf(cn) or {}) do
    if w:IsValid() then
      local js = "-"; pcall(function() js = w:ValidationState():ToString() end)
      save(cn .. "_" .. i .. "_state.json", js)
      local txt = {}
      for _, prop in ipairs({ "VM", "InputVM" }) do
        local ok, vm = pcall(function() return w[prop] end)
        if ok and vm then txt[#txt + 1] = "== " .. prop .. "\n" .. names(vm) end
      end
      save(cn .. "_" .. i .. "_vm.txt", table.concat(txt, "\n"))
      p(cn, i, w:GetFullName(), "vis", w:GetVisibility(), "#json", #js)
    end
  end
end
for i, c in ipairs(FindAllOf("CapoteRiveControlsPanel") or {}) do
  save("ControlsPanel_" .. i .. "_vm.txt", names(c.VM)); p("controls", i, c:GetFullName())
end
