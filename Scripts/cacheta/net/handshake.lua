-- Aperto de mão entre mods: quem tem a Cacheta, e na mesma versão.
local version = require("cacheta.version")

local handshake = {}

function handshake.hello() return { t = "hello", mod = version.MOD, proto = version.PROTO } end

-- echo = true: o anfitrião (modo dev) pede ao convidado as linhas novas do Cacheta.log (roomnet.forwardLogs).
function handshake.welcome(rules, echo)
  return { t = "welcome", mod = version.MOD, proto = version.PROTO, cacheta = true, rules = rules, echo = echo == true or nil }
end

-- "ok" para a mesma versão do mod e do protocolo; "version" para o resto.
function handshake.judge(msg)
  if type(msg) == "table" and msg.mod == version.MOD and msg.proto == version.PROTO then return "ok" end
  return "version"
end

-- Quem já respondeu, e com que versão.
local Roster = {}
Roster.__index = Roster
handshake.Roster = Roster

function Roster.new() return setmetatable({ heardFrom = {} }, Roster) end
function Roster:heard(peer, msg) self.heardFrom[peer] = handshake.judge(msg) end
function Roster:forget(peer) self.heardFrom[peer] = nil end
function Roster:status(peer) return self.heardFrom[peer] or "missing" end

-- Os que impedem a partida (sem o mod ou de outra versão), na ordem em que vieram.
function Roster:blockers(peers)
  local out = {}
  for _, p in ipairs(peers) do if self:status(p) ~= "ok" then out[#out + 1] = p end end
  return out
end

return handshake
