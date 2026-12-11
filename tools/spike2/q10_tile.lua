-- Q10: propriedades do bloco tDomino no seletor e troca da imagem por um PNG importado.
local fe = FindFirstOf("CapoteRiveFrontend"); local t = fe.PickerVM.tDomino
local names = {}; t.PropertyNameMap:ForEach(function(k) names[#names + 1] = k:get():ToString() end); table.sort(names)
p("props", table.concat(names, " "))
if PNG then
  local krl = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
  local tex = krl:ImportFileAsTexture2D(fe:GetWorld(), PNG)
  p("tex", tex and tex:IsValid() and tex:GetFullName())
  G.q10tex = tex
  for _, f in ipairs(FIELDS or {}) do local ok, e = pcall(function() t:SetImageValue(f, tex) end); p("set", f, ok, e) end
end
