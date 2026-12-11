-- Nomes dos jogadores na mesa.
local config = require("cacheta.config")

local players = {}

-- O nome do personagem no assento i; vazio (ou só espaços) vira um nome de bar.
function players.botName(raw, i)
  if type(raw) == "string" and raw:find("%S") then return raw end
  return config.BOT_NAMES[i - 1] or ("Bot " .. i)
end

return players
