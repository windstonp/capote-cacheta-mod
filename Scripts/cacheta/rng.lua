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

-- Gerador sem semente adivinhável, para as partidas online: com a semente no relógio, quem vê a própria mão
-- acharia a semente e as mãos dos outros. Usa o math.random do Lua 5.4 (xoshiro256**, 256 bits), semeado uma
-- vez com o relógio, o tempo de CPU e endereços da memória.
local seeded = false
function rng.fresh()
  if not seeded then
    seeded = true
    local addr = tonumber(tostring({}):match("(%x+)$"), 16) or 0
    math.randomseed(math.random(0) ~ os.time() ~ math.floor(os.clock() * 1e6), addr)
  end
  return function(n) return math.random(n) end
end

return rng
