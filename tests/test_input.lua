local t = require("t"); local fakeue = require("fakeue"); local controls = require("cacheta.controls")

local function inMatch()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local wbl = fakeue.widgetLibrary(ue)
  local input = require("cacheta.ue.input")
  local c = controls.new({})
  local paused = false
  input.install(c)
  input.setBlocked(function() return paused end)
  c:setActive(true)
  input.setCursor(true)
  return ue, input, wbl, c, function(v) paused = v end
end

local function tapKey(ue, pc, k)
  pc.down[k] = true; fakeue.advance(ue, 0.1)
  pc.down[k] = nil; fakeue.advance(ue, 0.1)
end

-- Online você pode estar em qualquer lugar (no jogo o anfitrião ficou no 2º e o 1º era um bot, que não tem
-- teclado): as teclas e o "olhar a mão" vêm do seu controle. No convidado nem há game mode.
local function onlineMatch(dropGameMode)
  local ue = fakeue.new()
  fakeue.trucoMatch(ue, { mine = 2 })
  if dropGameMode then ue.first["CapoteTrucoGameMode"] = nil end
  fakeue.widgetLibrary(ue)
  local input = require("cacheta.ue.input")
  local c = controls.new({})
  input.install(c)
  input.setBlocked(function() return false end)
  c:setActive(true)
  input.setCursor(true)
  return ue
end

t.test("online_the_keys_come_from_your_own_controller_in_any_seat", function()
  local ue = onlineMatch(false)
  tapKey(ue, ue.localPc, "SpaceBar")
  t.eq(ue.localPc.Pawn.looks, { true })
  t.eq(ue.pawns[1].looks, {})
end)

t.test("a_guest_without_the_game_mode_still_reads_its_keys", function()
  local ue = onlineMatch(true)
  tapKey(ue, ue.localPc, "SpaceBar")
  t.eq(ue.localPc.Pawn.looks, { true })
end)

-- Como no Truco: o Espaço só levanta a mão; o mouse continua girando a câmera (pedido do usuário).
t.test("space_raises_the_hand_and_the_camera_stays_free", function()
  local ue, _, wbl = inMatch()
  local pc = FindFirstOf("CapoteTrucoGameMode").pc
  t.eq(wbl.modes, { "GameOnly" }); t.eq(pc.bShowMouseCursor, false)
  tapKey(ue, pc, "SpaceBar")
  t.eq(pc.Pawn.looks, { true })
  t.eq(pc.bShowMouseCursor, false); t.eq(pc.ignoreLook, 0); t.eq(wbl.modes, { "GameOnly" })
  tapKey(ue, pc, "SpaceBar")
  t.eq(pc.Pawn.looks, { true, false })
end)

-- Segurar Alt mostra o cursor e para a câmera (para clicar e arrastar cartas); soltar devolve.
t.test("alt_shows_the_cursor_and_holds_the_camera_until_released", function()
  local ue, _, wbl = inMatch()
  local pc = FindFirstOf("CapoteTrucoGameMode").pc
  pc.down.LeftAlt = true; fakeue.advance(ue, 0.1)
  t.eq(pc.bShowMouseCursor, true); t.eq(pc.ignoreLook, 1)
  fakeue.advance(ue, 0.3)
  t.eq(wbl.modes, { "GameOnly", "GameAndUI" }) -- uma vez, não a cada quadro
  pc.down.LeftAlt = nil; fakeue.advance(ue, 0.1)
  t.eq(pc.bShowMouseCursor, false); t.eq(pc.ignoreLook, 0)
  t.eq(wbl.modes, { "GameOnly", "GameAndUI", "GameOnly" })
end)

t.test("space_after_pause_still_toggles_look", function()
  local ue, _, wbl, _, setPaused = inMatch()
  local pc = FindFirstOf("CapoteTrucoGameMode").pc
  setPaused(true)
  tapKey(ue, pc, "SpaceBar")
  t.eq(pc.Pawn.looks, {})
  setPaused(false); fakeue.advance(ue, 0.2)
  tapKey(ue, pc, "SpaceBar")
  t.eq(pc.Pawn.looks, { true })
end)

t.test("input_mode_comes_back_after_pause_closes", function()
  local ue, _, wbl, _, setPaused = inMatch()
  local pc = FindFirstOf("CapoteTrucoGameMode").pc
  pc.down.LeftAlt = true; fakeue.advance(ue, 0.1)
  setPaused(true); fakeue.advance(ue, 0.5)
  setPaused(false); fakeue.advance(ue, 0.5)
  -- o menu de pausa pode deixar o modo Game ao fechar: a partida pede o modo de novo, uma vez
  t.eq(wbl.modes, { "GameOnly", "GameAndUI", "GameAndUI" })
end)

t.test("pause_closing_outside_a_match_leaves_input_mode_alone", function()
  local ue, input, wbl, c, setPaused = inMatch()
  c:setActive(false)
  input.setCursor(false)
  setPaused(true); fakeue.advance(ue, 0.5)
  setPaused(false); fakeue.advance(ue, 0.5)
  t.eq(wbl.modes, { "GameOnly", "GameOnly" })
end)

t.test("stopping_the_match_lowers_the_hand", function()
  local ue, input = inMatch()
  local pc = FindFirstOf("CapoteTrucoGameMode").pc
  tapKey(ue, pc, "SpaceBar")
  require("cacheta.ue.look").reset()
  input.setCursor(false)
  t.eq(pc.Pawn.looks, { true, false }); t.eq(pc.bShowMouseCursor, false)
end)

t.test("camera_holds_still_only_while_alt_is_held", function()
  -- com o cursor na tela, apertar o botão para arrastar uma carta não pode girar a câmera
  local ue, input, _, _, setPaused = inMatch()
  local pc = FindFirstOf("CapoteTrucoGameMode").pc
  tapKey(ue, pc, "SpaceBar")
  t.eq(pc.ignoreLook, 0)
  pc.down.LeftAlt = true; fakeue.advance(ue, 0.1)
  t.eq(pc.ignoreLook, 1)
  setPaused(true); fakeue.advance(ue, 0.5)
  setPaused(false); fakeue.advance(ue, 0.5)
  t.eq(pc.ignoreLook, 1) -- reaplicar o modo depois da pausa não empilha
  pc.down.LeftAlt = nil; fakeue.advance(ue, 0.1)
  t.eq(pc.ignoreLook, 0)
  pc.down.LeftAlt = true; fakeue.advance(ue, 0.1)
  input.setCursor(false)
  t.eq(pc.ignoreLook, 0) -- o fim da partida devolve o olhar
end)

-- Teclado e mouse falsos no PlayerController; um controle falso anota o que a entrada pede.
local function rigged()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  fakeue.widgetLibrary(ue)
  local input = require("cacheta.ue.input")
  local calls = {}
  local function name(t) return t == nil and "nil" or (t.card and t.card.id or t.pile) end
  local c = {
    active = true,
    press = function(_, a) calls[#calls + 1] = a end,
    click = function(_, t) calls[#calls + 1] = "click:" .. name(t) end,
    drag = function(_, a, b) calls[#calls + 1] = "drag:" .. name(a) .. ">" .. name(b) end,
    key = function(_, k) calls[#calls + 1] = "key:" .. k end,
  }
  local down, mouse = {}, { X = 0 }
  gm.pc.IsInputKeyDown = function(_, k) return down[k.KeyName.name] == true end
  gm.pc.GetMousePosition = function(_, m) m.LocationX, m.LocationY = mouse.X, 0; return true end
  input.install(c)
  input.setCursor(true)
  input.targetAt = function(x) return x > 0 and { kind = "card", card = { id = x } } or nil end
  local function tap(...)
    for _, k in ipairs({ ... }) do down[k] = true end
    fakeue.advance(ue, 0.1)
    for _, k in ipairs({ ... }) do down[k] = nil end
    fakeue.advance(ue, 0.1)
  end
  return ue, calls, down, mouse, tap
end

t.test("game_keys_press_actions_and_shift_moves", function()
  local _, calls, _, _, tap = rigged()
  tap("A"); tap("D"); tap("E"); tap("B"); tap("Left"); tap("Right")
  tap("LeftShift", "A"); tap("LeftShift", "D")
  t.eq(calls, { "left", "right", "confirm", "bater", "left", "right", "moveLeft", "moveRight" })
end)

t.test("f10_is_not_read_by_the_mod", function()
  local _, calls, _, _, tap = rigged()
  tap("F10")
  t.eq(calls, {})
end)

t.test("mouse_release_on_other_card_drags_else_clicks", function()
  local ue, calls, down, mouse = rigged()
  down.LeftAlt = true; fakeue.advance(ue, 0.1) -- o cursor só com Alt
  mouse.X = 1; down.LeftMouseButton = true; fakeue.advance(ue, 0.1)
  mouse.X = 3; down.LeftMouseButton = nil; fakeue.advance(ue, 0.1)
  mouse.X = 2; down.LeftMouseButton = true; fakeue.advance(ue, 0.1)
  down.LeftMouseButton = nil; fakeue.advance(ue, 0.1)
  mouse.X = 0; down.LeftMouseButton = true; fakeue.advance(ue, 0.1)
  down.LeftMouseButton = nil; fakeue.advance(ue, 0.1)
  t.eq(calls, { "drag:1>3", "click:2", "click:nil" })
end)

-- Sem Alt o mouse gira a câmera e o clique esquerdo confirma, como o E.
t.test("left_click_without_cursor_confirms", function()
  local _, calls, _, _, tap = rigged()
  tap("LeftMouseButton")
  t.eq(calls, { "confirm" })
end)

t.test("right_alt_also_shows_the_cursor", function()
  local ue, calls, down, mouse = rigged()
  down.RightAlt = true; fakeue.advance(ue, 0.1)
  mouse.X = 2; down.LeftMouseButton = true; fakeue.advance(ue, 0.1)
  down.LeftMouseButton = nil; fakeue.advance(ue, 0.1)
  t.eq(calls, { "click:2" })
end)
