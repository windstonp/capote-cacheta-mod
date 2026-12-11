-- Regras e ajustes da Cacheta. Cada variante é uma linha (veja o spec).
return {
  PLAYERS = 4,
  DECKS = 2,
  HAND_SIZE = 9,
  LIVES = 5,
  MAX_WILDS_PER_MELD = 1,
  LIVES_LOST_NORMAL = 1,
  LIVES_LOST_TEN = 2,
  BOT_DELAY = 0.9,
  BOT_NAMES = { "Zé", "Cida", "Tião" },
  -- separador da linha de dicas (a fonte do jogo tem o "·": spike-fase2 Q6)
  HINT_SEP = "  ·  ",
}
