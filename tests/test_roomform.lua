-- A Cacheta no formulário do CRIAR BAR (decisão do usuário, 13/12): no "Modo de Jogo", com o Truco por baixo,
-- e só ela cria a sala no PC de quem cria (EnabledChannels vazio).
local t = require("t"); local fakeue = require("fakeue")
local texts = require("cacheta.texts")

local MODE, VARIANT, CACHETA = "cModeDrop", "cVariantDrop", 3

local function formWorld(opts)
  local ue = fakeue.new()
  fakeue.roomForm(ue, opts)
  ue.expected = nil
  package.loaded["cacheta.ue.room"] = { expect = function(on) ue.expected = on end }
  local roomform = require("cacheta.ue.roomform")
  roomform.install()
  ue.tick()
  return ue, ue.form
end

local function chooseCacheta(form) form.open(MODE); form.pick(CACHETA); form.vm.v.TabIndex = 1 end
local function gamerefs() return require("cacheta.ue.gamerefs") end

t.test("the_mode_list_offers_cacheta_on_the_form", function()
  local ue, form = formWorld()
  form.open(MODE); ue.tick()
  t.eq(form.option(3).Hidden, 0); t.eq(form.option(3).Label, texts.modeName())
  t.eq(form.option(3).Selected, false); t.eq(form.option(0).Selected, true)
  t.eq(form.option(4).Hidden, 1)
end)

t.test("the_other_lists_do_not_get_cacheta", function()
  local ue, form = formWorld()
  form.open(VARIANT); ue.tick()
  t.eq(form.option(0).Label, "Truco Paulista"); t.eq(form.option(3).Hidden, 1)
end)

t.test("picking_cacheta_shows_it_on_the_form_with_truco_underneath", function()
  local ue, form = formWorld()
  chooseCacheta(form); ue.tick()
  t.eq(form.mode, "Game.Mode.Truco")
  t.eq(form.c.cModeDrop.v.Value, texts.modeName()); t.eq(form.c.cVariantDrop.v.Value, texts.variantOriginal())
  t.eq(form.c.Preview.v.Mode, texts.modeTitle()); t.eq(form.c.Preview.v.Variant, texts.formVariant(4))
  local F = gamerefs().room.form
  for _, id in ipairs(gamerefs().room.hiddenSettings) do t.eq(form.row(F.rows[id]).v.Hidden, 1, id) end
  local S = gamerefs().room.settings
  t.eq(form.row(F.rows[S.players]).v.Label, texts.roomSetting("players"))
  t.eq(form.row(F.rows[S.turnSeconds]).v.Label, texts.roomSetting("turnSeconds"))
  t.eq(form.row(F.rows[S.spectators]).v.Hidden, 0)
  t.ok(ue.logHas("criar bar: Cacheta escolhida"))
end)

t.test("the_form_keeps_saying_cacheta_after_the_game_rewrites_it", function()
  local ue, form = formWorld()
  chooseCacheta(form); ue.tick()
  form.c.s4.c.sel.v.prevClicks = form.c.s4.c.sel.v.prevClicks + 1; ue.tick(); ue.tick()
  t.eq(form.players, 2)
  t.eq(form.c.cModeDrop.v.Value, texts.modeName()); t.eq(form.c.Preview.v.Variant, texts.formVariant(2))
end)

t.test("picking_cacheta_from_capote_puts_truco_underneath", function()
  local ue, form = formWorld({ mode = "Game.Mode.Capote" })
  chooseCacheta(form); for _ = 1, 4 do ue.tick() end
  t.eq(form.mode, "Game.Mode.Truco"); t.eq(form.c.cModeDrop.v.Value, texts.modeName())
  t.eq(form.c.cModeDrop.v.Open, false)
  -- a troca para o Truco é do mod: a Cacheta continua escolhida
  form.open(MODE); ue.tick()
  t.eq(form.option(3).Selected, true); t.eq(form.option(0).Selected, false)
end)

t.test("picking_another_mode_gives_the_form_back", function()
  local ue, form = formWorld()
  chooseCacheta(form); ue.tick()
  form.open(MODE); form.pick(2); ue.tick()
  t.eq(form.mode, "Game.Mode.Pool"); t.eq(form.c.cModeDrop.v.Value, "Sinuca")
  t.eq(form.c.Preview.v.Mode, "SINUCA"); t.eq(form.row("s0").v.Label, "Sinuca 0"); t.eq(form.row("s0").v.Hidden, 0)
  t.eq(form.channels(), "dev,beta,live")
  t.ok(ue.logHas("criar bar: Cacheta desfeita"))
end)

t.test("picking_truco_after_cacheta_restores_the_truco_form", function()
  local ue, form = formWorld()
  chooseCacheta(form); ue.tick()
  form.open(MODE); form.pick(0); ue.tick()
  t.eq(form.mode, "Game.Mode.Truco"); t.eq(form.c.cModeDrop.v.Value, "Truco")
  t.eq(form.c.cVariantDrop.v.Value, "Truco Paulista"); t.eq(form.c.Preview.v.Mode, "TRUCO")
  t.eq(form.c.Preview.v.Variant, "Paulista · 2 x 2")
  t.eq(form.row("s0").v.Hidden, 0); t.eq(form.row("s0").v.Label, "Modo torneio")
  t.eq(form.row("s4").v.Label, "Máximo de jogadores")
end)

t.test("six_players_go_back_to_four_on_the_form", function()
  local ue, form = formWorld({ players = 6 })
  chooseCacheta(form); for _ = 1, 3 do ue.tick() end
  t.eq(form.players, 4)
end)

t.test("the_variant_list_only_has_original_for_cacheta", function()
  local ue, form = formWorld()
  chooseCacheta(form); ue.tick()
  form.open(VARIANT); ue.tick()
  t.eq(form.option(0).Label, texts.variantOriginal()); t.eq(form.option(0).Selected, true)
  for i = 1, 7 do t.eq(form.option(i).Hidden, 1, i) end
  form.pick(0); ue.tick()
  t.eq(form.c.cModeDrop.v.Value, texts.modeName()); t.eq(form.c.cVariantDrop.v.Value, texts.variantOriginal())
end)

t.test("only_a_cacheta_bar_is_created_on_your_pc", function()
  local ue, form = formWorld()
  form.create()
  t.eq(ue.created.dedicated, true)
  chooseCacheta(form); ue.tick()
  t.eq(form.channels(), "")
  form.create()
  t.eq(ue.created.dedicated, false); t.eq(ue.created.mode, "Game.Mode.Truco")
end)

t.test("leaving_the_create_tab_gives_the_channels_back", function()
  local ue, form = formWorld()
  chooseCacheta(form); ue.tick()
  t.eq(form.channels(), "")
  form.tab(0); t.eq(form.channels(), "dev,beta,live")
  form.tab(1); t.eq(form.channels(), "")
  form.screen(false); t.eq(form.channels(), "dev,beta,live")
  form.screen(true); t.eq(form.channels(), "")
end)

t.test("a_cacheta_bar_opens_the_room_with_cacheta", function()
  local ue, form = formWorld()
  chooseCacheta(form); ue.tick(); form.create()
  form.away()
  t.eq(ue.expected, true); t.eq(form.channels(), "")
  ue.tick(); t.eq(form.channels(), "")
  form.back()
  t.eq(form.channels(), "dev,beta,live"); t.eq(ue.expected, false)
  -- de volta ao menu, a escolha de antes não vale mais
  form.open(MODE); ue.tick(); t.eq(form.option(3).Selected, false)
end)

t.test("going_away_without_creating_gives_the_channels_back", function()
  local ue, form = formWorld()
  chooseCacheta(form); ue.tick()
  form.away()
  t.eq(form.channels(), "dev,beta,live"); t.eq(ue.expected, nil)
end)

t.test("a_create_click_that_did_not_leave_counts_only_while_on_the_form", function()
  local ue, form = formWorld()
  chooseCacheta(form); ue.tick(); form.create()
  form.tab(0) -- o bar não foi criado (nome curto) e a pessoa voltou à lista
  form.away() -- e entrou na sala de alguém
  t.eq(ue.expected, nil); t.eq(form.channels(), "dev,beta,live")
end)
