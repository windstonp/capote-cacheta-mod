-- Cacheta: modo de jogo para o Capote (UE4SS). Ponto de entrada do mod.
if CACHETA_LOADED then return end
CACHETA_LOADED = true

local log = require("cacheta.ue.log")
local clock = require("cacheta.ue.clock")
local host = require("cacheta.ue.host")
local game = require("cacheta.game")
local menu = require("cacheta.ue.menu")

local WATCH_EVERY = 0.5

game.install()
menu.install({ onPlay = function() game.start() end })

-- Vigia: se a partida está rodando mas a mesa sumiu (Esc → sair pelo menu de pausa, ou o jogo
-- trocou de mapa por conta própria), para tudo. Na mesa, mantém o Truco do tutorial escondido
-- (uma tecla do jogo pode avançar o tutorial e mostrar as cartas dele).
local nextWatch = 0
clock.every(function(now)
  if now < nextWatch then return false end
  nextWatch = now + WATCH_EVERY
  local ok, err = pcall(function()
    if not game.isPlaying() then return end
    if host.isAtTable() then
      host.hideTruco()
    else
      log("vigia: a mesa sumiu; encerrando a partida")
      game.stop()
    end
  end)
  if not ok then log("erro: vigia: " .. tostring(err)) end
  return false
end)

log("Cacheta carregado")
