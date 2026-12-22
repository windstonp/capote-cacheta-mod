-- Detecta toques de tecla a partir de leituras feitas uma vez por quadro, na game thread:
-- um toque é "acabou de apertar" (o quadro viu o evento) ou a borda solta → apertada.
local presses = {}
presses.__index = presses

function presses.new() return setmetatable({ down = {} }, presses) end

-- Devolve true uma vez por toque.
function presses:update(name, down, justPressed)
  local was = self.down[name]
  self.down[name] = down
  return justPressed or (down and not was) or false
end

return presses
