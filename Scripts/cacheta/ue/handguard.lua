--[[
  A mão de cada pessoa fica onde ela quer (mesa online, no anfitrião).
  A mão do personagem é a variável replicada lookingAtCards; quem a muda é "Set Looking At Cards", uma
  chamada "executar no servidor". No convidado, cerca de 1 s depois de ele levantar a mão, o servidor
  executa um "Set Looking At Cards(false)" que ninguém pediu, e a mão desce (sonda da mão, log de
  2026-12-15). O anfitrião é o servidor: quando a mão de uma pessoa desce sem ela querer, ele a levanta
  de volta no mesmo quadro, antes de a rede mandar o valor, e o convidado nem vê a mão descer.
  - O que cada um quer: o Espaço daqui (look.isOn) no lugar do anfitrião; nos outros, o aviso "look" do
    convidado (want). Bots e quem saiu ficam de fora.
  - Uma mão que sobe nunca é segurada (o Espaço do convidado pode chegar antes do aviso dele); um aviso
    de abaixar abaixa.
  start(seats, mySeat): seats[g] = { pawn, peer|nil }; want(g, on); forget(g); stop().
]]
local look = require("cacheta.ue.look")
local log = require("cacheta.ue.log")

local handguard = {}

local SET = "Set Looking At Cards"
local PATH = "/Game/0_Game/Characters/BP_CardCharacter.BP_CardCharacter_C:" .. SET
local MAX_LOGS = 50

local state = { active = false, hooked = false, busy = false }

local function addr(o)
  local ok, a = pcall(function() return o:GetAddress() end)
  return ok and a or o
end

local function valid(o)
  local ok, v = pcall(function() return o:IsValid() end)
  return ok and v
end

-- O que a pessoa do lugar g quer: true, false, ou nil (bot, quem saiu, fora da mesa).
local function wanted(g)
  if not g or not state.people[g] then return nil end
  if g == state.me then return look.isOn() end
  return state.wants[g] or false
end

local function seatOfPawn(pawn)
  local a = addr(pawn)
  for g, s in ipairs(state.seats) do
    if s.pawn ~= nil and addr(s.pawn) == a then return g end
  end
end

-- Põe a mão do lugar g como a pessoa quer (o "Set" no servidor; o gancho não reage a esta chamada).
local function apply(g, on)
  local pawn = state.seats[g] and state.seats[g].pawn
  if not valid(pawn) then return end
  state.busy = true
  local ok, err = pcall(function() pawn[SET](pawn, on) end)
  state.busy = false
  if not ok then log("erro: mão: lugar " .. g .. ": " .. tostring(err)) end
end

local function onSet(ctx, arg)
  if not state.active or state.busy then return end
  local okP, pawn = pcall(function() return ctx:get() end)
  local okV, on = pcall(function() return arg:get() end)
  if not (okP and okV) or on ~= false then return end
  local g = seatOfPawn(pawn)
  if wanted(g) ~= true then return end
  if state.logs < MAX_LOGS then
    state.logs = state.logs + 1
    log("mão: o jogo abaixou a mão do lugar " .. g .. " sem a pessoa pedir; ela volta")
  end
  apply(g, true)
end

function handguard.start(seats, mySeat)
  handguard.stop()
  state.active, state.seats, state.me = true, seats, mySeat
  state.people, state.wants, state.logs = {}, {}, 0
  for g, s in ipairs(seats) do if s.peer ~= nil then state.people[g] = true end end
  if not state.hooked then
    state.hooked = true
    local ok, err = pcall(RegisterHook, PATH, onSet)
    if not ok then log("erro: mão: gancho: " .. tostring(err)) end
  end
end

-- O convidado do lugar g quer a mão assim: guarda e, se o personagem está diferente, põe.
function handguard.want(g, on)
  if not state.active or not state.people[g] or g == state.me then return end
  state.wants[g] = on
  local pawn = state.seats[g] and state.seats[g].pawn
  local okC, cur = pcall(function() return pawn.lookingAtCards end)
  if okC and cur ~= on then apply(g, on) end
end

-- O lugar g ficou com um bot: a mesa não segura mais a mão dele.
function handguard.forget(g)
  if not state.active then return end
  state.people[g], state.wants[g] = nil, nil
end

function handguard.stop()
  state.active = false
end

return handguard
