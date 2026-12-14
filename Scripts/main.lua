-- Cacheta: modo de jogo para o Capote (UE4SS). Ponto de entrada do mod.
if CACHETA_LOADED then return end
CACHETA_LOADED = true

local log = require("cacheta.ue.log")
local host = require("cacheta.ue.host")
local game = require("cacheta.game")
local menu = require("cacheta.ue.menu")
local clock = require("cacheta.ue.clock")
local consolekeys = require("cacheta.ue.consolekeys")
local room = require("cacheta.ue.room")
local roomform = require("cacheta.ue.roomform")

game.install()
menu.install({ onPlay = function() game.start() end })
-- Online (fase 3): a Cacheta no seletor e no painel das salas locais, e o canal entre os mods; na mesa do
-- Truco da sala, o anfitrião para o Truco no primeiro quadro e começa a Cacheta (o convidado, com o "start").
room.install()
-- No CRIAR BAR, a Cacheta no "Modo de Jogo": só com ela o bar é criado no PC de quem cria.
roomform.install()
game.watchOnline()

-- Saída: qualquer troca de mapa com a partida na mesa (SAIR DA PARTIDA na pausa, o fim da partida ou
-- o próprio jogo) para tudo antes de o mapa sair (gamerefs.leave = "loadmap", spike-fase2 Q12).
host.onLeave(game.stop)

-- TV do bar (spec): enquanto o mod está carregado, o F10 fica fora das teclas do console da Unreal e
-- volta a abrir a TV em todos os modos; o console continua no ~. O ConsoleEnabler do UE4SS põe o F10
-- quando cria o console, depois de os mods carregarem: a lista é conferida a cada segundo.
local nextKeys, keysLogged = 0, false
clock.every(function(now)
  if now < nextKeys then return false end
  nextKeys = now + 1
  local ok, released = pcall(consolekeys.release, "F10")
  if not ok then
    if not keysLogged then keysLogged = true; log("erro: F10: " .. tostring(released)) end
  elseif released and not keysLogged then
    keysLogged = true
    log("F10 fora do console da Unreal (TV do bar)")
  end
  return false
end)

log("Cacheta carregado")
