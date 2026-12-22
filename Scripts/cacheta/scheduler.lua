-- Agendador de esperas e animações, movido por step(now). Não conhece a Unreal: a camada UE
-- (cacheta.ue.clock) chama step uma vez por quadro, na game thread.
local scheduler = {}
scheduler.__index = scheduler

function scheduler.new()
  return setmetatable({ now = 0, seq = 0, timers = {}, tickers = {}, onError = nil }, scheduler)
end

function scheduler:report(err)
  if self.onError then self.onError(err) end
end

-- fn roda no primeiro step com now >= agora + seconds (nunca no mesmo step em que foi agendada).
function scheduler:after(seconds, fn)
  self.seq = self.seq + 1
  self.timers[#self.timers + 1] = { at = self.now + math.max(0, seconds), seq = self.seq, fn = fn }
end

-- fn(now) roda a cada step até devolver true. Devolve um identificador para cancel.
-- opts.keep: um erro não tira o laço (para os que vivem a sessão inteira); cada erro novo é relatado uma vez.
function scheduler:every(fn, opts)
  local h = { fn = fn, keep = opts ~= nil and opts.keep == true }
  self.tickers[#self.tickers + 1] = h
  return h
end

function scheduler:cancel(h)
  for i, x in ipairs(self.tickers) do
    if x == h then table.remove(self.tickers, i); return end
  end
end

function scheduler:clear()
  self.timers, self.tickers = {}, {}
end

function scheduler:pending()
  return #self.timers > 0 or #self.tickers > 0
end

function scheduler:step(now)
  self.now = now
  -- temporizadores vencidos, em ordem de vencimento (e de criação, no empate)
  local due, rest = {}, {}
  for _, x in ipairs(self.timers) do
    if x.at <= now then due[#due + 1] = x else rest[#rest + 1] = x end
  end
  self.timers = rest
  table.sort(due, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.seq < b.seq end)
  for _, x in ipairs(due) do
    local ok, err = pcall(x.fn)
    if not ok then self:report(err) end
  end
  -- animações: as que terminam (ou falham) saem
  local keep = {}
  local current = self.tickers
  self.tickers = keep
  for _, h in ipairs(current) do
    local ok, done = pcall(h.fn, now)
    if not ok then
      if not h.keep or h.lastError ~= tostring(done) then self:report(done) end
      if h.keep then h.lastError = tostring(done); keep[#keep + 1] = h end
    elseif not done then
      keep[#keep + 1] = h
    end
  end
  -- tickers criados durante este step entraram em self.tickers (= keep) e rodam no próximo
end

return scheduler
