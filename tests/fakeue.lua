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

-- ViewModel de Rive falso: strings[nome] com Get/SetStringValue; children[nome] com GetViewModelValue.
function M.viewModel(strings, children)
  local vm = obj({ strings = strings or {}, children = children or {} })
  vm.GetStringValue = function(self, n, out)
    local v = self.strings[n]
    if v == nil then return false end
    out.OutString = { ToString = function() return v end }
    return true
  end
  vm.SetStringValue = function(self, n, v) self.strings[n] = v end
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
  local controllers = {}
  for i, p in ipairs(spots) do
    local mesh = obj({ GetSocketLocation = function() return vec(p.X, p.Y, p.Z + 150) end })
    local pawn = obj({
      looks = {},
      BP_OnTrucoLookingAtHandChanged = function(self, on) self.looks[#self.looks + 1] = on end,
      Mesh = mesh,
      PlayerState = obj({ GetPlayerName = function() return { ToString = function() return "Bot" .. i end } end }),
      K2_GetActorLocation = function() return vec(p.X, p.Y, p.Z) end,
      K2_GetActorRotation = function() return { Pitch = 0, Yaw = 0, Roll = 0 } end,
    })
    local ctl = (i == 1) and playerController() or obj({})
    ctl.Pawn = pawn
    controllers[i - 1] = ctl
  end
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
  ue.first["CapoteTrucoGameMode"] = gm
  ue.first["World"] = world
  ue.first["TrucoTutorialSubsystem"] = obj({ IsGameplayFrozen = function() return true end })
  ue.first["BP_TutorialWidget_C"] = obj({})
  return gm
end

-- WidgetBlueprintLibrary falsa: anota cada modo de entrada pedido.
function M.widgetLibrary(ue)
  local wbl = obj({ modes = {} })
  wbl.SetInputMode_GameAndUIEx = function(self) self.modes[#self.modes + 1] = "GameAndUI" end
  wbl.SetInputMode_GameOnly = function(self) self.modes[#self.modes + 1] = "GameOnly" end
  ue.static["/Script/UMG.Default__WidgetBlueprintLibrary"] = wbl
  return wbl
end

return M
