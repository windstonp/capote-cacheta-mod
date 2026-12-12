local t = require("t"); local texts = require("cacheta.texts"); local config = require("cacheta.config")

t.test("seat_labels_pluralize", function()
  t.eq(texts.lives(1), "1 vida"); t.eq(texts.lives(3), "3 vidas"); t.eq(texts.seatOut(), "saiu da mesa")
end)

t.test("batida_texts", function()
  t.eq(texts.batida(nil, 2), "Você bateu! Os outros perdem 2 vidas")
  t.eq(texts.batida("Cida", 1), "Cida bateu! Os outros perdem 1 vida")
end)

t.test("coringa_suffix_and_winner", function()
  t.eq(texts.withCoringa("Vez de Tião", 11), "Vez de Tião  ·  Coringa: J")
  t.eq(texts.winner(nil), "Você venceu a Cacheta!"); t.eq(texts.winner("Bete"), "Bete venceu a Cacheta!")
end)

t.test("turn_prompts", function()
  t.eq(texts.yourDraw(), "Sua vez: compre do monte ou do lixo")
  t.eq(texts.turnOf("Zé"), "Vez de Zé"); t.eq(texts.out("Zé"), "Zé saiu da mesa")
  t.eq(texts.reshuffled(), "O monte acabou: o lixo foi embaralhado")
  t.eq(texts.drawnRound(), "Rodada empatada: ninguém perde vida")
end)

t.test("discard_prompts_and_refusals", function()
  t.eq(texts.yourDiscard(false), "Sua vez: descarte uma carta")
  t.eq(texts.yourDiscard(true), "Sua vez: dá para bater! Descarte a carta que sobra")
  t.eq(texts.cantDiscardLixo(), "Essa carta veio do lixo: descarte outra")
  t.eq(texts.cantBater(), "Ainda não dá para bater")
end)

t.test("hints_follow_the_turn", function()
  local S = config.HINT_SEP
  t.eq(S, "  ·  ")
  t.eq(texts.hint({ phase = "draw" }), "A/D: escolher" .. S .. "E: comprar" .. S .. "Espaço: ver a mão")
  t.eq(texts.hint({ phase = "discard", canBater = false }), "A/D: escolher" .. S .. "E: descartar" .. S .. "Shift + A/D: mover")
  -- a batida é automática no descarte: a dica não fala do B
  t.eq(texts.hint({ phase = "discard", canBater = true }), "A/D: escolher" .. S .. "E: descartar" .. S .. "Shift + A/D: mover")
  t.eq(texts.hint({ phase = "wait" }), "Shift + A/D: mover" .. S .. "Espaço: ver a mão")
  t.eq(texts.hint({ phase = "over" }), nil)
end)

t.test("pause_text_swaps_tutorial_for_partida", function()
  t.eq(texts.pauseText("SAIR DO TUTORIAL"), "SAIR DA PARTIDA")
  t.eq(texts.pauseText("Sair do tutorial?"), "Sair da partida?")
  t.eq(texts.pauseText("O tutorial não guarda onde você parou."), "A partida não guarda onde você parou.")
  t.eq(texts.pauseText("PULAR O TUTORIAL"), "PULAR A PARTIDA")
  t.eq(texts.pauseText("Tutorial"), "Partida")
  t.eq(texts.pauseText("VOLTAR"), "VOLTAR")
end)
