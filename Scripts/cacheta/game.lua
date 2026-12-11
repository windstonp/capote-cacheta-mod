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
local pausable = require("cacheta.pausable")
local cardview = require("cacheta.ue.cardview")
local hud = require("cacheta.ue.hud")
local input = require("cacheta.ue.input")
local look = require("cacheta.ue.look")
local pausemenu = require("cacheta.ue.pausemenu")
local consolekeys = require("cacheta.ue.consolekeys")
local log = require("cacheta.ue.log")
local clock = require("cacheta.ue.clock")

local game = {}

local HUMAN_NAME = "Você"

local state = { active = false, entering = false, token = 0, director = nil, view = nil, controls = nil }

-- Esperas no relógio único (erros vão para o log pelo agendador). Com o menu de pausa aberto,
-- a partida espera.
local PAUSE_POLL = 0.1
local after = pausable.wrap(function(seconds, fn) clock.after(seconds, fn) end, host.isPaused, PAUSE_POLL)


-- Controles: criados uma vez; os handlers falam com a partida da vez (se houver).
local function ensureControls()
  if state.controls then return state.controls end
  state.controls = controls.new({
    onDraw = function(pile) if state.director then state.director:humanDraw(pile) end end,
    onDiscard = function(card) if state.director then state.director:humanDiscard(card.id) end end,
    onBater = function() if state.director then state.director:humanBater() end end,
    onFocus = function(f) if state.view then state.view:focus(f) end end,
    onReorder = function(id, to) if state.view then state.view:reorder(id, to) end end,
  })
  input.install(state.controls)
  input.setBlocked(host.isPaused)
  return state.controls
end

function game.isActive() return state.active or state.entering end

-- Já na mesa (não só a caminho dela).
function game.isPlaying() return state.active end

-- Liga os controles (uma vez, quando o mod carrega).
function game.install() ensureControls() end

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
    local view = View.new(tbl, {
      humanSeat = humanSeat,
      after = after,
      onHand = function(order) c:setHand(order) end,
      onTurn = function(turn) c:setTurn(turn) end,
    })
    -- quando a tela de vencedor termina, a partida acaba e volta ao menu
    local baseMatchOver = view.matchOver
    view.matchOver = function(v, winner, m)
      local secs = baseMatchOver(v, winner, m)
      v:later(secs, function() if state.token == token then game.quit() end end)
      return secs
    end
    hud.init(tbl)
    local okPause, errPause = pcall(pausemenu.start, host.isPaused)
    if not okPause then log("erro: pausa: " .. tostring(errPause)) end
    state.view = view
    local shown = safeview.wrap(view, function(name, err) log("erro: view." .. name .. ": " .. tostring(err)) end)
    state.director = Director.new({ match = match, view = shown, after = after, humanSeat = humanSeat })
    input.setCandidates(function() return view:candidates() end)
    c:setActive(true)
    input.setCursor(true)
    if consolekeys.release("F10") then log("partida: F10 fora do console da Unreal até o fim da partida") end
    log("partida: começou (" .. (humanSeat and "você + 3 bots" or "só bots") .. ")")
    state.director:start()
  end, function(reason)
    if state.token ~= token then return end
    state.entering = false
    log("partida: não deu para chegar à mesa (" .. tostring(reason) .. ")")
  end)
  return true
end

-- Cada etapa da limpeza roda mesmo se outra falhar.
local function step(name, fn)
  local ok, err = pcall(fn)
  if not ok then log("erro: parar (" .. name .. "): " .. tostring(err)) end
end

function game.stop()
  if not state.active and not state.entering then return end
  state.token = state.token + 1
  state.active, state.entering = false, false
  local director, view = state.director, state.view
  state.director, state.view = nil, nil
  step("diretor", function() if director then director:stop() end end)
  step("view", function() if view then view:dispose() end end)
  step("controles", function() if state.controls then state.controls:setActive(false) end end)
  step("alvos", function() input.setCandidates(function() return {} end) end)
  step("mão", function() look.reset() end)
  step("cursor", function() input.setCursor(false) end)
  step("console", function() consolekeys.restore() end)
  step("cartas", function() cardview.destroyAll() end)
  step("pose", function() host.restorePose() end)
  step("textos", function() hud.clear() end)
  step("pausa", function() pausemenu.stop() end)
  step("mesa", function() host.release() end)
  log("partida encerrada")
end

-- Para o console de dev: a partida em curso.
function game.debug() return { director = state.director, view = state.view, controls = state.controls } end

-- Sai da partida (fim da partida ou SAIR DA PARTIDA na pausa) e volta ao menu.
function game.quit()
  local wasAtTable = host.isAtTable()
  game.stop()
  if wasAtTable then host.leave() end
end

return game
