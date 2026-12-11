-- Cacheta: modo de jogo para o Capote (UE4SS). Ponto de entrada do mod.
if CACHETA_LOADED then return end
CACHETA_LOADED = true

local log = require("cacheta.ue.log")
local host = require("cacheta.ue.host")
local game = require("cacheta.game")
local menu = require("cacheta.ue.menu")

game.install()
menu.install({ onPlay = function() game.start() end })

-- Saída: qualquer troca de mapa com a partida na mesa (SAIR DA PARTIDA na pausa, o fim da partida ou
-- o próprio jogo) para tudo antes de o mapa sair (gamerefs.leave = "loadmap", spike-fase2 Q12).
host.onLeave(game.stop)

log("Cacheta carregado")
