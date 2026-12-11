-- T4: variáveis bool/float/enum da AnimInstance do personagem do assento SEAT.
local gm = FindFirstOf("CapoteTrucoGameMode")
local ai = gm:GetControllerForSeat(SEAT or 1).Pawn.Mesh:GetAnimInstance()
p("anim", ai:GetFullName())
local out = {}
local cls = ai:GetClass()
local depth = 0
while cls and cls:IsValid() and depth < 2 do
  cls:ForEachProperty(function(prop)
    local t = prop:GetClass():GetFName():ToString()
    if t == "BoolProperty" or t == "FloatProperty" or t == "DoubleProperty" or t == "ByteProperty" or t == "EnumProperty" or t == "IntProperty" then
      local n = prop:GetFName():ToString()
      local ok, v = pcall(function() return ai[n] end)
      out[#out + 1] = t:sub(1, 4) .. " " .. n .. "=" .. tostring(v)
    end
  end)
  cls = cls:GetSuperStruct(); depth = depth + 1
end
p(table.concat(out, " | "))
