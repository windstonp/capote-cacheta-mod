--[[
  O controle de quem está neste PC (IsLocalController). Online o seu lugar na mesa pode ser qualquer um, e o
  controle do 1º lugar pode ser um bot (sem teclado; um widget com ele de dono não nasce); no convidado nem há
  game mode. Teclas, "olhar a mão", HUD, vista e canal usam este.
]]
local localpc = {}

local function valid(o) return o ~= nil and o:IsValid() end

function localpc.get()
  for _, pc in ipairs(FindAllOf("PlayerController") or {}) do
    local ok, mine = pcall(function() return pc:IsLocalController() end)
    if valid(pc) and ok and mine then return pc end
  end
  return nil
end

return localpc
