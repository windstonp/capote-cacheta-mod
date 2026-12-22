-- View e agendador falsos para testar o director sem a Unreal.
local M = {}

local METHODS = {
  "roundStarted", "drew", "discarded", "handChanged", "status", "roundEnded", "matchOver", "humanTurn", "notice", "seatsChanged",
  "turnTimer", "reveal", "rename",
}

function M.newView(hooks)
  local v = { calls = {} }
  for _, name in ipairs(METHODS) do
    v[name] = function(self, ...)
      self.calls[#self.calls + 1] = { name = name, args = { ... } }
      if hooks and hooks[name] then hooks[name](...) end
      return 0
    end
  end
  function v:last(name)
    for i = #self.calls, 1, -1 do
      if self.calls[i].name == name then return self.calls[i] end
    end
  end
  function v:count(name)
    local n = 0
    for _, c in ipairs(self.calls) do if c.name == name then n = n + 1 end end
    return n
  end
  return v
end

function M.newScheduler()
  local queue = {}
  local s = {}
  function s.after(_, fn) queue[#queue + 1] = fn end
  function s.pump(max)
    local steps = 0
    while #queue > 0 and steps < (max or 100000) do
      table.remove(queue, 1)()
      steps = steps + 1
    end
    return steps
  end
  function s.pending() return #queue end
  return s
end

-- Relógio falso: after(segundos, fn) vence com advance(segundos); roda em ordem de tempo (e de chegada,
-- no empate), inclusive o que for agendado durante o advance.
function M.newClock()
  local queue, now, seq = {}, 0, 0
  local c = {}
  function c.after(seconds, fn)
    seq = seq + 1
    queue[#queue + 1] = { at = now + (seconds or 0), seq = seq, fn = fn }
  end
  function c.advance(seconds)
    local target = now + seconds
    while true do
      local best
      for i, e in ipairs(queue) do
        if e.at <= target and (not best or e.at < queue[best].at or (e.at == queue[best].at and e.seq < queue[best].seq)) then best = i end
      end
      if not best then break end
      local e = table.remove(queue, best)
      now = e.at
      e.fn()
    end
    now = target
  end
  function c.now() return now end
  return c
end

return M
