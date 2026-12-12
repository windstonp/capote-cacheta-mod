local t = require("t"); local fakeue = require("fakeue")

-- Com a Cacheta escolhida, o JOGAR do jogo abre a tela do 21 da Bete. O guarda a deixa invisível e
-- volta à tela principal no mesmo quadro em que ela aparece (revisão final: f2_t6_entry_00).
local function frontend(visibility, opacity, title)
  local bj = fakeue.obj({ vis = visibility, op = opacity })
  bj.GetVisibility = function(self) return self.vis end
  bj.GetRenderOpacity = function(self) return self.op end
  bj.SetRenderOpacity = function(self, v) self.op = v end
  local fe = fakeue.obj({ BjStartScreen = bj, screens = {}, MenuVM = fakeue.viewModel({ modeTitle = title or "CACHETA" }) })
  fe.SetScreen = function(self, n) self.screens[#self.screens + 1] = n; bj.vis = 1 end
  return fe, bj
end

t.test("betejack_screen_opened_is_hidden_and_reported", function()
  fakeue.new()
  local betejack = require("cacheta.ue.betejack")
  local fe, bj = frontend(0, 1.0) -- 0 = Visible
  t.eq(betejack.screen(fe), true)
  t.eq(bj.op, 0.0)
  t.eq(fe.screens, { 0 })
end)

t.test("closed_betejack_screen_stays_invisible_and_quiet", function()
  fakeue.new()
  local betejack = require("cacheta.ue.betejack")
  local fe, bj = frontend(1, 1.0) -- 1 = Collapsed
  t.eq(betejack.screen(fe), false)
  t.eq(bj.op, 0.0)
  t.eq(fe.screens, {})
end)

t.test("frontend_without_betejack_screen_is_ignored", function()
  fakeue.new()
  local betejack = require("cacheta.ue.betejack")
  t.eq(betejack.screen(fakeue.obj({})), false)
end)

-- Ao voltar à tela principal o jogo redesenha o cartão do menu com o modo de baixo (o 21): no quadro
-- seguinte ao JOGAR aparecia "21 DA BETE" (f2_fix_card_07). O cartão volta no mesmo quadro.
local function frame(fe)
  local betejack = require("cacheta.ue.betejack")
  local plays, restored = 0, 0
  betejack.frame(fe, function() plays = plays + 1 end, function() restored = restored + 1 end)
  return plays, restored
end

t.test("card_redrawn_as_the_21_is_given_back_in_the_same_frame", function()
  fakeue.new()
  local plays, restored = frame(frontend(1, 0.0, "21 da Bete"))
  t.eq(plays, 0)
  t.eq(restored, 1)
end)

t.test("card_of_another_mode_is_left_for_the_menu_to_see", function()
  -- outro título é o jogo trocando de modo (sala, convite): o menu solta a Cacheta
  fakeue.new()
  local _, restored = frame(frontend(1, 0.0, "TRUCO"))
  t.eq(restored, 0)
end)

t.test("play_is_reported_when_the_screen_opens", function()
  fakeue.new()
  local plays, restored = frame(frontend(0, 1.0))
  t.eq(plays, 1)
  t.eq(restored, 0)
end)
