-- Envolve uma View: um erro num método (um problema visual) vai para onError e o método
-- devolve 0 segundos, para a partida seguir em vez de travar no meio do turno.
local safeview = {}

-- onError(methodName, err)
function safeview.wrap(view, onError)
  local proxy = {}
  return setmetatable(proxy, {
    __index = function(_, key)
      local v = view[key]
      if type(v) ~= "function" then return v end
      return function(_, ...)
        local res = table.pack(pcall(v, view, ...))
        if not res[1] then
          onError(key, res[2])
          return 0
        end
        return table.unpack(res, 2, res.n)
      end
    end,
  })
end

return safeview
