--[[
  Cartas na mesa: um ator BP_CardBeteJack por card.id.
  Convenção (conferida no jogo): num Xf qualquer, a carta na identidade mostra a FACE para +Z,
  com o topo da face no +Y local. faceUp = false vira a carta (180° no eixo do comprimento, Y fixo)
  e mostra o verso para +Z.
  Todas as cartas têm o tamanho das do Truco (gamerefs.card.scale). Na mão, a carta fica presa ao
  socket do personagem e acompanha a animação dele (hold).
  Xf = { loc = {X,Y,Z}, rot = {Pitch,Yaw,Roll} }
]]
local cards = require("cacheta.cards")
local rotpath = require("cacheta.rotpath")
local gamerefs = require("cacheta.ue.gamerefs")
local log = require("cacheta.ue.log")
local clock = require("cacheta.ue.clock")

local cardview = {}

local CARD_CLASS = "/Game/0_Game/Betejack/Actors/BP_CardBeteJack.BP_CardBeteJack_C"
local CARD_CLASS_NAME = "BP_CardBeteJack_C"
local FLIP = { loc = { X = 0, Y = 0, Z = 0 }, rot = { Pitch = 0, Yaw = 180, Roll = 180 } }
local QUERY_ONLY, ECC_VISIBILITY, ECR_BLOCK = 1, 0, 2
local KEEP_WORLD, SNAP_TO_TARGET = 1, 2
local RTS_WORLD = 0

-- Aura da pilha em foco: uma placa com o indicador de carta vencedora do jogo, em amarelo, maior que a
-- carta (a moldura fica em volta da pilha). O material só desenha do lado da face, por isso é uma placa
-- de face para cima sob a pilha, e não um overlay nas cartas do monte (spike f3_plate2).
local AURA_MATERIAL = "/Game/0_Game/Materials/M_WinningCardIndicator.M_WinningCardIndicator"
local AURA_COLOR = { R = 10, G = 7.5, B = 0, A = 1 } -- o do jogo é laranja (7, 2,17, 0)
local AURA_SIZE = 1.4

local pool = {} -- card.id -> { actor, card, faceUp }
local aura = { actor = nil }
local tweens = {} -- card.id -> animação em curso no relógio (uma nova cancela a anterior)
local state = { cls = nil }

local function valid(o) return o ~= nil and o:IsValid() end
local kmLib = nil
local function km()
  if not (kmLib and kmLib:IsValid()) then kmLib = StaticFindObject("/Script/Engine.Default__KismetMathLibrary") end
  return kmLib
end

-- A raiz do ator é o próprio mesh, com escala própria (0.183, 0.267, 0.183): escalas são relativas a
-- ela, vezes gamerefs.card.scale (a carta do 21 tem 18 × 27 cm; a do Truco, 5,5 × 8).
local baseScale = nil
local function scaled(k)
  local b = baseScale or { X = 1, Y = 1, Z = 1 }
  local m = gamerefs.card.scale * k
  return { X = b.X * m, Y = b.Y * m, Z = b.Z * m }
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

-- No convidado não há game mode: o mundo vem do estado do jogo.
local function world()
  local holder = FindFirstOf("GameModeBase")
  if not valid(holder) then holder = FindFirstOf("GameStateBase") end
  return holder:GetWorld()
end

-- Face escondida (gamerefs.online.hiddenFace, spike-fase3 Q8): um material dinâmico com o verso no lugar
-- do atlas mostra o verso dos dois lados; revelar devolve o atlas e o índice. card.rank == nil = escondida.
local function texture(path)
  local tex = StaticFindObject(path)
  if not valid(tex) and LoadAsset then
    local loaded = LoadAsset(path)
    tex = valid(loaded) and loaded or StaticFindObject(path)
  end
  return tex
end

local function applyFace(e)
  local H = gamerefs.online.hiddenFace
  local mesh = e.actor.CardMesh
  if e.card.rank == nil then
    if not valid(e.mid) then e.mid = mesh:CreateDynamicMaterialInstance(0, nil, FName("Cacheta_Hidden")) end
    e.mid:SetScalarParameterValue(FName(H.useAtlas), 0)
    e.mid:SetTextureParameterValue(FName(H.atlasParam), texture(H.back))
    return
  end
  if valid(e.mid) then
    e.mid:SetScalarParameterValue(FName(H.useAtlas), 1)
    e.mid:SetTextureParameterValue(FName(H.atlasParam), texture(H.atlas))
  end
  mesh:SetCustomPrimitiveDataFloat(0, cards.atlasIndex(e.card))
end

-- As cartas e a aura do mod ficam só neste PC (num servidor de escuta não vão para os convidados).
local function localOnly(a)
  pcall(function() a:SetReplicates(false) end)
  return a
end

local function spawnCard()
  local a = localOnly(world():SpawnActor(cardClass(), { X = 0, Y = 0, Z = -1000 }, { Pitch = 0, Yaw = 0, Roll = 0 }))
  if not baseScale then
    local s = a:GetActorScale3D()
    baseScale = { X = s.X, Y = s.Y, Z = s.Z }
  end
  return a
end

function cardview.actorOf(card)
  local e = pool[card.id]
  if e and valid(e.actor) then
    -- online o id volta em outra rodada com outra carta: o ator passa a mostrar a nova
    if e.card ~= card then e.card = card; applyFace(e) end
    return e.actor
  end
  local a = spawnCard()
  local mesh = a.CardMesh
  mesh:SetCollisionEnabled(QUERY_ONLY)
  mesh:SetCollisionResponseToChannel(ECC_VISIBILITY, ECR_BLOCK)
  pool[card.id] = { actor = a, card = card, faceUp = false }
  applyFace(pool[card.id])
  return a
end

-- A carta passou a ter face (ou a perdeu): o ator mostra o que card diz.
function cardview.setFace(card)
  local e = pool[card.id]
  if not (e and valid(e.actor)) then return end
  e.card = card
  applyFace(e)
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

-- Anima posição, rotação e escala até target, no relógio único (cacheta.ue.clock).
-- A rotação segue o cacheta.rotpath: a face de uma carta escondida não passa pela vista de ninguém.
-- O PlayMoveAnimation do jogo só move a posição.
local function stopTween(id)
  local h = tweens[id]
  if h then clock.cancel(h) end
  tweens[id] = nil
end

-- A carta mudou de id (o monte do convidado é de provisórias): o ator vai junto. Um ator que já tinha o
-- id novo sai.
function cardview.rename(fromId, toId)
  if fromId == toId then return end
  local e = pool[fromId]
  if not e then return end
  local old = pool[toId]
  if old and valid(old.actor) and old.actor ~= e.actor then old.actor:K2_DestroyActor() end
  pool[toId], pool[fromId] = e, nil
  stopTween(fromId) -- a animação confere o id dela; a próxima parte de onde a carta está
  stopTween(toId)
end

local function v3(v) return { X = v.X, Y = v.Y, Z = v.Z } end
local function r3(r) return { Pitch = r.Pitch, Yaw = r.Yaw, Roll = r.Roll } end

-- relative = true: anima a posição relativa ao pai (a carta já presa na mão segue a animação dele).
-- done() roda no fim (prender a carta no socket).
local function animate(id, a, target, toScale, seconds, relative, done)
  stopTween(id)
  local root = a.RootComponent
  local fromLoc = relative and v3(root.RelativeLocation) or v3(a:K2_GetActorLocation())
  local fromRot = relative and r3(root.RelativeRotation) or r3(a:K2_GetActorRotation())
  local fromScale = v3(a:GetActorScale3D())
  local turn = rotpath.new(fromRot, target.rot)
  local t0 = nil
  local h
  h = clock.every(function(now)
    if tweens[id] ~= h then return true end
    if not valid(a) then tweens[id] = nil; return true end
    t0 = t0 or now
    local u = math.min(1, (now - t0) / seconds)
    local e = u * u * (3 - 2 * u)
    local loc, rot = km():VLerp(fromLoc, target.loc, e), turn(e)
    if relative then
      root:K2_SetRelativeLocationAndRotation(loc, rot, false, {}, false)
    else
      a:K2_SetActorLocationAndRotation(loc, rot, false, {}, false)
    end
    a:SetActorScale3D({
      X = fromScale.X + (toScale.X - fromScale.X) * e,
      Y = fromScale.Y + (toScale.Y - fromScale.Y) * e,
      Z = fromScale.Z + (toScale.Z - fromScale.Z) * e,
    })
    if u >= 1 then
      tweens[id] = nil
      if done then done() end
      return true
    end
    return false
  end)
  tweens[id] = h
end

-- Põe a carta em parentXf ∘ localXf (no mundo). seconds > 0 anima. scale (padrão 1) vale para
-- a carta e para o deslocamento local.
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
    stopTween(card.id)
    a:K2_SetActorLocationAndRotation(target.loc, target.rot, false, {}, false)
    a:SetActorScale3D(scaled(k))
  end
  pool[card.id].faceUp = faceUp
end

local function attachedTo(a, mesh, socket)
  local parent = a.RootComponent:GetAttachParent()
  return valid(parent) and parent:GetAddress() == mesh:GetAddress()
    and a.RootComponent:GetAttachSocketName():ToString() == socket
end

-- Na mão: a carta fica presa ao socket do mesh do personagem, em slotXf (relativo ao socket).
-- faceUp = true mostra a face para quem segura (os outros veem o verso). seconds > 0 anima:
-- de fora da mão, pelo mundo até o socket e então prende; já na mão, pela posição relativa.
function cardview.hold(card, mesh, socket, slotXf, faceUp, seconds)
  local a = cardview.actorOf(card)
  local pose = localPose({ loc = slotXf.loc, rot = km():ComposeRotators(gamerefs.card.faceFix, slotXf.rot) }, faceUp)
  local size = scaled(1)
  local function attach()
    if not (valid(a) and valid(mesh)) then return end
    a:K2_AttachToComponent(mesh, FName(socket), SNAP_TO_TARGET, SNAP_TO_TARGET, SNAP_TO_TARGET, true)
    a.RootComponent:K2_SetRelativeLocationAndRotation(pose.loc, pose.rot, false, {}, false)
    a:SetActorScale3D(size)
  end
  local inHand = attachedTo(a, mesh, socket)
  if not (seconds and seconds > 0) then
    stopTween(card.id)
    attach()
  elseif inHand then
    animate(card.id, a, pose, size, seconds, true)
  else
    detach(a)
    local target = cardview.compose(pose, toXf(mesh:GetSocketTransform(FName(socket), RTS_WORLD)))
    animate(card.id, a, target, size, seconds, false, attach)
  end
  pool[card.id].faceUp = faceUp
end

-- Destrói só as cartas que o mod criou (as do jogo, no menu ou no 21, ficam).
local function auraActor()
  if valid(aura.actor) then return aura.actor end
  local a = spawnCard()
  local mat = StaticFindObject(AURA_MATERIAL)
  if not valid(mat) then
    local loaded = LoadAsset(AURA_MATERIAL)
    mat = valid(loaded) and loaded or StaticFindObject(AURA_MATERIAL)
  end
  local mesh = a.CardMesh
  mesh:SetCollisionEnabled(0)
  local kml = StaticFindObject("/Script/Engine.Default__KismetMaterialLibrary")
  if valid(mat) and valid(kml) then
    local mid = kml:CreateDynamicMaterialInstance(a, mat, FName("Cacheta_Aura"), 0)
    mid:SetVectorParameterValue(FName("Color"), AURA_COLOR)
    mesh:SetMaterial(0, mid)
  else
    log("aura: material não encontrado")
  end
  aura.actor = a
  return a
end

-- Mostra a aura em parentXf ∘ localXf, de face para cima; parentXf = nil esconde.
function cardview.aura(parentXf, localXf)
  if not parentXf then
    if valid(aura.actor) then aura.actor:SetActorHiddenInGame(true) end
    return
  end
  local a = auraActor()
  local target = cardview.compose(localXf, parentXf)
  a:K2_SetActorLocationAndRotation(target.loc, target.rot, false, {}, false)
  a:SetActorScale3D(scaled(AURA_SIZE))
  a:SetActorHiddenInGame(false)
end

-- Rodada nova: sai da mesa todo ator cujo id não está em ids (conjunto id -> true).
function cardview.keepOnly(ids)
  for id, e in pairs(pool) do
    if not ids[id] then
      if tweens[id] then stopTween(id) end
      if valid(e.actor) then e.actor:K2_DestroyActor() end
      pool[id] = nil
    end
  end
end

function cardview.destroyAll()
  if valid(aura.actor) then aura.actor:K2_DestroyActor() end
  aura.actor = nil
  for _, v in pairs(pool) do
    if valid(v.actor) then v.actor:K2_DestroyActor() end
  end
  for id in pairs(tweens) do stopTween(id) end
  pool = {}
  tweens = {}
end

return cardview
