-- Configurações da Cacheta na sala (spec da fase 3, "Criar o bar"). normalize() traduz os valores que a
-- sala do Truco tem por baixo para as opções da Cacheta.
local roomrules = {}

roomrules.SETTINGS = {
  { id = "variant", kind = "choice", choices = { "original" }, default = "original" },
  { id = "players", kind = "choice", choices = { 2, 4 }, default = 4 },
  { id = "turnSeconds", kind = "choice", choices = { 15, 30, 45, 60 }, default = 30 },
  { id = "spectators", kind = "bool", default = true },
  { id = "seeCards", kind = "bool", default = false },
}

local TURN = roomrules.SETTINGS[3]

-- A opção mais próxima; no empate, a menor. Sem valor (ou o "Padrão" do jogo, 0), o padrão.
local function nearestTurn(s)
  if type(s) ~= "number" or s <= 0 then return TURN.default end
  local best
  for _, c in ipairs(TURN.choices) do
    if not best or math.abs(c - s) < math.abs(best - s) then best = c end
  end
  return best
end

-- native = { players?, turnSeconds?, spectators?, seeCards? } -> Rules
function roomrules.normalize(native)
  native = native or {}
  local function bool(v, default) if v == nil then return default end return v and true or false end
  return {
    variant = "original",
    players = native.players == 2 and 2 or 4,
    turnSeconds = nearestTurn(native.turnSeconds),
    spectators = bool(native.spectators, true),
    seeCards = bool(native.seeCards, false),
  }
end

return roomrules
