-- Esperas que seguram enquanto o jogo está pausado (o menu de pausa do Capote não pausa o mundo).
local pausable = {}

-- after(seconds, fn) que, ao vencer, só roda fn quando isPaused() for falso (confere a cada
-- `poll` segundos). Um erro em isPaused conta como "não pausado".
function pausable.wrap(after, isPaused, poll)
  local function paused()
    local ok, res = pcall(isPaused)
    return ok and res
  end
  return function(seconds, fn)
    local function go()
      if paused() then after(poll, go) else fn() end
    end
    after(seconds, go)
  end
end

return pausable
