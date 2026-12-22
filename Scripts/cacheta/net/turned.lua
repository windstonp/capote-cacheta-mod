-- A mesa do ponto de vista de um lugar: os lugares da partida (globais) viram os da tela (locais, você = 1).
local turned = {}

local function loc(map, g) if g == nil then return nil end return map.toLocal(g) end

-- Lista indexada por lugar global -> por lugar local (players, lives, seatsChanged).
local function bySeat(list, map)
  if list == nil then return nil end
  local out = {}
  for l = 1, map.n do out[l] = list[map.toGlobal(l)] end
  return out
end

local SEATED = { turn = true, dealer = true }

-- O round real visto com lugares locais; cada leitura vai ao round real (monte, lixo e mãos ao vivo).
function turned.round(round, map)
  return setmetatable({}, {
    __index = function(_, k)
      if SEATED[k] then return loc(map, round[k]) end
      if k == "seats" then
        local out = {}
        for i, g in ipairs(round.seats) do out[i] = map.toLocal(g) end
        return out
      end
      if k == "hands" then return bySeat(round.hands, map) end
      return round[k]
    end,
  })
end

local function turnMatch(match, map)
  if type(match) ~= "table" then return match end
  return { players = bySeat(match.players, map), lives = bySeat(match.lives, map) }
end

local CONVERT = {
  roundStarted = function(map, round, match) return turned.round(round, map), turnMatch(match, map) end,
  drew = function(map, seat, ...) return loc(map, seat), ... end,
  discarded = function(map, seat, ...) return loc(map, seat), ... end,
  handChanged = function(map, seat, ...) return loc(map, seat), ... end,
  seatsChanged = function(map, seats) return bySeat(seats, map) end,
  roundEnded = function(map, result, match)
    local r = {}
    for k, v in pairs(result) do r[k] = v end
    r.seat = loc(map, result.seat)
    return r, turnMatch(match, map)
  end,
  matchOver = function(map, winner, match) return loc(map, winner), turnMatch(match, map) end,
  turnTimer = function(map, seat, ...) return loc(map, seat), ... end,
}

-- A view com os lugares trocados; os outros métodos passam direto.
function turned.view(view, map)
  return setmetatable({}, {
    __index = function(_, k)
      local f = view[k]
      if type(f) ~= "function" then return f end
      local conv = CONVERT[k]
      if conv then return function(_, ...) return f(view, conv(map, ...)) end end
      return function(_, ...) return f(view, ...) end
    end,
  })
end

return turned
