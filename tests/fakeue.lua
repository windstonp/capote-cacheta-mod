-- Unreal falsa mínima para testar módulos cacheta.ue.* no lupa (só o que eles chamam).
local scheduler = require("cacheta.scheduler")

local M = {}

-- UObject falso: IsValid() segue o campo `valid`.
local function obj(fields)
  local o = fields or {}
  if o.valid == nil then o.valid = true end
  o.IsValid = function(self) return self.valid end
  return o
end
M.obj = obj

local function vec(x, y, z) return { X = x, Y = y, Z = z } end

-- Instala globais da Unreal e troca log/relógio por falsos. Devolve o "mundo".
function M.new()
  local ue = { first = {}, all = {}, static = {}, logs = {}, now = 0 }
  local s = scheduler.new()
  ue.scheduler = s

  _G.FindFirstOf = function(name) return ue.first[name] end
  _G.FindAllOf = function(name) return ue.all[name] end
  _G.StaticFindObject = function(path) return ue.static[path] end
  _G.FName = function(n) return { ToString = function() return n end, name = n } end
  _G.FText = function(t) return { ToString = function() return t end, text = t } end
  ue.hooks = {}
  _G.RegisterHook = function(path, fn) ue.hooks[path] = fn; return 1, 2 end
  -- ganchos de troca de mapa: M.loadMap(ue) chama os de antes e depois do carregamento
  ue.loadMapPre, ue.loadMapPost = {}, {}
  _G.RegisterLoadMapPreHook = function(fn) ue.loadMapPre[#ue.loadMapPre + 1] = fn end
  _G.RegisterLoadMapPostHook = function(fn) ue.loadMapPost[#ue.loadMapPost + 1] = fn end
  -- objetos criados em tempo de execução (o contexto que engole teclas): MapKey anota as teclas
  _G.StaticConstructObject = function(cls, outer, name)
    local o = obj({ class = cls, outer = outer, name = name:ToString(), keys = {} })
    o.MapKey = function(self, _, key) self.keys[#self.keys + 1] = key.KeyName:ToString() end
    return o
  end
  -- linha do tempo de efeitos que os testes comparam em ordem (cortina, partida pronta...)
  ue.events = {}

  package.loaded["cacheta.ue.log"] = function(msg) ue.logs[#ue.logs + 1] = tostring(msg) end
  ue.logHas = function(text)
    for _, l in ipairs(ue.logs) do if l:find(text, 1, true) then return true end end
    return false
  end
  package.loaded["cacheta.ue.clock"] = {
    start = function() end,
    after = function(seconds, fn) return s:after(seconds, fn) end,
    every = function(fn, opts) return s:every(fn, opts) end,
    cancel = function(id) s:cancel(id) end,
  }
  -- módulos da Unreal carregam de novo a cada mundo falso
  for name in pairs(package.loaded) do
    if name:find("^cacheta%.ue%.") and name ~= "cacheta.ue.log" and name ~= "cacheta.ue.clock" then
      package.loaded[name] = nil
    end
  end

  ue.static["/Script/Engine.Default__KismetMathLibrary"] = obj({
    ComposeRotators = function(_, a, b)
      return { Pitch = a.Pitch + b.Pitch, Yaw = a.Yaw + b.Yaw, Roll = a.Roll + b.Roll }
    end,
    FindLookAtRotation = function() return { Pitch = -10, Yaw = 0, Roll = 0 } end,
    TransformLocation = function(_, _, p) return p end,
  })
  ue.static["/Script/Engine.CameraActor"] = obj({})
  ue.first["CapoteGameInstance"] = obj({
    TravelLoadingFadeInDuration = 1,
    StartTrucoTutorialMatch = function() end,
    OpenDefaultMainMenuWithTravelLoadingScreen = function(self) self.wentToMenu = true end,
    ShowTravelLoadingScreen = function() ue.events[#ue.events + 1] = "show" end,
    HideTravelLoadingScreen = function(_, animate) ue.events[#ue.events + 1] = animate and "hide" or "hide now" end,
  })
  -- roteiro do tutorial do Truco: o passo 1 é um diálogo (tipo 0), que o E confirma
  ue.tutorialSteps = { { StepType = 0, InputID = FName("None") } }
  ue.static["/Game/0_Game/Truco/Data/DA_TrucoTutorial.DA_TrucoTutorial"] = obj({ PaulistaScript = { Steps = ue.tutorialSteps } })
  ue.static["/Script/EnhancedInput.InputAction"] = obj({ name = "InputAction" })
  ue.static["/Script/EnhancedInput.InputMappingContext"] = obj({ name = "InputMappingContext" })
  -- subsistema do Enhanced Input: o IMC_Truco está ligado com prioridade 100 (medido na mesa nativa)
  local imcTruco = obj({ name = "IMC_Truco" })
  ue.static["/Game/0_Game/Input/Truco/IMC_Truco.IMC_Truco"] = imcTruco
  local sub = obj({ contexts = { [imcTruco] = 100 }, calls = {} })
  sub.HasMappingContext = function(self, ctx, out)
    out.OutFoundPriority = self.contexts[ctx] or -1
    return self.contexts[ctx] ~= nil
  end
  sub.AddMappingContext = function(self, ctx, priority)
    self.contexts[ctx] = priority
    self.calls[#self.calls + 1] = "add " .. ctx.name .. " " .. priority
  end
  sub.RemoveMappingContext = function(self, ctx)
    self.contexts[ctx] = nil
    self.calls[#self.calls + 1] = "remove " .. ctx.name
  end
  ue.first["EnhancedInputLocalPlayerSubsystem"] = sub
  return ue
end

-- Uma troca de mapa: os ganchos de antes (o mapa velho ainda existe) e os de depois.
function M.loadMap(ue)
  for _, fn in ipairs(ue.loadMapPre) do fn() end
  for _, fn in ipairs(ue.loadMapPost) do fn() end
end

-- ViewModel de Rive falso: strings[nome] com Get/SetStringValue; children[nome] com GetViewModelValue;
-- bools e colors com Get/SetBoolValue e SetColorValue (a cor não se lê, como na Unreal). Um campo em
-- vm.fail dá erro em qualquer chamada.
function M.viewModel(strings, children)
  local vm = obj({ strings = strings or {}, children = children or {}, bools = {}, colors = {}, fail = {} })
  local function check(self, n) if self.fail[n] then error("campo " .. n .. " não existe") end end
  vm.GetStringValue = function(self, n, out)
    check(self, n)
    local v = self.strings[n]
    if v == nil then return false end
    out.OutString = { ToString = function() return v end }
    return true
  end
  vm.SetStringValue = function(self, n, v) check(self, n); self.strings[n] = v end
  vm.GetBoolValue = function(self, n, out) check(self, n); out.OutValue = self.bools[n] == true end
  vm.SetBoolValue = function(self, n, v) check(self, n); self.bools[n] = v end
  vm.SetColorValue = function(self, n, c) check(self, n); self.colors[n] = c end
  vm.GetViewModelValue = function(self, n, out)
    out.OutViewModel = self.children[n]
    return self.children[n] ~= nil
  end
  return vm
end

-- Menu de pausa do jogo (CapoteRivePause) com o VM do Board; fechado.
function M.pauseMenu(ue, vm)
  local board = obj({ RiveArtboard = { BoundViewModel = vm }, IsVisible = function() return false end })
  ue.first["CapoteRivePause"] = obj({ Board = board })
  return board
end

-- Avança o relógio falso `seconds` em quadros de `dt`.
function M.advance(ue, seconds, dt)
  dt = dt or 0.05
  local stop = ue.now + seconds
  while ue.now < stop do
    ue.now = ue.now + dt
    ue.scheduler:step(ue.now)
  end
end

-- PlayerController falso: pc.down[nome] = true aperta uma tecla; guarda a vista, a rotação e a
-- câmera de assento pedidas.
local function playerController()
  local pc = obj({ down = {}, viewTargets = {}, rot = { Pitch = 0, Yaw = 0, Roll = 0 } })
  pc.IsInputKeyDown = function(self, k) return self.down[k.KeyName.name] == true end
  pc.WasInputKeyJustPressed = function() return false end
  pc.SetViewTargetWithBlend = function(self, target) self.viewTargets[#self.viewTargets + 1] = target end
  pc.GetMousePosition = function() return false end
  pc.GetControlRotation = function(self) return self.rot end
  pc.SetControlRotation = function(self, r) self.rot = r end
  pc.ClientSetViewTargetToSeatCamera = function(self, i) self.seatCamera = i end
  -- como na Unreal, ignorar o olhar é um contador: cada true soma, cada false tira (mínimo 0)
  pc.ignoreLook = 0
  pc.SetIgnoreLookInput = function(self, on) self.ignoreLook = math.max(0, self.ignoreLook + (on and 1 or -1)) end
  pc.IsLookInputIgnored = function(self) return self.ignoreLook > 0 end
  return pc
end

-- Componente de cena falso (âncora do deck) com posição e yaw.
local function anchor(loc, yaw)
  return obj({
    K2_GetComponentLocation = function() return { X = loc.X, Y = loc.Y, Z = loc.Z } end,
    K2_GetComponentRotation = function() return { Pitch = 0, Yaw = yaw, Roll = 0 } end,
  })
end

-- A mesa do bar com 4 assentos e o tutorial congelado. Devolve o game mode falso.
function M.trucoTable(ue, map)
  map = map or "World /Game/Maps/L_Bar.L_Bar"
  local world = obj({ GetFullName = function() return map end })
  local spots = { vec(-100, 0, 0), vec(0, -100, 0), vec(100, 0, 0), vec(0, 100, 0) }
  local controllers, tags = {}, {}
  for i, p in ipairs(spots) do
    local mesh = obj({ GetSocketLocation = function() return vec(p.X, p.Y, p.Z + 150) end })
    local pawn = obj({
      looks = {},
      BP_OnTrucoLookingAtHandChanged = function(self, on) self.looks[#self.looks + 1] = on end,
      Mesh = mesh,
      GetFullName = function() return "BP_CapotePawn_C /Game/Maps/L_Bar.L_Bar:PersistentLevel.Pawn_" .. i end,
      PlayerState = obj({ GetPlayerName = function() return { ToString = function() return "Bot" .. i end } end }),
      K2_GetActorLocation = function() return vec(p.X, p.Y, p.Z) end,
      K2_GetActorRotation = function() return { Pitch = 0, Yaw = 0, Roll = 0 } end,
    })
    local ctl = (i == 1) and playerController() or obj({})
    ctl.Pawn = pawn
    controllers[i - 1] = ctl
    -- plaquinha do assento (acima da cabeça), com o VM do Rive
    local vm = M.viewModel({ Name = "Bot" .. i, partnerLabel = "PARCEIRO" })
    vm.bools.partner = (i == 3)
    tags[i] = obj({
      vm = vm, visible = true, world = nil, RelativeLocation = vec(0, 0, 40),
      GetOwner = function() return pawn end,
      GetUserWidgetObject = function() return obj({ Board = { RiveArtboard = { BoundViewModel = vm } } }) end,
      IsVisible = function(self) return self.visible end,
      SetVisibility = function(self, on) self.visible = on end,
      K2_SetWorldLocation = function(self, loc) self.world = { X = loc.X, Y = loc.Y, Z = loc.Z } end,
      K2_SetRelativeLocation = function(self, loc) self.RelativeLocation = loc; self.world = nil end,
    })
  end
  ue.all["CapoteRiveSeatTagComponent"] = tags
  local gm = obj({
    TrucoDeck = {
      TableCenter = anchor(vec(0, 0, 80), 0),
      StackAnchor = anchor(vec(12, -2, 80), 0),
      DiscardAnchor = anchor(vec(14, 4, 80), -30),
      ViraAnchor = anchor(vec(17, -2, 79.5), 0),
    },
    GetSeatCount = function() return 4 end,
    GetControllerForSeat = function(_, i) return controllers[i] end,
    GetWorld = function() return world end,
  })
  gm.pc = controllers[0]
  gm.tags = tags
  -- offline o seu controle (lugar 1) é o local, o único PlayerController
  controllers[0].IsLocalController = function() return true end
  ue.all["PlayerController"] = { controllers[0] }
  ue.first["CapoteTrucoGameMode"] = gm
  ue.first["World"] = world
  ue.first["TrucoTutorialSubsystem"] = obj({ IsGameplayFrozen = function() return true end })
  ue.first["BP_TutorialWidget_C"] = obj({})
  return gm
end

-- WidgetBlueprintLibrary falsa: anota cada modo de entrada pedido; Create devolve um widget de
-- objetivo do tutorial falso (TextBlock_105) e o guarda em wbl.created.
function M.widgetLibrary(ue)
  local wbl = obj({ modes = {}, created = {} })
  wbl.Create = function(self, _, cls, owner)
    local w = obj({ class = cls, owner = owner, text = nil, vis = nil, inViewport = false, removed = false })
    w.TextBlock_105 = obj({ SetText = function(_, t) w.text = t:ToString() end })
    w.AddToViewport = function(me, z) me.inViewport = true; me.z = z end
    w.RemoveFromParent = function(me) me.removed = true; me.inViewport = false end
    w.SetPositionInViewport = function(me, pos) me.pos = { X = pos.X, Y = pos.Y } end
    w.SetVisibility = function(me, v) me.vis = v end
    -- painel de manilhas (WBP_ManilhaPanel): título, as imagens das cartas e o show/hide
    w.SetDesiredSizeInViewport = function(me, size) me.size = { X = size.X, Y = size.Y } end
    w.TitleText = obj({ SetText = function(_, t) w.title = t:ToString() end })
    w.hideCount = 0
    w.ShowManilhas = function(me, tags, vira) me.shown = { tags = tags, vira = vira } end
    w.HideManilhas = function(me) me.hideCount = me.hideCount + 1 end
    -- relógio de vez (WBP_TurnTimer): o que foi mostrado, cada número e quantas vezes sumiu
    w.timer = { updates = {}, hidden = 0 }
    w.ShowTimer = function(me, secs, msg) me.timer.shown = secs; me.timer.label = msg:ToString() end
    w.UpdateTimer = function(me, secs) me.timer.updates[#me.timer.updates + 1] = secs end
    w.HideTimer = function(me) me.timer.hidden = me.timer.hidden + 1 end
    for _, n in ipairs({ "ViraImage", "ManilhaImage0", "ManilhaImage1", "ManilhaImage2", "ManilhaImage3" }) do
      w[n] = obj({ SetBrushFromMaterial = function(img, mid) img.mid = mid end })
    end
    self.created[#self.created + 1] = w
    return w
  end
  wbl.SetInputMode_GameAndUIEx = function(self) self.modes[#self.modes + 1] = "GameAndUI" end
  wbl.SetInputMode_GameOnly = function(self) self.modes[#self.modes + 1] = "GameOnly" end
  ue.static["/Script/UMG.Default__WidgetBlueprintLibrary"] = wbl
  return wbl
end

-- A sala na rede (Tarefa 6): um PlayerController por jogador, com PlayerState.PlayerId.
-- opts = { host = bool, me = id, guests = {id...} (no anfitrião), hostId = id (no convidado) }.
-- ue.net.sent anota { fn, to, text, type } de cada RPC; fromGuest/fromHost disparam os ganchos.
local function hookParam(v) return { get = function() return v end } end
local function fstring(s) return { ToString = function() return s end } end

function M.room(ue, opts)
  local net = { sent = {}, pcs = {} }
  ue.net = net
  local function newPc(id, isLocal)
    local ps = obj({ PlayerId = id })
    local pc = obj({ PlayerState = ps })
    pc.IsLocalController = function() return isLocal end
    pc.HasAuthority = function() return opts.host == true end
    pc.ClientMessage = function(_, text, ty)
      net.sent[#net.sent + 1] = { fn = "ClientMessage", to = tostring(id), text = text, type = ty:ToString() }
    end
    pc.ServerExecRPC = function(_, text)
      net.sent[#net.sent + 1] = { fn = "ServerExecRPC", text = text }
    end
    net.pcs[id] = pc
    return pc
  end
  local list = { newPc(opts.me, true) }
  if opts.host then
    for _, id in ipairs(opts.guests or {}) do list[#list + 1] = newPc(id, false) end
  end
  ue.all["PlayerController"] = list
  -- o lobby diz quem organiza (no convidado, o PlayerState do anfitrião existe sem o controle dele)
  local hostState = opts.host and list[1].PlayerState or obj({ PlayerId = opts.hostId })
  ue.first["CapoteLobbyGameState"] = obj({ LobbyHostPlayerState = hostState })
  ue.first["PlayerController"] = list[#list] -- de propósito: o primeiro achado não é o local
  net.playerState = function(id) return net.pcs[id] and net.pcs[id].PlayerState end
  -- O gancho do ServerExecRPC, com o controle de quem mandou (no convidado, é o próprio).
  net.fromGuest = function(id, text)
    local pc = net.pcs[id] or net.pcs[opts.me]
    local fn = ue.hooks["/Script/Engine.PlayerController:ServerExecRPC"]
    if fn then fn(hookParam(pc), hookParam(fstring(text))) end
  end
  -- O gancho do ClientMessage (texto, tipo, duração) no controle local.
  net.fromHost = function(text, ty)
    local fn = ue.hooks["/Script/Engine.PlayerController:ClientMessage"]
    if fn then fn(hookParam(net.pcs[opts.me]), hookParam(fstring(text)), hookParam(FName(ty)), hookParam(0)) end
  end
  return net
end

-- VM Rive completo (Tarefa 7): valores por nome (texto, número, bool, enum, imagem) e filhos.
local function rvm(values, children)
  local vm = obj({ v = values or {}, c = children or {} })
  vm.GetStringValue = function(self, n, o)
    local x = self.v[n]; if type(x) ~= "string" then return false end
    o.OutString = fstring(x); return true
  end
  vm.SetStringValue = function(self, n, x) self.v[n] = x end
  vm.GetNumberValue = function(self, n, o)
    local x = self.v[n]; if type(x) ~= "number" then return false end
    o.OutNumber = x; return true
  end
  vm.SetNumberValue = function(self, n, x) self.v[n] = x end
  vm.GetBoolValue = function(self, n, o) o.OutValue = self.v[n] == true; return true end
  vm.SetBoolValue = function(self, n, x) self.v[n] = x end
  vm.GetEnumValue = function(self, n, o)
    local x = self.v[n]; if x == nil then return false end
    o.EnumValue = fstring(x); return true
  end
  vm.SetEnumValue = function(self, n, x) self.v[n] = x end
  vm.SetImageValue = function(self, n, x) self.v[n] = x end
  vm.GetViewModelValue = function(self, n, o) o.OutViewModel = self.c[n]; return self.c[n] ~= nil end
  return vm
end
M.rvm = rvm

local function fakeArray(list)
  return {
    list = list,
    ForEach = function(self, fn) for i, v in ipairs(self.list) do fn(i, { get = function() return v end }) end end,
    GetArrayNum = function(self) return #self.list end,
  }
end

local MODES = { mTruco = "Game.Mode.Truco", mCapote = "Game.Mode.Capote", mSinuca = "Game.Mode.Pool" }

local function deepCopy(x)
  if type(x) ~= "table" then return x end
  local o = {}; for k, v in pairs(x) do if type(v) ~= "function" then o[k] = deepCopy(v) end end; return o
end

-- A sala do jogo (Tarefa 7), como vista na Tarefa 1. opts = os de M.room mais
-- names = { [id] = nome }, players (4), turnSeconds (30), spectators/seeCards (false), mode, spectatorIds.
-- ue.tick() roda o "jogo" (que reescreve textos quando algo muda) e avança o relógio 100 ms.
function M.roomScreen(ue, opts)
  local net = M.room(ue, opts)
  local names = opts.names or {}
  local lobby = {
    selectedMode = opts.mode or "Game.Mode.Truco", players = opts.players or 4, turnSeconds = opts.turnSeconds or 30,
    spectators = opts.spectators or false, seeCards = opts.seeCards or false, ready = {},
  }
  ue.lobby = lobby
  function lobby.set(v) for k, x in pairs(v) do lobby[k] = x end; lobby.dirty = true end

  local order = {}
  local bots = {}
  if opts.host then
    order[1] = opts.me; for _, g in ipairs(opts.guests or {}) do order[#order + 1] = g end
    -- bots do jogo: PlayerState com PlayerId negativo e bIsABot, sem PlayerController
    for _, b in ipairs(opts.bots or {}) do order[#order + 1] = b; bots[b] = true end
  else
    order[1] = opts.hostId; order[2] = opts.me; for _, g in ipairs(opts.others or {}) do order[#order + 1] = g end
  end
  local states, seated = {}, {}
  local spect = {}; for _, id in ipairs(opts.spectatorIds or {}) do spect[id] = true end
  for _, id in ipairs(order) do
    local ps = net.pcs[id] and net.pcs[id].PlayerState or obj({ PlayerId = id })
    ps.bIsABot = bots[id] == true
    ps.GetPlayerName = function() return fstring(names[id] or ("P" .. id)) end
    states[#states + 1] = ps
    if not spect[id] then seated[#seated + 1] = { PlayerState = ps, TeamIndex = 0, SlotIndex = #seated } end
  end
  net.playerState = function(id) for _, ps in ipairs(states) do if ps.PlayerId == id then return ps end end end

  local gs = ue.first["CapoteLobbyGameState"]
  gs.PlayerArray = fakeArray(states)
  gs.TrucoLobbySlots = fakeArray(seated)
  gs.IsLobbyPlayerReady = function(_, ps) return lobby.ready[ps.PlayerId] == true end
  gs.SetTrucoLobbyPlayerReady = function(_, ps, v) lobby.ready[ps.PlayerId] = v; lobby.dirty = true; return true end
  if opts.host then
    ue.first["CapoteLobbyGameMode"] = obj({
      ApplyHostGameModeSelection = function(_, tag) lobby.selectedMode = tag.TagName:ToString(); lobby.dirty = true end,
    })
  end
  local cfg = { PresetConfig = {}, LobbySettings = {} }
  ue.first["CapoteMatchConfigSubsystem"] = obj({ CurrentConfig = cfg })

  local function row(label) return rvm({ Label = label, Value = "", Hidden = 0 }, { sel = rvm({ Value = "", nextClicks = 0, prevClicks = 0 }), tog = rvm({ On = false }) }) end
  local rows = {
    r0 = row("Variantes"), r1 = row("Modo torneio"), R2 = row("Baralho Limpo"), r3 = row("Permitir espectadores"),
    r4 = row("Espectadores podem ver cartas"), r5 = row("Máximo de jogadores"), r6 = row("Tempo limite para jogar"),
    r7 = row("Tempo limite de resposta do Truco"), r8 = row("Modo torneio"),
  }
  rows.r8.v.Hidden = 1
  rows.r3.c.tog.v.On = lobby.spectators; rows.r4.c.tog.v.On = lobby.seeCards
  local function tile(name, state) return rvm({ Name = name, line = "", State = state, artHidden = 1, clicks = 0 }) end
  local tiles = { mTruco = tile("TRUCO", "idle"), mCapote = tile("CAPOTE", "idle"), mSinuca = tile("SINUCA", "idle"),
                  mBetejack = tile("21 DA BETE", "locked"), mDomino = tile("DOMINÓ", "locked") }
  tiles.mDomino.v.artHidden = 0
  local rulesChildren = {}; for k, v in pairs(rows) do rulesChildren[k] = v end; for k, v in pairs(tiles) do rulesChildren[k] = v end
  local rulesVm = rvm({ dominoHidden = 1, tipText = "dica do Truco", footnote = "Trocar a variante tira o pronto" }, rulesChildren)
  local lrow = function(label) return rvm({ Label = label, Value = "", Hidden = 0 }) end
  local summary = { l0 = lrow("Variantes"), l1 = lrow("Modo torneio"), l2 = lrow("Baralho Limpo"),
                    l3 = lrow("Permitir espectadores"), l4 = lrow("Espectadores podem ver cartas"), l5 = lrow("Máximo de jogadores") }
  local slots = {}
  for i = 0, 5 do slots["s" .. i] = rvm({ Name = "", Hidden = 1 }, { StatusTag = rvm({ Status = "" }) }) end
  local roomChildren = { Lineup = rvm({}, slots), Start = rvm({ Disabled = true, badge = "" }) }
  for k, v in pairs(summary) do roomChildren[k] = v end
  local roomVm = rvm({ modeTitle = "", modeDetail = "", Status = "" }, roomChildren)
  ue.first["CapoteRiveRoom"] = obj({ VM = roomVm, RulesVM = rulesVm })
  ue.first["CapoteRiveFrontend"] = nil

  local seen = { r5n = 0, r5p = 0, r6n = 0, r6p = 0, clicks = {} }
  for k in pairs(tiles) do seen.clicks[k] = 0 end
  local PLAYERS, TURNS = { 2, 4, 6 }, { 15, 30, 45, 60 }
  local function step(list, value, d)
    local i = 1; for j, v in ipairs(list) do if v == value then i = j end end
    return list[math.max(1, math.min(#list, i + d))]
  end
  local function yes(b) return b and "Sim" or "Não" end
  lobby.dirty = true

  -- O "jogo": reage aos contadores e botões e, quando algo mudou, reescreve os textos dele.
  function ue.renderRoom()
    if not ue.first["CapoteLobbyGameState"] then return end
    local s5, s6 = rows.r5.c.sel, rows.r6.c.sel
    local function delta(sel, key, field)
      local d = sel.v[field] - seen[key]; seen[key] = sel.v[field]; return d
    end
    local dp = delta(s5, "r5n", "nextClicks") - delta(s5, "r5p", "prevClicks")
    if dp ~= 0 then lobby.players = step(PLAYERS, lobby.players, dp); lobby.dirty = true end
    local dt = delta(s6, "r6n", "nextClicks") - delta(s6, "r6p", "prevClicks")
    if dt ~= 0 then lobby.turnSeconds = step(TURNS, lobby.turnSeconds, dt); lobby.dirty = true end
    if rows.r3.c.tog.v.On ~= lobby.spectators then lobby.spectators = rows.r3.c.tog.v.On; lobby.dirty = true end
    if rows.r4.c.tog.v.On ~= lobby.seeCards then lobby.seeCards = rows.r4.c.tog.v.On; lobby.dirty = true end
    for k, t in pairs(tiles) do
      if t.v.clicks ~= seen.clicks[k] then
        seen.clicks[k] = t.v.clicks
        if MODES[k] and opts.host and MODES[k] ~= lobby.selectedMode then lobby.selectedMode = MODES[k]; lobby.dirty = true end
      end
    end
    gs.SelectedGameModeTag = { TagName = FName(lobby.selectedMode) }
    cfg.PlayerCount = lobby.players; cfg.PresetConfig.SecondsToPlay = lobby.turnSeconds + 0.0
    cfg.LobbySettings.bAllowSpectators = lobby.spectators
    local allReady = true
    for _, ps in ipairs(states) do if not lobby.ready[ps.PlayerId] then allReady = false end end
    roomVm.c.Start.v.Disabled = not allReady
    if not lobby.dirty then return end
    lobby.dirty = false
    for k, t in pairs(tiles) do if MODES[k] then t.v.State = (MODES[k] == lobby.selectedMode) and "current" or "idle" end end
    roomVm.v.modeTitle = "TRUCO PAULISTA"
    roomVm.v.modeDetail = (lobby.players // 2) .. " x " .. (lobby.players // 2)
    rows.r0.c.sel.v.Value = "Truco Paulista"; summary.l0.v.Value = "Truco Paulista"
    s5.v.Value = tostring(lobby.players); summary.l5.v.Value = tostring(lobby.players)
    s6.v.Value = tostring(lobby.turnSeconds)
    rows.r3.c.tog.v.On = lobby.spectators; summary.l3.v.Value = yes(lobby.spectators)
    rows.r4.c.tog.v.On = lobby.seeCards; summary.l4.v.Value = yes(lobby.seeCards)
    for i, ps in ipairs(states) do
      local sl = slots["s" .. (i - 1)]
      sl.v.Name = ps:GetPlayerName():ToString(); sl.v.Hidden = 0
      sl.c.StatusTag.v.Status = lobby.ready[ps.PlayerId] and "PRONTO" or "NÃO PRONTO"
    end
  end

  function ue.tick() ue.renderRoom(); M.advance(ue, 0.1) end
  local P, wire, text64 = nil, require("cacheta.net.wire"), require("cacheta.net.text64")
  local function asText(msg)
    P = P or require("cacheta.ue.gamerefs").net.prefix
    return P .. text64.encode(wire.encode(msg))
  end
  function ue.pickMode(name)
    local k = ({ Cacheta = "mDomino", Truco = "mTruco", Capote = "mCapote", Sinuca = "mSinuca" })[name]
    tiles[k].v.clicks = tiles[k].v.clicks + 1
    ue.tick()
  end
  function ue.leaveRoom()
    ue.first["CapoteLobbyGameState"] = nil; ue.first["CapoteLobbyGameMode"] = nil
    ue.first["CapoteRiveFrontend"] = obj({})
    ue.tick()
  end
  function ue.setReady(id, v) lobby.ready[id] = v; lobby.dirty = true end
  function ue.hello(id, msg) net.fromGuest(id, asText(msg)) end
  function ue.deliver(_, msg) net.fromHost(asText(msg), "Cacheta") end
  function ue.lastSent(id)
    for i = #net.sent, 1, -1 do
      local x = net.sent[i]
      if x.to == tostring(id) or (x.to == nil and not opts.host) then
        P = P or require("cacheta.ue.gamerefs").net.prefix
        return wire.decode(text64.decode(x.text:sub(#P + 1)))
      end
    end
    return nil
  end
  local function rowOf(id) return rows[require("cacheta.ue.gamerefs").room.picker.rows[id]] end
  ue.panel = {
    visible = function(id) return rowOf(id).v.Hidden ~= 1 end,
    label = function(id) return rowOf(id).v.Label end,
    value = function(id) return rowOf(id).c.sel.v.Value end,
    snapshot = function() return { rules = deepCopy(rulesVm), room = deepCopy(roomVm) } end,
  }
  ue.rows, ue.tiles, ue.summary, ue.roomVm, ue.rulesVm = rows, tiles, summary, roomVm, rulesVm
  function ue.roomName() return roomVm.v.modeTitle end
  function ue.rosterMark(id)
    local nm = names[id] or ("P" .. id)
    for i = 0, 5 do
      local sl = slots["s" .. i]
      if sl.v.Name == nm then
        local st = sl.c.StatusTag.v.Status
        if st == "PRONTO" or st == "NÃO PRONTO" then return nil end
        return st
      end
    end
    return nil
  end
  function ue.startBlocked() ue.renderRoom(); return roomVm.c.Start.v.Disabled end
  function ue.noticeShown(text) return roomVm.v.Status == text end
  function ue.panelShowsCacheta()
    return rulesVm.v.dominoHidden == 0 and tiles.mDomino.v.State == "current" and roomVm.v.modeTitle == "CACHETA"
  end
  ue.renderRoom()
  return ue
end

-- TArray de FString do jogo: ForEach, Empty e arr[i] = x (com i = n + 1, aumenta).
local function stringArray(list)
  local a = { list = list }
  a.ForEach = function(self, fn) for i, v in ipairs(self.list) do fn(i, { get = function() return fstring(v) end }) end end
  a.Empty = function(self) self.list = {} end
  return setmetatable(a, { __newindex = function(self, i, v)
    if type(i) == "number" then
      assert(i >= 1 and i <= #self.list + 1, "TArray: índice fora")
      self.list[i] = v
    else rawset(self, i, v) end
  end })
end

local FORM_MODES = { { name = "Truco", tag = "Game.Mode.Truco" }, { name = "Capote", tag = "Game.Mode.Capote" },
                     { name = "Sinuca", tag = "Game.Mode.Pool" } }
local FORM_VARIANTS = { "Truco Paulista", "Truco Mineiro", "Truco Gaudério" }

-- O formulário do CRIAR BAR (SALAS, aba 1), como medido em 13/12. opts = { mode = tag ("Game.Mode.Truco"),
-- players = 4, channels = { "dev", "beta", "live" } }. ue.tick() roda o "jogo" (abre e fecha a lista,
-- aplica escolhas e reescreve os textos quando algo muda) e avança 100 ms.
-- ue.form: open(drop), pick(slot), click(path), create(), tab(n), screen(visivel), away(), back().
function M.roomForm(ue, opts)
  opts = opts or {}
  local form = { mode = opts.mode or "Game.Mode.Truco", players = opts.players or 4, variant = 1, dirty = true }
  ue.form = form
  local settings = obj({ EnabledChannels = stringArray(opts.channels or { "dev", "beta", "live" }) })
  ue.static["/Script/Capote.Default__CapoteRoomServiceSettings"] = settings
  ue.static["/Script/Capote.Default__CapoteRoomServiceLibrary"] = obj({
    IsDedicatedRoomCreationAvailable = function() return #settings.EnabledChannels.list > 0 end,
  })
  function form.channels() return table.concat(settings.EnabledChannels.list, ",") end

  local function drop(label, value) return rvm({ Label = label, Value = value, Open = false, clicks = 0 }) end
  local options = {}
  for i = 0, 7 do options["o" .. i] = rvm({ Label = "", Hidden = 1, Selected = false }) end
  local list = rvm({ Open = false, pickedSlot = -1, pickClicks = 0 }, options)
  local function row(label) return rvm({ Label = label, Value = "", Hidden = 0 }, { sel = rvm({ Value = "", nextClicks = 0, prevClicks = 0 }), tog = rvm({ On = false }) }) end
  local TRUCO_ROWS = { "Modo torneio", "Baralho Limpo", "Permitir espectadores", "Espectadores podem ver cartas",
                       "Máximo de jogadores", "Tempo limite para jogar", "Tempo limite de resposta do Truco" }
  local children = {
    cModeDrop = drop("Modo de Jogo", ""), cVariantDrop = drop("Variantes", ""), cList = list,
    Preview = rvm({ Mode = "", Variant = "", Name = "Seu bar" }), Create = rvm({ clicks = 0 }),
  }
  for i = 0, 8 do children["s" .. i] = row("") end
  local vm = rvm({ TabIndex = 1 }, children)
  form.vm = vm
  local visible = true
  local addr = 1
  local function frontend()
    local mine = addr
    return obj({
      RoomsVM = vm,
      Rooms = obj({ IsVisible = function() return visible end }),
      GetAddress = function() return mine end,
      ValidationState = function()
        return fstring('{\r\n\t"screen": 4,\r\n\t"rooms_tab": ' .. vm.v.TabIndex .. ',\r\n\t"rooms_form_mode": "' .. form.mode .. '"\r\n}')
      end,
    })
  end
  ue.first["CapoteRiveFrontend"] = frontend()

  local seen = { mode = 0, variant = 0, pick = 0, next = 0, prev = 0, create = 0 }
  local function close()
    children.cModeDrop.v.Open = false; children.cVariantDrop.v.Open = false; list.v.Open = false
    for i = 0, 7 do options["o" .. i].v.Hidden = 1 end
  end
  local function fill(labels, selected)
    for i = 0, 7 do
      local o = options["o" .. i].v
      o.Label = labels[i + 1] or ""; o.Hidden = labels[i + 1] and 0 or 1; o.Selected = (i + 1 == selected)
    end
    list.v.Open = true
  end
  local function modeIndex() for i, m in ipairs(FORM_MODES) do if m.tag == form.mode then return i end end end
  local function yes(b) return b and "Sim" or "Não" end

  function ue.renderForm()
    if not ue.first["CapoteRiveFrontend"] then return end
    local md, vd = children.cModeDrop.v, children.cVariantDrop.v
    if md.clicks ~= seen.mode then
      seen.mode = md.clicks
      if md.Open then close() else
        close(); md.Open = true
        local labels = {}; for i, m in ipairs(FORM_MODES) do labels[i] = m.name end
        fill(labels, modeIndex())
      end
    end
    if vd.clicks ~= seen.variant then
      seen.variant = vd.clicks
      if vd.Open then close() else close(); vd.Open = true; fill(FORM_VARIANTS, form.variant) end
    end
    if list.v.pickClicks ~= seen.pick then
      seen.pick = list.v.pickClicks
      local slot = list.v.pickedSlot + 1
      if md.Open and FORM_MODES[slot] then
        if FORM_MODES[slot].tag ~= form.mode then form.mode = FORM_MODES[slot].tag; form.dirty = true end
      elseif vd.Open and FORM_VARIANTS[slot] then
        form.variant = slot; form.dirty = true
      end
      close() -- o jogo fecha a lista em qualquer escolha, até nas escondidas
    end
    local s4 = children.s4.c.sel.v
    local dp = (s4.nextClicks - seen.next) - (s4.prevClicks - seen.prev)
    seen.next, seen.prev = s4.nextClicks, s4.prevClicks
    if dp ~= 0 then
      local P = { 2, 4, 6 }; local i = 2; for j, v in ipairs(P) do if v == form.players then i = j end end
      form.players = P[math.max(1, math.min(3, i + dp))]; form.dirty = true
    end
    local cr = children.Create.v.clicks
    if cr ~= seen.create then
      seen.create = cr
      ue.created = { mode = form.mode, dedicated = ue.static["/Script/Capote.Default__CapoteRoomServiceLibrary"]:IsDedicatedRoomCreationAvailable({}) }
    end
    if not form.dirty then return end
    form.dirty = false
    local m = FORM_MODES[modeIndex()]
    md.Value = m.name
    local truco = form.mode == "Game.Mode.Truco"
    vd.Value = truco and FORM_VARIANTS[form.variant] or (m.name .. " Clássico")
    children.Preview.v.Mode = m.name:upper()
    children.Preview.v.Variant = truco and ((FORM_VARIANTS[form.variant]:gsub("Truco ", "")) .. " · " .. (form.players // 2) .. " x " .. (form.players // 2)) or "Clássico"
    for i = 0, 8 do
      local r = children["s" .. i]
      if truco then
        r.v.Label = TRUCO_ROWS[i + 1] or "Modo torneio"; r.v.Hidden = TRUCO_ROWS[i + 1] and 0 or 1
      else
        r.v.Label = m.name .. " " .. i; r.v.Hidden = i < 3 and 0 or 1
      end
    end
    children.s4.c.sel.v.Value = tostring(form.players)
    children.s2.c.sel.v.Value = yes(false)
  end

  function ue.tick() ue.renderForm(); M.advance(ue, 0.1) end
  function form.open(name) local d = children[name].v; d.clicks = d.clicks + 1; ue.tick() end
  function form.pick(slot) list.v.pickedSlot = slot; list.v.pickClicks = list.v.pickClicks + 1; ue.tick() end
  function form.create() children.Create.v.clicks = children.Create.v.clicks + 1; ue.tick() end
  function form.tab(n) vm.v.TabIndex = n; ue.tick() end
  function form.screen(on) visible = on; ue.tick() end
  -- a viagem para a sala: a tela do menu some
  function form.away() ue.first["CapoteRiveFrontend"] = nil; ue.tick() end
  -- a volta ao menu: uma tela nova (o rascunho do jogo continua)
  function form.back() addr = addr + 1; ue.first["CapoteRiveFrontend"] = frontend(); form.dirty = true; ue.tick() end
  function form.option(i) return options["o" .. i].v end
  function form.row(id) return children[id] end
  form.c = children
  ue.renderForm()
  return ue
end

-- A mesa de uma partida do Truco numa sala (Tarefa 8). opts = { players = 4 | 2, mine = lugar (1..n) | nil,
-- spectators = { PlayerId }, phase = 0 }. Lugar g = o g-ésimo da vez (GetControllerForSeat(g - 1)).
-- O lugar 1 é o anfitrião (PlayerId 1); humanos têm PlayerId 1, 2, ...; bots, -1000, -999, ...
-- opts.humans = quantos lugares são de gente (padrão: só o anfitrião e "mine").
function M.trucoMatch(ue, opts)
  local n = opts.players or 4
  local spots4 = { vec(-100, 0, 0), vec(0, -100, 0), vec(100, 0, 0), vec(0, 100, 0) }
  local spots = n == 2 and { vec(-100, 0, 0), vec(100, 0, 0) } or spots4
  local humans = { [1] = true }
  if opts.mine then humans[opts.mine] = true end
  for g = 1, (opts.humans or 0) do humans[g] = true end
  local states, controllers, pawns = {}, {}, {}
  local nextBot = -1000
  for g, p in ipairs(spots) do
    local id
    if humans[g] then id = g else id = nextBot; nextBot = nextBot + 1 end
    local ps = obj({ PlayerId = id, SeatIndex = g - 1, bIsABot = not humans[g] })
    ps.GetPlayerName = function() return fstring((humans[g] and "Gente" or "Bot") .. g) end
    local mesh = obj({ GetSocketLocation = function() return vec(p.X, p.Y, p.Z + 150) end })
    local pawn = obj({
      looks = {}, Mesh = mesh, PlayerState = ps, spot = p,
      BP_OnTrucoLookingAtHandChanged = function(self, on) self.looks[#self.looks + 1] = on end,
      GetFullName = function() return "BP_TrucoCharacter_C /Game/Maps/L_Bar.L_Bar:PersistentLevel.Pawn_" .. g end,
      K2_GetActorLocation = function() return vec(p.X, p.Y, p.Z) end,
      K2_GetActorRotation = function() return { Pitch = 0, Yaw = 0, Roll = 0 } end,
    })
    ps.PawnPrivate = pawn
    local ctl = (g == opts.mine) and playerController() or obj({})
    ctl.Pawn, ctl.PlayerState = pawn, ps
    ctl.IsLocalController = function() return g == opts.mine end
    states[#states + 1] = ps
    controllers[g - 1] = ctl
    pawns[g] = pawn
  end
  local watchers = {}
  for _, id in ipairs(opts.spectators or {}) do
    local ps = obj({ PlayerId = id, SeatIndex = 0, bIsABot = false })
    ps.GetPlayerName = function() return fstring("Olho" .. id) end
    states[#states + 1] = ps
    watchers[#watchers + 1] = ps
  end
  local localPc = opts.mine and controllers[opts.mine - 1] or playerController()
  if not opts.mine then localPc.IsLocalController = function() return true end end
  ue.all["PlayerController"] = { localPc }
  ue.first["PlayerController"] = localPc
  ue.localPc = localPc

  local deck = obj({
    TableCenter = anchor(vec(0, 0, 80), 0),
    StackAnchor = anchor(vec(12, -2, 80), 0),
    DiscardAnchor = anchor(vec(14, 4, 80), -30),
    ViraAnchor = anchor(vec(17, -2, 79.5), 0),
  })
  local seatStates = {}
  for g = 1, n do seatStates[g] = { SeatIndex = g - 1, TeamIndex = (g - 1) % 2 } end
  local gm = obj({
    TrucoDeck = deck, bAutoStartFirstHand = true, bAutoAdvanceHands = true, bEnableTurnTimerForHumans = true,
    SeatStates = fakeArray(seatStates), ended = {},
    EndMatch = function(self, team) self.ended[#self.ended + 1] = team end,
    GetSeatCount = function() return n end,
    GetControllerForSeat = function(_, i) return controllers[i] end,
    GetAddress = function() return 7001 end,
  })
  local world = obj({
    SpawnActor = function(_, cls, loc, rot)
      local a = obj({ class = cls, loc = loc, rot = rot })
      a.K2_DestroyActor = function(self) self.valid = false end
      return a
    end,
  })
  local gs = obj({ CurrentPhase = opts.phase or 0, PlayerArray = fakeArray(states), GetAddress = function() return 7002 end,
                   GetWorld = function() return world end })
  ue.first["CapoteTrucoGameMode"] = gm
  ue.first["CapoteTrucoGameState"] = gs
  ue.first["CapoteTrucoDeck"] = deck
  ue.gm, ue.gs, ue.deck, ue.pawns = gm, gs, deck, pawns
  ue.clock = { advance = function(seconds) M.advance(ue, seconds) end }
  function ue.tick() M.advance(ue, 0.05) end
  function ue.isFrozen()
    return gm.bAutoStartFirstHand == false and gm.bAutoAdvanceHands == false and gm.bEnableTurnTimerForHumans == false
  end
  function ue.pawnFacing(pawn)
    for _, other in pairs(pawns) do
      if other.spot.X == -pawn.spot.X and other.spot.Y == -pawn.spot.Y then return other end
    end
  end
  function ue.dropPlayer(g) pawns[g].PlayerState.valid = false end
  function ue.dropSpectator(id)
    for _, ps in ipairs(watchers) do if ps.PlayerId == id then ps.valid = false end end
  end
  function ue.tableGone()
    gs.valid, gm.valid = false, false
    ue.first["CapoteTrucoGameState"], ue.first["CapoteTrucoGameMode"] = nil, nil
  end
  function ue.spectatorCameraLoc()
    local cam = require("cacheta.ue.gamerefs").online.spectatorCamera
    local head = pawns[1].spot
    local len = math.sqrt(head.X * head.X + head.Y * head.Y)
    return { X = head.X / len * cam.back, Y = head.Y / len * cam.back, Z = 80 + cam.lift }
  end
  return ue
end

return M
