--[[
  Cartas na mesa: um ator BP_CardBeteJack por card.id.
  Convenção (conferida no jogo): num Xf qualquer, a carta na identidade mostra a FACE para +Z,
  com o topo da face no +Y local. faceUp = false vira a carta (180° no eixo do comprimento, Y fixo)
  e mostra o verso para +Z.
  Xf = { loc = {X,Y,Z}, rot = {Pitch,Yaw,Roll} }
]]
local cards = require("cacheta.cards")
local log = require("cacheta.ue.log")

local cardview = {}

local CARD_CLASS = "/Game/0_Game/Betejack/Actors/BP_CardBeteJack.BP_CardBeteJack_C"
local CARD_CLASS_NAME = "BP_CardBeteJack_C"
-- Mão do humano: frame do leque a partir da câmera fixa. Com esta rotação, o frame do leque
-- tem +Z apontando para a câmera, +Y para cima e -X para a direita da tela.
cardview.HUMAN_HAND_OFFSET = { loc = { X = 48, Y = 0, Z = -25 }, rot = { Pitch = 0, Yaw = -90, Roll = -90 } }
-- Cartas na mão dos bots ficam menores (as cartas do jogo têm 18 × 27 cm).
cardview.BOT_SCALE = 0.6
local FLIP = { loc = { X = 0, Y = 0, Z = 0 }, rot = { Pitch = 0, Yaw = 180, Roll = 180 } }
local QUERY_ONLY, ECC_VISIBILITY, ECR_BLOCK = 1, 0, 2
local KEEP_WORLD = 1

local pool = {} -- card.id -> { actor, card, faceUp }
local tweens = {} -- card.id -> token da animação em curso (uma nova cancela a anterior)
local STEP_MS = 16
local state = { cls = nil }

local function valid(o) return o ~= nil and o:IsValid() end
local function km() return StaticFindObject("/Script/Engine.Default__KismetMathLibrary") end
local function gs() return StaticFindObject("/Script/Engine.Default__GameplayStatics") end

-- A raiz do ator é o próprio mesh, com escala própria (0.183, 0.267, 0.183): escalas são relativas a ela.
local baseScale = nil
local function scaled(k)
  local b = baseScale or { X = 1, Y = 1, Z = 1 }
  return { X = b.X * k, Y = b.Y * k, Z = b.Z * k }
end
local function toXf(t)
  local loc, rot, scale = {}, {}, {}
  km():BreakTransform(t, loc, rot, scale)
  -- o UE4SS preenche as tabelas de saída com os campos do struct
  return {
    loc = { X = loc.X, Y = loc.Y, Z = loc.Z },
    rot = { Pitch = rot.Pitch, Yaw = rot.Yaw, Roll = rot.Roll },
  }
end

-- child expresso no frame de parent -> Xf no mundo (ou no frame do avô).
local ONE = { X = 1, Y = 1, Z = 1 }
function cardview.compose(child, parent)
  local a = km():MakeTransform(child.loc, child.rot, ONE)
  local b = km():MakeTransform(parent.loc, parent.rot, ONE)
  return toXf(km():ComposeTransforms(a, b))
end

local function localPose(localXf, faceUp)
  if faceUp then return localXf end
  return cardview.compose(FLIP, localXf)
end

local function cardClass()
  if valid(state.cls) then return state.cls end
  local cls = StaticFindObject(CARD_CLASS)
  if not valid(cls) then
    local loaded = LoadAsset(CARD_CLASS)
    cls = valid(loaded) and loaded or StaticFindObject(CARD_CLASS)
  end
  state.cls = cls
  return cls
end

local function world()
  local gm = FindFirstOf("GameModeBase")
  return gm:GetWorld()
end

function cardview.actorOf(card)
  local e = pool[card.id]
  if e and valid(e.actor) then return e.actor end
  local a = world():SpawnActor(cardClass(), { X = 0, Y = 0, Z = -1000 }, { Pitch = 0, Yaw = 0, Roll = 0 })
  if not baseScale then
    local s = a:GetActorScale3D()
    baseScale = { X = s.X, Y = s.Y, Z = s.Z }
  end
  local mesh = a.CardMesh
  mesh:SetCustomPrimitiveDataFloat(0, cards.atlasIndex(card))
  mesh:SetCollisionEnabled(QUERY_ONLY)
  mesh:SetCollisionResponseToChannel(ECC_VISIBILITY, ECR_BLOCK)
  pool[card.id] = { actor = a, card = card, faceUp = false }
  return a
end

-- Ator já criado para a carta, sem criar um novo (nil se não houver).
function cardview.existing(card)
  local e = pool[card.id]
  if e and valid(e.actor) then return e.actor end
  return nil
end

function cardview.cardAt(actor)
  if not valid(actor) then return nil end
  local addr = actor:GetAddress()
  for _, e in pairs(pool) do
    if valid(e.actor) and e.actor:GetAddress() == addr then return e.card end
  end
  return nil
end

local function detach(a)
  if valid(a:GetAttachParentActor()) or valid(a.RootComponent:GetAttachParent()) then
    a:K2_DetachFromActor(KEEP_WORLD, KEEP_WORLD, KEEP_WORLD)
  end
end

-- Anima posição, rotação (slerp) e escala até target. O PlayMoveAnimation do jogo só move a posição.
local function animate(id, a, target, toScale, seconds)
  local token = {}
  tweens[id] = token
  local l0, r0, s0 = a:K2_GetActorLocation(), a:K2_GetActorRotation(), a:GetActorScale3D()
  local fromLoc = { X = l0.X, Y = l0.Y, Z = l0.Z }
  local fromRot = { Pitch = r0.Pitch, Yaw = r0.Yaw, Roll = r0.Roll }
  local fromScale = { X = s0.X, Y = s0.Y, Z = s0.Z }
  local w = world()
  local t0 = gs():GetRealTimeSeconds(w)
  local done = false
  LoopAsync(STEP_MS, function()
    if done then return true end
    ExecuteInGameThread(function()
      if done then return end
      if tweens[id] ~= token or not valid(a) then done = true; return end
      local u = math.min(1, (gs():GetRealTimeSeconds(w) - t0) / seconds)
      local e = u * u * (3 - 2 * u)
      local loc = km():VLerp(fromLoc, target.loc, e)
      local rot = km():RLerp(fromRot, target.rot, e, true)
      a:K2_SetActorLocationAndRotation(loc, rot, false, {}, false)
      a:SetActorScale3D({
        X = fromScale.X + (toScale.X - fromScale.X) * e,
        Y = fromScale.Y + (toScale.Y - fromScale.Y) * e,
        Z = fromScale.Z + (toScale.Z - fromScale.Z) * e,
      })
      if u >= 1 then
        tweens[id] = nil
        done = true
      end
    end)
    return false
  end)
end

-- Põe a carta em parentXf ∘ localXf (no mundo). seconds > 0 anima. scale (padrão 1) vale para
-- a carta e para o deslocamento local (leque dos bots: cardview.BOT_SCALE).
function cardview.place(card, parentXf, localXf, faceUp, seconds, scale)
  local k = scale or 1
  local a = cardview.actorOf(card)
  detach(a)
  local l = localXf
  if k ~= 1 then
    l = { loc = { X = l.loc.X * k, Y = l.loc.Y * k, Z = l.loc.Z * k }, rot = l.rot }
  end
  local target = cardview.compose(localPose(l, faceUp), parentXf)
  if seconds and seconds > 0 then
    animate(card.id, a, target, scaled(k), seconds)
  else
    tweens[card.id] = nil
    a:K2_SetActorLocationAndRotation(target.loc, target.rot, false, {}, false)
    a:SetActorScale3D(scaled(k))
  end
  pool[card.id].faceUp = faceUp
end

function cardview.destroyAll()
  for _, a in ipairs(FindAllOf(CARD_CLASS_NAME) or {}) do
    if valid(a) then a:K2_DestroyActor() end
  end
  pool = {}
  tweens = {}
end

return cardview
