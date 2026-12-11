-- Textos que aparecem na mesa (cópia exata do spec).
local cards = require("cacheta.cards")
local config = require("cacheta.config")

local texts = {}

local function lives(n) return n == 1 and "1 vida" or (n .. " vidas") end

function texts.seat(name, n) return name .. " · " .. lives(n) end
function texts.yourDraw() return "Sua vez: compre do monte ou do lixo" end
function texts.yourDiscard(canBater)
  if canBater then return "Sua vez: descarte uma carta ou aperte B para bater" end
  return "Sua vez: descarte uma carta"
end
function texts.cantDiscardLixo() return "Essa carta veio do lixo: descarte outra" end
function texts.cantBater() return "Ainda não dá para bater" end
function texts.turnOf(name) return "Vez de " .. name end
function texts.batida(name, livesLost)
  return (name or "Você") .. " bateu! Os outros perdem " .. lives(livesLost)
end
function texts.out(name) return name .. " saiu da mesa" end
function texts.reshuffled() return "O monte acabou: o lixo foi embaralhado" end
function texts.drawnRound() return "Rodada empatada: ninguém perde vida" end
function texts.winner(name) return (name or "Você") .. " venceu a Cacheta!" end
function texts.withCoringa(text, rank) return text .. "  ·  Coringa: " .. cards.rankLabel(rank) end

-- Linha de dicas: as teclas do jogo (A/D escolhem, E confirma, Espaço levanta a mão).
local HINTS = {
  draw = { "A/D: escolher", "E: comprar", "Espaço: ver a mão" },
  discard = { "A/D: escolher", "E: descartar", "Shift + A/D: mover" },
  wait = { "Shift + A/D: mover", "Espaço: ver a mão" },
}
function texts.hint(turn)
  local parts = HINTS[turn.phase]
  if not parts then return nil end
  local list = { table.unpack(parts) }
  if turn.phase == "discard" and turn.canBater then list[#list + 1] = "B: bater" end
  return table.concat(list, config.HINT_SEP)
end

-- Menu de pausa: onde diria "tutorial" diz "partida" (trocas em ordem, literais).
local PAUSE_SWAPS = {
  { "DO TUTORIAL", "DA PARTIDA" }, { "do tutorial", "da partida" },
  { "O TUTORIAL", "A PARTIDA" }, { "O tutorial", "A partida" }, { "o tutorial", "a partida" },
  { "TUTORIAL", "PARTIDA" }, { "Tutorial", "Partida" }, { "tutorial", "partida" },
}
local function literal(s) return (s:gsub("%p", "%%%0")) end
-- Menu de pausa: os textos que são do Truco (gamerefs.pause.truco) viram os da Cacheta. Na aba MESA
-- a Bete fica no grupo de cima (em frente a você) e os outros dois no de baixo; todos jogam contra você.
-- Em COMO JOGAR, a primeira aba (a do Truco) explica a Cacheta (regras: config.lua e spec da fase 1).
texts.PAUSE = {
  modeTitle = "CACHETA",
  playersHint = "Cacheta · 4 jogadores · Partida",
  summary = "4 jogadores • Partida",
  s0 = "EM FRENTE",
  s1 = "DOS LADOS",
  ["p0.roleLabel"] = "ADVERSÁRIO",
  ["howTab0.Label"] = "CACHETA",
  trucoManilhaLabel = "CORINGA",
  trucoPaulista = "O coringa é a carta seguinte à vira, de qualquer naipe. Vale por qualquer carta, no máximo um por jogo.",
  trucoMineiro = "Jogos: trinca (3 ou 4 do mesmo valor, naipes diferentes) ou sequência (3 ou mais do mesmo naipe).",
  trucoOrderLabel = "A VEZ",
  trucoOrderCaption = "compre 1 do monte ou do lixo e descarte 1",
  trucoStakeLabel = "A BATIDA",
  trucoStakeNote = "9 das 10 cartas em jogos: os outros perdem " .. lives(config.LIVES_LOST_NORMAL)
    .. ". As 10: perdem " .. lives(config.LIVES_LOST_TEN) .. ". Sem vidas, sai da mesa.",
}

function texts.pauseText(s)
  for _, sw in ipairs(PAUSE_SWAPS) do
    s = s:gsub(literal(sw[1]), (sw[2]:gsub("%%", "%%%%")))
  end
  return s
end

return texts
