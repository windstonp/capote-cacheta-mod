local t = require("t"); local fakeue = require("fakeue")

-- Leva o host falso até a mesa pronta.
local function seated()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local ready
  host.enter(function(tbl) ready = tbl end)
  fakeue.advance(ue, 3)
  t.ok(ready, "a mesa ficou pronta")
  return ue, host, gm
end

t.test("table_reloaded_in_same_map_is_not_our_table", function()
  local ue, host, gm = seated()
  t.eq(host.isAtTable(), true)
  -- a mesa recarrega no mesmo mapa (reiniciar pelo menu de pausa): o game mode antigo some
  gm.valid = false
  fakeue.trucoTable(ue)
  t.eq(host.isAtTable(), false)
end)

t.test("table_check_does_not_trust_first_world_found", function()
  local ue, host = seated()
  -- FindFirstOf("World") pode achar outro mundo (ex.: o de transição) com a mesa ainda de pé
  ue.first["World"] = fakeue.obj({ GetFullName = function() return "World /Temp/Untitled_1.Untitled_1" end })
  t.eq(host.isAtTable(), true)
end)

t.test("piles_sit_on_the_deck_anchors_and_every_seat_has_a_mesh", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local tbl
  host.enter(function(x) tbl = x end)
  fakeue.advance(ue, 3)
  t.eq(tbl.monte, { loc = { X = 12, Y = -2, Z = 80 }, rot = { Pitch = 0, Yaw = 0, Roll = 0 } })
  -- o lixo fica ao lado do monte, do lado oposto ao da vira (a DiscardAnchor fica atrás do monte e
  -- o esconde de quem joga), com o giro da DiscardAnchor
  t.eq(tbl.lixo, { loc = { X = 3.5, Y = -2, Z = 80 }, rot = { Pitch = 0, Yaw = -30, Roll = 0 } })
  t.eq(tbl.vira, { loc = { X = 17, Y = -2, Z = 79.5 }, rot = { Pitch = 0, Yaw = 0, Roll = 0 } })
  for i = 1, 4 do t.ok(tbl.seats[i].mesh ~= nil, "mesh " .. i); t.eq(tbl.seats[i].hand, nil) end
end)

t.test("meld_area_is_away_from_the_deck", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local tbl
  host.enter(function(x) tbl = x end)
  fakeue.advance(ue, 3)
  -- o monte está em +X do centro: os jogos abertos vão para -X, no plano da mesa
  t.ok(tbl.meldArea.loc.X < tbl.center.loc.X - 5, "longe do monte")
  t.eq(tbl.meldArea.loc.Z, tbl.center.loc.Z)
  t.eq(tbl.meldArea.rot, tbl.center.rot)
end)

t.test("seats_take_the_cards_pose_at_the_table_and_give_it_back", function()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local g = require("cacheta.ue.gamerefs")
  local pawns = {}
  for i = 0, 3 do pawns[i] = gm:GetControllerForSeat(i).Pawn; pawns[i][g.cardsPose.field] = 0 end
  host.enter(function() end)
  fakeue.advance(ue, 3)
  for i = 0, 3 do t.eq(pawns[i][g.cardsPose.field], g.cardsPose.value, "assento " .. i) end
  host.restorePose()
  for i = 0, 3 do t.eq(pawns[i][g.cardsPose.field], 0, "devolvido " .. i) end
end)

t.test("camera_is_the_characters_own_looking_at_the_table", function()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local g = require("cacheta.ue.gamerefs")
  host.enter(function() end)
  fakeue.advance(ue, 3)
  local pc = gm.pc
  t.ok(pc.viewTargets[#pc.viewTargets] == pc.Pawn, "vista no personagem")
  t.eq(pc.rot.Pitch, g.cameraPitch)
  -- o personagem do assento 0 está em (-100, 0) e a mesa em (0, 0): olha para +X
  t.ok(math.abs(pc.rot.Yaw) < 1e-6, "olha para o centro: " .. tostring(pc.rot.Yaw))
  t.eq(pc.seatCamera, nil)
end)

-- Entrada sem piscar (spike-fase2 Q9; f2_t6_post): a tela de carregamento do jogo cobre a mesa
-- do fim do carregamento do mapa até a mesa da Cacheta ficar pronta.
t.test("entry_holds_the_loading_screen_until_ready", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local gi = FindFirstOf("CapoteGameInstance")
  host.enter(function() ue.events[#ue.events + 1] = "ready" end)
  fakeue.loadMap(ue)
  t.eq(ue.events, { "show" })
  t.eq(gi.TravelLoadingFadeInDuration, 0) -- cobre de uma vez, sem fade de entrada
  fakeue.advance(ue, 3)
  t.eq(ue.events, { "show", "ready", "hide" })
  t.eq(gi.TravelLoadingFadeInDuration, 1)
end)

t.test("map_load_outside_entry_leaves_the_loading_screen_alone", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  host.enter(function() end)
  fakeue.loadMap(ue)
  fakeue.advance(ue, 3)
  fakeue.loadMap(ue) -- já na mesa: uma troca de mapa agora é saída, não entrada
  t.eq(ue.events, { "show", "hide" })
end)

t.test("entry_failure_lifts_the_loading_screen", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  ue.first["TrucoTutorialSubsystem"] = fakeue.obj({ IsGameplayFrozen = function() return false end })
  local host = require("cacheta.ue.host")
  local failed
  host.enter(function() end, function(reason) failed = reason end)
  fakeue.loadMap(ue)
  fakeue.advance(ue, 80) -- 200 checagens de ~0,3 s
  t.eq(failed, "timeout")
  t.eq(ue.events, { "show", "hide" })
end)

-- Teclas do Truco (spike-fase2 Q5): o IMC_Truco sai na mesa e um contexto da Cacheta, por cima de
-- todos, engole as teclas do jogo que avançariam o tutorial; host.release() desfaz as duas coisas.
t.test("truco_keys_off_at_ready_and_back_on_release", function()
  local ue, host = seated()
  local sub = FindFirstOf("EnhancedInputLocalPlayerSubsystem")
  local gamerefs = require("cacheta.ue.gamerefs")
  t.eq(#sub.calls, 2)
  t.eq(sub.calls[1], "remove IMC_Truco")
  t.ok(sub.calls[2]:find("^add Cacheta_IMC_Swallow") and sub.calls[2]:find(" 1000$"), sub.calls[2])
  local swallow
  for ctx in pairs(sub.contexts) do if ctx.name:find("^Cacheta_IMC_Swallow") then swallow = ctx end end
  t.eq(swallow.keys, gamerefs.swallow)
  host.release()
  host.release() -- de novo: nada muda
  t.eq(#sub.calls, 4)
  t.eq(sub.calls[3], "add IMC_Truco 100")
  t.ok(sub.calls[4]:find("^remove Cacheta_IMC_Swallow"), sub.calls[4])
  t.eq(ue.events, {}) -- sem cortina nesta entrada (sem troca de mapa): release não mexe nela
end)

t.test("truco_context_stays_when_remove_is_off", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  require("cacheta.ue.gamerefs").trucoContext.remove = false
  local host = require("cacheta.ue.host")
  host.enter(function() end)
  fakeue.advance(ue, 3)
  host.release()
  for _, call in ipairs(FindFirstOf("EnhancedInputLocalPlayerSubsystem").calls) do
    t.ok(not call:find("IMC_Truco"), call)
  end
end)

-- Saída por troca de mapa (spike-fase2 Q12): a partida para antes de o mapa sair, uma vez.
t.test("map_change_stops_the_match_before_unload", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local stops = 0
  host.onLeave(function() stops = stops + 1 end)
  host.enter(function() end)
  fakeue.loadMap(ue) -- a viagem até a mesa não é saída
  fakeue.advance(ue, 3)
  t.eq(stops, 0)
  fakeue.loadMap(ue)
  t.eq(stops, 1)
  fakeue.loadMap(ue)
  t.eq(stops, 1)
end)

-- O tutorial lê o E direto do teclado (avança até sem o IMC_Player: f2_t6_e). O passo 1 (diálogo)
-- vira uma tarefa de entrada que nunca chega, travado logo que o mapa carrega (antes de o tutorial
-- começar): o E não tem o que confirmar (f2_t6_locks_sheet). O release devolve o passo original.
t.test("tutorial_first_step_locked_from_map_load_until_release", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  local step = ue.tutorialSteps[1]
  host.enter(function() end)
  fakeue.loadMap(ue)
  t.eq(step.StepType, 7) -- InputTask
  t.eq(step.InputID:ToString(), "CachetaPartida")
  fakeue.advance(ue, 3)
  host.release()
  host.release()
  t.eq(step.StepType, 0)
  t.eq(step.InputID:ToString(), "None")
  fakeue.loadMap(ue) -- troca de mapa fora da entrada: nada trava
  t.eq(step.StepType, 0)
end)

t.test("tutorial_locked_even_if_the_map_hook_did_not_fire", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  host.enter(function() end)
  fakeue.advance(ue, 3)
  t.eq(ue.tutorialSteps[1].StepType, 7)
end)

t.test("tutorial_not_locked_before_the_table_map_loads", function()
  -- antes da troca de mapa o roteiro em memória ainda é o do menu: a viagem o recarrega limpo
  local ue = fakeue.new()
  fakeue.trucoTable(ue, "World /Game/Maps/L_Menu.L_Menu")
  local host = require("cacheta.ue.host")
  host.enter(function() end)
  fakeue.advance(ue, 1)
  t.eq(ue.tutorialSteps[1].StepType, 0)
end)

t.test("seat_tags_stay_for_the_hud", function()
  -- as plaquinhas dos assentos são o HUD da Cacheta (Tarefa 7): a entrada não as esconde
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  host.enter(function() end)
  fakeue.advance(ue, 3)
  for i, tag in ipairs(gm.tags) do t.eq(tag.visible, true, "plaquinha " .. i) end
end)

t.test("start_failure_leaves_cacheta_startable", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local gi = ue.first["CapoteGameInstance"]
  gi.StartTrucoTutorialMatch = function() error("sem sessão") end
  local host = require("cacheta.ue.host")
  local fails, ready = 0, false
  host.enter(function() end, function() fails = fails + 1 end)
  t.eq(fails, 1)
  gi.StartTrucoTutorialMatch = function() end
  host.enter(function() ready = true end, function() fails = fails + 1 end)
  fakeue.advance(ue, 3)
  t.eq(ready, true)
  t.eq(fails, 1)
end)

-- Entrada que falha (revisão final): o que a entrada mudou na memória do jogo volta, e a próxima
-- entrada começa limpa.
local DA = "/Game/0_Game/Truco/Data/DA_TrucoTutorial.DA_TrucoTutorial"

t.test("entry_timeout_gives_the_tutorial_step_back", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  ue.first["TrucoTutorialSubsystem"] = fakeue.obj({ IsGameplayFrozen = function() return false end })
  local host = require("cacheta.ue.host")
  host.enter(function() end, function() end)
  fakeue.loadMap(ue)
  t.eq(ue.tutorialSteps[1].StepType, 7)
  fakeue.advance(ue, 80)
  t.eq(ue.tutorialSteps[1].StepType, 0)
  t.eq(ue.tutorialSteps[1].InputID:ToString(), "None")
end)

local function failingCamera(gm)
  gm.pc.SetViewTargetWithBlend = function() error("sem câmera") end
end

t.test("entry_error_after_keys_off_gives_the_keys_back", function()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  failingCamera(gm)
  local host = require("cacheta.ue.host")
  local failed
  host.enter(function() end, function(r) failed = r end)
  fakeue.loadMap(ue)
  fakeue.advance(ue, 3)
  t.ok(failed and failed:find("sem câmera"), tostring(failed))
  local calls = FindFirstOf("EnhancedInputLocalPlayerSubsystem").calls
  t.eq(calls[#calls - 1], "add IMC_Truco 100")
  t.ok(calls[#calls]:find("^remove Cacheta_IMC_Swallow"), calls[#calls])
  t.eq(ue.tutorialSteps[1].StepType, 0)
  t.eq(ue.events, { "show", "hide" })
end)

t.test("next_entry_after_a_failure_starts_clean", function()
  local ue = fakeue.new()
  local gm = fakeue.trucoTable(ue)
  local view = gm.pc.SetViewTargetWithBlend
  failingCamera(gm)
  local host = require("cacheta.ue.host")
  host.enter(function() end, function() end)
  fakeue.loadMap(ue)
  fakeue.advance(ue, 3)
  gm.pc.SetViewTargetWithBlend = view
  local calls = FindFirstOf("EnhancedInputLocalPlayerSubsystem").calls
  local before = #calls
  local ready = false
  host.enter(function() ready = true end)
  fakeue.loadMap(ue)
  fakeue.advance(ue, 3)
  t.eq(ready, true)
  t.eq(#calls, before + 2)
  t.eq(calls[before + 1], "remove IMC_Truco")
  t.ok(calls[before + 2]:find("^add Cacheta_IMC_Swallow"), calls[before + 2])
  t.eq(ue.tutorialSteps[1].StepType, 7)
end)

t.test("tutorial_relocked_when_the_game_reloads_its_script", function()
  local ue = fakeue.new()
  fakeue.trucoTable(ue)
  local host = require("cacheta.ue.host")
  host.enter(function() end)
  fakeue.loadMap(ue)
  -- o jogo recarrega o roteiro: um objeto novo, com o passo 1 original
  local fresh = { { StepType = 0, InputID = FName("None") } }
  ue.static[DA] = fakeue.obj({ PaulistaScript = { Steps = fresh } })
  fakeue.advance(ue, 3)
  t.eq(fresh[1].StepType, 7)
  host.release()
  t.eq(fresh[1].StepType, 0)
  t.eq(ue.tutorialSteps[1].StepType, 0)
end)

t.test("map_load_away_from_the_table_during_entry_leaves_screen_and_tutorial", function()
  -- a viagem voltou ao menu: nada de tela de carregamento por cima do menu nem roteiro travado
  local ue = fakeue.new()
  fakeue.trucoTable(ue, "World /Game/0_Game/Maps/MenuSet/MenuSet_Street.MenuSet_Street")
  local host = require("cacheta.ue.host")
  host.enter(function() end, function() end)
  fakeue.loadMap(ue)
  t.eq(ue.events, {})
  t.eq(ue.tutorialSteps[1].StepType, 0)
end)
