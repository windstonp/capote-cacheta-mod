--[[
  Menu de pausa do jogo (CapoteRivePause) durante a Cacheta: onde diria "tutorial" diz "partida"
  (gamerefs.pause.fields, texts.pauseText) e os textos do Truco viram os da Cacheta
  (gamerefs.pause.truco, texts.PAUSE). restore() devolve o que era do jogo.
  Um campo com ponto ("Leave.Label") é um VM dentro do VM do Board (spike-fase2 Q7).
  O jogo preenche o VM quando a pausa abre (sem função que um gancho pegue: é C++), então start()
  troca os textos no mesmo quadro em que a pausa aparece, até stop().
]]
local gamerefs = require("cacheta.ue.gamerefs")
local texts = require("cacheta.texts")
local clock = require("cacheta.ue.clock")
local log = require("cacheta.ue.log")

local pausemenu = {}

-- saved[campo] = { original = texto do jogo, ours = texto da Cacheta }
local saved = {}
-- watching: start() ligado; task: a tarefa do relógio (uma só, mesmo com start() repetido)
local watch = { on = false, task = false }

local function valid(o) return o ~= nil and o:IsValid() end

local function boardVM()
  local w = FindFirstOf("CapoteRivePause")
  if not valid(w) then return nil end
  local board = w[gamerefs.pause.vm]
  if not valid(board) then return nil end
  local vm = board.RiveArtboard and board.RiveArtboard.BoundViewModel
  return valid(vm) and vm or nil
end

-- "Leave.Label" → (VM do Leave, "Label")
local function resolve(root, path)
  local parts = {}
  for part in path:gmatch("[^%.]+") do parts[#parts + 1] = part end
  local vm = root
  for i = 1, #parts - 1 do
    local out = {}
    vm:GetViewModelValue(parts[i], out)
    if not valid(out.OutViewModel) then return nil end
    vm = out.OutViewModel
  end
  return vm, parts[#parts]
end

local function getStr(vm, name)
  local out = {}
  if vm:GetStringValue(name, out) and out.OutString then return out.OutString:ToString() end
  return nil
end

-- Põe o texto da Cacheta; se o jogo reescreveu o campo, o texto dele vira o novo original.
local function put(vm, name, path, current, ours)
  local s = saved[path]
  if s and current == s.ours then return end
  if ours == current then return end
  saved[path] = { original = current, ours = ours }
  vm:SetStringValue(name, ours)
end

-- Pode ser chamado de novo (a cada vez que a pausa abre): não guarda o próprio texto como original.
function pausemenu.apply()
  local root = boardVM()
  if not root then return false end
  for _, path in ipairs(gamerefs.pause.fields) do
    local vm, name = resolve(root, path)
    local current = vm and getStr(vm, name)
    if current then
      local s = saved[path]
      local ours = (s and current == s.ours) and current or texts.pauseText(current)
      put(vm, name, path, current, ours)
    end
  end
  for _, path in ipairs(gamerefs.pause.truco or {}) do
    local ours = texts.PAUSE[path]
    local vm, name
    if ours then vm, name = resolve(root, path) end
    local current = vm and getStr(vm, name)
    if current then put(vm, name, path, current, ours) end
  end
  return true
end

function pausemenu.restore()
  local root = boardVM()
  local list = saved
  saved = {}
  if not root then return end
  for path, s in pairs(list) do
    local vm, name = resolve(root, path)
    if vm and getStr(vm, name) == s.ours then vm:SetStringValue(name, s.original) end
  end
end

-- Durante a partida: aplica agora e a cada quadro com a pausa aberta (só escreve o que mudou).
function pausemenu.start(isPaused)
  watch.on = true
  pausemenu.apply()
  if watch.task then return end
  watch.task = true
  clock.every(function()
    if not watch.on then
      watch.task = false
      return true
    end
    if isPaused() then
      local ok, err = pcall(pausemenu.apply)
      if not ok then
        log("erro: pausa: " .. tostring(err))
        watch.on, watch.task = false, false
        return true
      end
    end
    return false
  end)
end

function pausemenu.stop()
  watch.on = false
  pausemenu.restore()
end

return pausemenu
