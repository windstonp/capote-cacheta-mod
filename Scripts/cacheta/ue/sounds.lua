--[[
  Sons de carta do próprio jogo (gamerefs.sounds: MetaSounds MS_*), tocados em 2D.
  Os sons do deck do Truco ficam vazios no tutorial (spike-fase2 Q11): por isso os caminhos.
]]
local gamerefs = require("cacheta.ue.gamerefs")

local sounds = {}

local state = { deck = nil, cache = {} }

local function valid(o) return o ~= nil and o:IsValid() end

-- deck: contexto de mundo para tocar (o deck da mesa).
function sounds.init(deck)
  state.deck = deck
end

local function asset(kind)
  local cached = state.cache[kind]
  if valid(cached) then return cached end
  local path = gamerefs.sounds[kind]
  if not path then return nil end
  local s = StaticFindObject(path)
  if not valid(s) then s = LoadAsset(path) end
  if not valid(s) then return nil end
  state.cache[kind] = s
  return s
end

-- kind: "shuffle" | "deal" | "play" | "select" | "take". Sem som (ou sem mesa), não faz nada.
function sounds.play(kind)
  local s = asset(kind)
  if not s or not valid(state.deck) then return end
  StaticFindObject("/Script/Engine.Default__GameplayStatics"):PlaySound2D(state.deck, s, 1, 1, 0, nil, nil, true)
end

return sounds
