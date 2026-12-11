-- Q6: escreve na entrada de objetivo do tutorial (W_TutorialEntry_C.TextBlock_105).
local n = 0
for _, e in ipairs(FindAllOf("W_TutorialEntry_C") or {}) do
  if e:IsValid() and e.TextBlock_105 and e.TextBlock_105:IsValid() then
    n = n + 1; p(n, e:GetFullName():match("[^.]+$"), e.TextBlock_105:GetText():ToString(), "vis", e:GetVisibility())
    if TEXT then e.TextBlock_105:SetText(FText(TEXT)) end
  end
end
