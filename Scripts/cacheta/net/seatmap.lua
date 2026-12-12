-- Lugar na partida (ordem da vez na mesa nativa) <-> posição na tela de cada um (você = 1).
-- Espectador (mine = nil): a ordem da mesa.
local seatmap = {}

function seatmap.new(mine, n)
  local m = { mine = mine, n = n }
  if mine == nil then
    function m.toLocal(g) return g end
    function m.toGlobal(l) return l end
  else
    function m.toLocal(g) return (g - mine) % n + 1 end
    function m.toGlobal(l) return (l - 2 + mine) % n + 1 end
  end
  return m
end

return seatmap
