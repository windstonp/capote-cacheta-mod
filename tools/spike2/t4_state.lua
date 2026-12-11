-- T4: enum do "Current State" da animação e propriedades "state" do personagem.
local gm = FindFirstOf("CapoteTrucoGameMode")
local pawn = gm:GetControllerForSeat(SEAT or 2).Pawn
local ai = pawn.Mesh:GetAnimInstance()
ai:GetClass():ForEachProperty(function(prop)
  local n = prop:GetFName():ToString()
  if n == "Current State" then
    local ok, e = pcall(function() return prop:GetEnum() end)
    if ok and e and e:IsValid() then
      local names = {}
      for i = 0, 12 do local ok2, nm = pcall(function() return e:GetNameByIndex(i):ToString() end); if ok2 and nm ~= "" then names[#names + 1] = i .. "=" .. nm end end
      p("enum", e:GetFullName(), table.concat(names, " "))
    else p("sem enum", tostring(e)) end
  end
end)
local cls = pawn:GetClass()
while cls and cls:IsValid() do
  cls:ForEachProperty(function(prop)
    local n = prop:GetFName():ToString()
    if n:lower():find("state") or n:lower():find("pose") or n:lower():find("sit") then
      local ok, v = pcall(function() return pawn[n] end)
      p(prop:GetClass():GetFName():ToString(), n, tostring(v))
    end
  end)
  cls = cls:GetSuperStruct()
end
