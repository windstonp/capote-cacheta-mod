local t = require("t"); local fakeue = require("fakeue")

-- Menu de pausa do jogo: "tutorial" vira "partida" e os textos do Truco viram os da Cacheta.
local function pauseWith(strings, children)
  local ue = fakeue.new()
  local vm = fakeue.viewModel(strings, children)
  fakeue.pauseMenu(ue, vm)
  local gamerefs = require("cacheta.ue.gamerefs")
  gamerefs.pause = { vm = "Board", fields = { "Leave.Label", "dialogTitle" }, truco = { "modeTitle" } }
  return ue, vm, require("cacheta.ue.pausemenu")
end

t.test("pause_texts_swapped_and_restored", function()
  local leave = fakeue.viewModel({ Label = "SAIR DO TUTORIAL" })
  local _, vm, pm = pauseWith({ dialogTitle = "Sair do tutorial?", modeTitle = "TRUCO PAULISTA" }, { Leave = leave })
  pm.apply()
  t.eq(leave.strings.Label, "SAIR DA PARTIDA")
  t.eq(vm.strings.dialogTitle, "Sair da partida?")
  t.eq(vm.strings.modeTitle, require("cacheta.texts").PAUSE.modeTitle)
  pm.apply() -- a pausa abriu de novo: o original guardado continua o do jogo
  pm.restore()
  t.eq(leave.strings.Label, "SAIR DO TUTORIAL")
  t.eq(vm.strings.dialogTitle, "Sair do tutorial?")
  t.eq(vm.strings.modeTitle, "TRUCO PAULISTA")
end)

t.test("pause_text_rewritten_by_the_game_is_swapped_again", function()
  local leave = fakeue.viewModel({ Label = "SAIR DO TUTORIAL" })
  local _, _, pm = pauseWith({}, { Leave = leave })
  pm.apply()
  leave.strings.Label = "SAIR DO TUTORIAL" -- o jogo reescreveu ao abrir a pausa
  pm.apply()
  t.eq(leave.strings.Label, "SAIR DA PARTIDA")
  pm.restore()
  t.eq(leave.strings.Label, "SAIR DO TUTORIAL")
end)

t.test("pause_menu_missing_is_not_an_error", function()
  fakeue.new()
  local pm = require("cacheta.ue.pausemenu")
  t.eq(pm.apply(), false)
  pm.restore()
end)

-- O jogo preenche o VM da pausa quando ela abre (os textos do arquivo Rive ficam até lá): durante a
-- partida, a troca acontece no mesmo quadro em que a pausa aparece.
t.test("pause_opened_later_gets_the_cacheta_texts_in_the_same_frame", function()
  local leave = fakeue.viewModel({ Label = "SAIR DA PARTIDA" })
  local ue, vm, pm = pauseWith({ modeTitle = "MODO" }, { Leave = leave })
  local open = false
  pm.start(function() return open end)
  open = true
  leave.strings.Label = "SAIR DO TUTORIAL"
  vm.strings.modeTitle = "TRUCO PAULISTA"
  fakeue.advance(ue, 0.05)
  t.eq(leave.strings.Label, "SAIR DA PARTIDA")
  t.eq(vm.strings.modeTitle, require("cacheta.texts").PAUSE.modeTitle)
  pm.stop()
  t.eq(leave.strings.Label, "SAIR DO TUTORIAL")
  t.eq(vm.strings.modeTitle, "TRUCO PAULISTA")
  fakeue.advance(ue, 0.2) -- parada, a pausa não é mais mexida
  t.eq(leave.strings.Label, "SAIR DO TUTORIAL")
end)
