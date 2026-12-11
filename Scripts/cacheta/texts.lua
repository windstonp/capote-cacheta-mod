-- Textos que aparecem na mesa (cópia exata do spec).
local cards = require("cacheta.cards")

local texts = {}

local function lives(n) return n == 1 and "1 vida" or (n .. " vidas") end

function texts.seat(name, n) return name .. " · " .. lives(n) end
function texts.yourDraw() return "Sua vez: compre do monte ou do lixo" end
function texts.yourDiscard(canBater)
  if canBater then return "Clique duas vezes na carta para descartar ou aperte B para bater" end
  return "Clique duas vezes na carta para descartar"
end
function texts.turnOf(name) return "Vez de " .. name end
function texts.batida(name, livesLost)
  return (name or "Você") .. " bateu! Os outros perdem " .. lives(livesLost)
end
function texts.out(name) return name .. " saiu da mesa" end
function texts.reshuffled() return "O monte acabou: o lixo foi embaralhado" end
function texts.drawnRound() return "Rodada empatada: ninguém perde vida" end
function texts.winner(name) return (name or "Você") .. " venceu a Cacheta!" end
function texts.withCoringa(text, rank) return text .. "  ·  Coringa: " .. cards.rankLabel(rank) end

return texts
