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
    every = function(fn) return s:every(fn) end,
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

return M
