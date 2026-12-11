--[[
  A partida de Cacheta no jogo: leva à mesa (host), cria a partida, o diretor, a view, o HUD
  e liga os controles. game.stop() desfaz tudo e é idempotente.
]]
local config = require("cacheta.config")
local rng = require("cacheta.rng")
local Match = require("cacheta.match")
local Director = require("cacheta.director")
local controls = require("cacheta.controls")
local host = require("cacheta.ue.host")
local View = require("cacheta.ue.view")
local safeview = require("cacheta.safeview")
local cardview = require("cacheta.ue.cardview")
local hud = require("cacheta.ue.hud")
local input = require("cacheta.ue.input")
local log = require("cacheta.ue.log")
local clock = require("cacheta.ue.clock")

local game = {}

local HUMAN_NAME = "Você"

local state = { active = false, entering = false, token = 0, director = nil, view = nil, controls = nil }

-- Esperas no relógio único (erros vão para o log pelo agendador).
local function after(seconds, fn) clock.after(seconds, fn) end


-- Controles: criados uma vez; os handlers falam com a partida da vez (se houver).
local function ensureControls()
  if state.controls then return state.controls end
  state.controls = controls.new({
    onDraw = function(pile)
      if state.view then state.view:select(nil) end
      if state.director then state.director:humanDraw(pile) end
    end,
    onSelect = function(card) if state.view then state.view:select(card) end end,
    onDiscard = function(card)
      if state.director then
        local ok = state.director:humanDiscard(card.id)
        if not ok and state.view then state.view:select(nil) end
      end
    end,
    onBater = function() if state.director then state.director:humanBater() end end,
    onQuit = function() game.quit() end,
  })
  input.install(state.controls)
  return state.controls
end

function game.isActive() return state.active or state.entering end

-- opts (opcional, para testes): { botsOnly = true, lives = n, seed = n }
function game.start(opts)
  opts = opts or {}
  if game.isActive() then return false end
  local c = ensureControls()
  clock.start()
  state.entering = true
  state.token = state.token + 1
  local token = state.token
  log("partida: indo para a mesa")
  host.enter(function(tbl)
    if state.token ~= token then return end
    state.entering, state.active = false, true
    local humanSeat = (not opts.botsOnly) and 1 or nil
    local players = {}
    for i = 1, config.PLAYERS do
      if i == humanSeat then
        players[i] = { name = HUMAN_NAME, bot = false }
      else
        players[i] = { name = tbl.seats[i].name or config.BOT_NAMES[i - 1] or ("Bot " .. i), bot = true }
      end
    end
    local cfg = setmetatable({ LIVES = opts.lives or config.LIVES }, { __index = config })
    local match = Match.new({ players = players, rand = rng.new(opts.seed or os.time()), config = cfg })
    local view = View.new(tbl, { humanSeat = humanSeat, after = after })
    -- quando a tela de vencedor termina, a partida acaba e volta ao menu
    local baseMatchOver = view.matchOver
    view.matchOver = function(v, winner, m)
      local secs = baseMatchOver(v, winner, m)
      v:later(secs, function() if state.token == token then game.quit() end end)
      return secs
    end
    hud.init(tbl)
    state.view = view
    local shown = safeview.wrap(view, function(name, err) log("erro: view." .. name .. ": " .. tostring(err)) end)
    state.director = Director.new({ match = match, view = shown, after = after, humanSeat = humanSeat })
    input.setCandidates(function() return view:candidates() end)
    c:setActive(true)
    input.setCursor(true)
    log("partida: começou (" .. (humanSeat and "você + 3 bots" or "só bots") .. ")")
    state.director:start()
  end)
  return true
end

function game.stop()
  if not state.active and not state.entering then return end
  state.token = state.token + 1
  state.active, state.entering = false, false
  if state.director then state.director:stop() end
  if state.view then state.view:dispose() end
  state.director, state.view = nil, nil
  if state.controls then state.controls:setActive(false) end
  input.setCandidates(function() return {} end)
  input.setCursor(false)
  cardview.destroyAll()
  hud.clear()
  log("partida encerrada")
end

-- Para o console de dev: a partida em curso.
function game.debug() return { director = state.director, view = state.view, controls = state.controls } end

-- Sai da partida (F10 ou fim) e volta ao menu.
function game.quit()
  local wasAtTable = host.isAtTable()
  game.stop()
  if wasAtTable then host.leave() end
end

return game
