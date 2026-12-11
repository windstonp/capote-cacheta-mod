local t = require("t"); local texts = require("cacheta.texts")

t.test("seat_labels_pluralize", function()
  t.eq(texts.seat("Zé", 1), "Zé · 1 vida"); t.eq(texts.seat("Zé", 3), "Zé · 3 vidas")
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
  t.eq(texts.yourDiscard(false), "Clique duas vezes na carta para descartar")
  t.eq(texts.yourDiscard(true), "Clique duas vezes na carta para descartar ou aperte B para bater")
  t.eq(texts.turnOf("Zé"), "Vez de Zé"); t.eq(texts.out("Zé"), "Zé saiu da mesa")
  t.eq(texts.reshuffled(), "O monte acabou: o lixo foi embaralhado")
  t.eq(texts.drawnRound(), "Rodada empatada: ninguém perde vida")
end)
