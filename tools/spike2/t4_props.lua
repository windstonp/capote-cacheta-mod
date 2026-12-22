-- T4: propriedades do personagem com card/hand/hold/look no nome, com o valor (assento SEAT).
local gm = FindFirstOf("CapoteTrucoGameMode")
local pawn = gm:GetControllerForSeat(SEAT or 1).Pawn
local cls = pawn:GetClass()
local out = {}
while cls and cls:IsValid() do
  cls:ForEachProperty(function(prop)
    local n = prop:GetFName():ToString()
    local l = n:lower()
    if l:find("card") or l:find("hand") or l:find("hold") or l:find("look") or l:find("truco") then
      local ok, v = pcall(function() return pawn[n] end)
      local s = tostring(v)
      if ok and type(v) == "userdata" then
        local ok2, iv = pcall(function() return v:IsValid() end)
        local ok3, fn = pcall(function() return v:GetFullName() end)
        s = ok2 and (iv and ("obj " .. (ok3 and tostring(fn):sub(1, 80) or "?")) or "obj inválido") or "struct"
      end
      out[#out + 1] = prop:GetClass():GetFName():ToString() .. " " .. n .. " = " .. s
    end
  end)
  cls = cls:GetSuperStruct()
end
p(table.concat(out, "\n"))
