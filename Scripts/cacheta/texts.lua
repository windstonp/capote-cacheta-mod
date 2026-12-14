-- Textos que aparecem na mesa (cópia exata do spec).
local cards = require("cacheta.cards")
local config = require("cacheta.config")

local texts = {}

-- Plaquinha do assento: o nome na pílula e, no chip de cima, as vidas ou que saiu da mesa.
function texts.lives(n) return n == 1 and "1 vida" or (n .. " vidas") end
function texts.seatOut() return "saiu da mesa" end
function texts.yourDraw() return "Sua vez: compre do monte ou do lixo" end
function texts.yourDiscard(canBater)
  if canBater then return "Sua vez: dá para bater! Descarte a carta que sobra" end
  return "Sua vez: descarte uma carta"
end
function texts.cantDiscardLixo() return "Essa carta veio do lixo: descarte outra" end
function texts.cantBater() return "Ainda não dá para bater" end
function texts.turnOf(name) return "Vez de " .. name end
-- Rótulo do relógio de vez na sua vez.
function texts.yourTurn() return "Sua vez" end
function texts.batida(name, livesLost)
  return (name or "Você") .. " bateu! Os outros perdem " .. texts.lives(livesLost)
end
function texts.out(name) return name .. " saiu da mesa" end
function texts.reshuffled() return "O monte acabou: o lixo foi embaralhado" end
function texts.drawnRound() return "Rodada empatada: ninguém perde vida" end
function texts.winner(name) return (name or "Você") .. " venceu a Cacheta!" end
function texts.withCoringa(text, rank) return text .. "  ·  Coringa: " .. cards.rankLabel(rank) end
-- Título do painel de manilhas do jogo, que mostra as 4 cartas do coringa.
function texts.coringaTitle() return "Coringas" end

-- Online (fase 3): a sala e a partida.
local ROOM_SETTINGS = {
  variant = "Variante", players = "Jogadores", turnSeconds = "Tempo de jogada",
  spectators = "Permitir espectadores", seeCards = "Espectadores veem as cartas",
}
function texts.modeName() return "Cacheta" end
-- O cartão da Cacheta no seletor e no cartão da sala.
function texts.modeTitle() return "CACHETA" end
function texts.modeLine() return "2 ou 4 jogadores" end
function texts.playersDetail(n) return n .. " jogadores" end
function texts.roomSetting(id) return ROOM_SETTINGS[id] end
function texts.variantOriginal() return "Original" end
-- O formulário do CRIAR BAR: o nome no "Modo de Jogo" e a linha do cartão de prévia.
function texts.modeName() return "Cacheta" end
function texts.formVariant(n) return texts.variantOriginal() .. " · " .. texts.playersDetail(n) end
-- A DICA do painel CUSTOMIZAR com a Cacheta escolhida (no lugar da dica do Truco).
function texts.roomTip()
  return "Cada um recebe " .. config.HAND_SIZE .. " cartas e tem " .. config.LIVES .. " vidas. Forme jogos de 3 ou "
    .. "mais cartas: trincas do mesmo valor ou sequências do mesmo naipe, com o coringa cobrindo um buraco. "
    .. "Quem bate tira vidas dos outros, e vence quem sobrar na mesa."
end
function texts.roomNamePrefix() return "Cacheta · " end
function texts.teamName() return "Mesa" end
function texts.noMod() return "sem o mod" end
function texts.otherVersion() return "mod de outra versão" end
function texts.needMod() return "Todos na sala precisam do mod da Cacheta" end
function texts.timeUp() return "Tempo esgotado: o bot jogou por você" end
function texts.leftSeat(name) return name .. " saiu; um bot assumiu o lugar" end
function texts.watchNextRound() return "Você assiste a partir da próxima rodada" end
function texts.withSeconds(text, s) return text .. config.HINT_SEP .. s .. " s" end

-- Linha de dicas: as teclas do jogo (A/D escolhem, E confirma, Espaço levanta a mão).
local HINTS = {
  draw = { "A/D: escolher", "E: comprar", "Espaço: ver a mão" },
  discard = { "A/D: escolher", "E: descartar", "Shift + A/D: mover" },
  wait = { "Shift + A/D: mover", "Espaço: ver a mão" },
}
function texts.hint(turn)
  local parts = HINTS[turn.phase]
  if not parts then return nil end
  return table.concat(parts, config.HINT_SEP)
end

-- Menu de pausa: onde diria "tutorial" diz "partida" (trocas em ordem, literais).
local PAUSE_SWAPS = {
  { "DO TUTORIAL", "DA PARTIDA" }, { "do tutorial", "da partida" },
  { "O TUTORIAL", "A PARTIDA" }, { "O tutorial", "A partida" }, { "o tutorial", "a partida" },
  { "TUTORIAL", "PARTIDA" }, { "Tutorial", "Partida" }, { "tutorial", "partida" },
}
local function literal(s) return (s:gsub("%p", "%%%0")) end
-- Menu de pausa: os textos da mesa que são do Truco (gamerefs.pause.truco) viram os da Cacheta. Na aba
-- MESA a Bete fica no grupo de cima (em frente a você) e os outros dois no de baixo; todos jogam contra
-- você. COMO JOGAR fica o manual do jogo, com as abas de todos os modos.
texts.PAUSE = {
  modeTitle = "CACHETA",
  playersHint = "Cacheta · 4 jogadores · Partida",
  summary = "4 jogadores • Partida",
  s0 = "EM FRENTE",
  s1 = "DOS LADOS",
  ["p0.roleLabel"] = "ADVERSÁRIO",
}

function texts.pauseText(s)
  for _, sw in ipairs(PAUSE_SWAPS) do
    s = s:gsub(literal(sw[1]), (sw[2]:gsub("%%", "%%%%")))
  end
  return s
end

return texts
