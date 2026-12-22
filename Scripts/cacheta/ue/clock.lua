--[[
  Relógio único do mod: um laço da própria game thread (LoopInGameThreadAfterFrames, 1 quadro)
  que dá um passo do agendador (cacheta.scheduler) por quadro. Esperas, animações e a leitura
  das teclas entram no agendador como dados.
  Nada aqui usa LoopAsync/ExecuteInGameThread/ExecuteWithDelay: rodar Lua numa thread do UE4SS
  enquanto a game thread também roda Lua no mesmo estado corrompeu o registro do Lua
  ("Ref was not function") e derrubou o jogo (ledger, Tarefa 10).
]]
local scheduler = require("cacheta.scheduler")
local log = require("cacheta.ue.log")

local clock = {}

local s = scheduler.new()
s.onError = function(err) log("erro: " .. tostring(err)) end

local state = { handle = nil, last = 0, steps = 0 }

-- Segundos de relógio de parede desde o início do processo (o os.clock do MSVC mede tempo
-- real), presos para nunca voltar.
local function now()
  local t = os.clock()
  if t < state.last then t = state.last end
  state.last = t
  return t
end

local function step()
  state.steps = state.steps + 1
  s:step(now())
end

function clock.start()
  if state.handle then return end
  s.now = now()
  state.handle = LoopInGameThreadAfterFrames(1, step)
end

-- Chamar da game thread.
function clock.after(seconds, fn)
  clock.start()
  s.now = now()
  s:after(seconds, fn)
end

-- fn(now) a cada passo até devolver true. opts.keep: o laço sobrevive a erros (scheduler:every).
function clock.every(fn, opts)
  clock.start()
  return s:every(fn, opts)
end

function clock.cancel(h) s:cancel(h) end
function clock.clear() s:clear() end

-- Para o console de dev.
function clock.debug()
  return { running = state.handle ~= nil, now = s.now, timers = #s.timers, tickers = #s.tickers, steps = state.steps }
end

return clock
