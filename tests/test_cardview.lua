local t = require("t"); local fakeue = require("fakeue")
local cards = require("cacheta.cards")

local CARD_CLASS = "/Game/0_Game/Betejack/Actors/BP_CardBeteJack.BP_CardBeteJack_C"

-- Uma mesa onde cartas nascem. guest = true: sem game mode (só o estado), como no convidado.
local function world(guest)
  local ue = fakeue.new()
  local H = require("cacheta.ue.gamerefs").online.hiddenFace
  ue.static[CARD_CLASS] = fakeue.obj({})
  ue.static[H.back] = fakeue.obj({ name = "back" })
  ue.static[H.atlas] = fakeue.obj({ name = "atlas" })
  ue.spawned = {}
  local w = fakeue.obj({
    SpawnActor = function()
      local mesh = fakeue.obj({ data = {}, mids = 0 })
      mesh.SetCustomPrimitiveDataFloat = function(self, i, v) self.data[i] = v end
      mesh.SetCollisionEnabled = function() end
      mesh.SetCollisionResponseToChannel = function() end
      mesh.CreateDynamicMaterialInstance = function(self)
        self.mids = self.mids + 1
        local mid = fakeue.obj({ scalars = {}, textures = {} })
        mid.SetScalarParameterValue = function(m, n, v) m.scalars[n:ToString()] = v end
        mid.SetTextureParameterValue = function(m, n, v) m.textures[n:ToString()] = v end
        self.mid = mid
        return mid
      end
      local a = fakeue.obj({ CardMesh = mesh })
      a.GetActorScale3D = function() return { X = 1, Y = 1, Z = 1 } end
      a.K2_DestroyActor = function(self) self.valid = false end
      a.SetReplicates = function(self, on) self.replicates = on end
      local n = #ue.spawned + 1
      a.GetAddress = function() return 5000 + n end
      ue.spawned[n] = a
      return a
    end,
  })
  local holder = fakeue.obj({ GetWorld = function() return w end })
  if guest then ue.first["GameStateBase"] = holder else ue.first["GameModeBase"] = holder end
  -- a face que a carta mostra: "verso" (escondida) ou o índice do atlas
  function ue.face(actor)
    local mesh, mid = actor.CardMesh, actor.CardMesh.mid
    if mid and mid.scalars[H.useAtlas] == 0 then
      t.eq(mid.textures[H.atlasParam], ue.static[H.back]); return "verso"
    end
    if mid then t.eq(mid.textures[H.atlasParam], ue.static[H.atlas]) end
    return mesh.data[0]
  end
  return ue, require("cacheta.ue.cardview")
end

t.test("a_card_with_a_face_shows_it", function()
  local ue, cardview = world()
  local a = cardview.actorOf({ id = 1, rank = 7, suit = "H" })
  t.eq(ue.face(a), cards.atlasIndex({ rank = 7, suit = "H" })); t.eq(a.CardMesh.mids, 0)
end)

t.test("a_card_without_a_face_shows_the_back_on_both_sides", function()
  local ue, cardview = world()
  local a = cardview.actorOf({ id = -3 })
  t.eq(ue.face(a), "verso")
end)

t.test("set_face_reveals_a_hidden_card_and_hides_it_again", function()
  local ue, cardview = world()
  local c = { id = 5 }
  local a = cardview.actorOf(c)
  c.rank, c.suit = 12, "S"; cardview.setFace(c)
  t.eq(ue.face(a), cards.atlasIndex(c))
  c.rank, c.suit = nil, nil; cardview.setFace(c)
  t.eq(ue.face(a), "verso"); t.eq(a.CardMesh.mids, 1)
end)

t.test("rename_moves_the_actor_to_the_new_id", function()
  local _, cardview = world()
  local c = { id = -1 }
  local a = cardview.actorOf(c)
  c.id = 40; cardview.rename(-1, 40)
  t.eq(cardview.existing({ id = 40 }), a); t.eq(cardview.existing({ id = -1 }), nil)
end)

t.test("renaming_onto_a_taken_id_drops_the_old_actor", function()
  local _, cardview = world()
  local old = cardview.actorOf({ id = 40, rank = 1, suit = "C" })
  local a = cardview.actorOf({ id = -1 })
  cardview.rename(-1, 40)
  t.eq(cardview.existing({ id = 40 }), a); t.eq(old.valid, false)
end)

t.test("cards_spawn_on_a_guest_without_a_game_mode", function()
  local ue, cardview = world(true)
  cardview.actorOf({ id = 1, rank = 1, suit = "C" })
  t.eq(#ue.spawned, 1)
end)

-- Revisão final: no convidado os ids da rede mudam a cada rodada e o ator de um id fica no pool. O ator
-- reaproveitado mostra a carta nova, não a da rodada anterior.
t.test("a_reused_id_takes_the_face_of_its_new_card", function()
  local ue, cardview = world(true)
  local a1 = cardview.actorOf({ id = 40 })
  t.eq(ue.face(a1), "verso")
  local mine = { id = 40, rank = 7, suit = "H" }
  local a2 = cardview.actorOf(mine)
  t.eq(a2, a1); t.eq(ue.face(a2), cards.atlasIndex(mine)); t.eq(cardview.cardAt(a2), mine)
end)

-- Numa rodada nova, as cartas que ela não usa saem da mesa (no convidado: as provisórias e os ids velhos).
t.test("keeping_only_a_rounds_cards_drops_the_rest", function()
  local _, cardview = world(true)
  local old = cardview.actorOf({ id = -5 }); local kept = cardview.actorOf({ id = 41 })
  cardview.keepOnly({ [41] = true })
  t.eq(old:IsValid(), false); t.eq(kept:IsValid(), true)
  t.eq(cardview.existing({ id = -5 }), nil); t.eq(cardview.existing({ id = 41 }), kept)
end)

-- As cartas que o mod cria ficam só neste PC: num servidor de escuta, não vão para os convidados.
t.test("cards_made_here_stay_on_this_pc", function()
  local _, cardview = world()
  local a = cardview.actorOf({ id = 1, rank = 7, suit = "H" })
  t.eq(a.replicates, false)
end)
