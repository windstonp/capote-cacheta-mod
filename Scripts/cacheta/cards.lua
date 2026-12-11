-- Cartas: { id, rank = 1..13 (A=1, J=11, Q=12, K=13), suit = "C"|"D"|"H"|"S" }.
local cards = {}

cards.SUITS = { "C", "D", "H", "S" }
local SUIT_ASSET = { C = "Clubs", D = "Diamonds", H = "Hearts", S = "Spades" }
local LABELS = { "A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K" }
local RANK_OF = {}
for rank, label in ipairs(LABELS) do RANK_OF[label] = rank end

function cards.newShoe(decks)
  local shoe, id = {}, 0
  for _ = 1, decks do
    for _, suit in ipairs(cards.SUITS) do
      for rank = 1, 13 do
        id = id + 1
        shoe[id] = { id = id, rank = rank, suit = suit }
      end
    end
  end
  return shoe
end

function cards.shuffle(list, rand)
  for i = #list, 2, -1 do
    local j = rand(i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end

-- Só para testes: "10H QD AS" vira cartas com ids únicos a partir de 1001.
local nextTestId = 1000
function cards.hand(s)
  local out = {}
  for token in s:gmatch("%S+") do
    local rank, suit = RANK_OF[token:sub(1, -2)], token:sub(-1)
    assert(rank and SUIT_ASSET[suit], "carta inválida: " .. token)
    nextTestId = nextTestId + 1
    out[#out + 1] = { id = nextTestId, rank = rank, suit = suit }
  end
  return out
end

function cards.rankLabel(rank) return LABELS[rank] end

function cards.nextRank(rank) return rank % 13 + 1 end

-- Índice da face no atlas do jogo (MI_Card_Atlas_BeteJack, Custom Primitive Data 0):
-- linha = valor, coluna ♦ = 0, ♠ = 1, ♥ = 2, ♣ = 3.
local ATLAS_COL = { D = 0, S = 1, H = 2, C = 3 }
function cards.atlasIndex(card) return (card.rank - 1) * 4 + ATLAS_COL[card.suit] end

function cards.assetPath(card)
  local name = "DA_Card_" .. LABELS[card.rank] .. "_" .. SUIT_ASSET[card.suit]
  return "/Game/0_Game/Betejack/Data/Cards/" .. SUIT_ASSET[card.suit] .. "/" .. name .. "." .. name
end

return cards
