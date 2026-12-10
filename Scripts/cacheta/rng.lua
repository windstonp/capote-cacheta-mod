-- Gerador determinístico (xorshift32): a mesma semente dá a mesma partida.
local rng = {}

function rng.new(seed)
  local s = (seed or 1) & 0xFFFFFFFF
  if s == 0 then s = 1 end
  return function(n)
    s = s ~ ((s << 13) & 0xFFFFFFFF)
    s = s ~ (s >> 17)
    s = s ~ ((s << 5) & 0xFFFFFFFF)
    return (s % n) + 1
  end
end

return rng
