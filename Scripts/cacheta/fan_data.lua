-- Leque de 9 cartas no frame do leque: +Y = para cima, +Z = para quem olha, -X = direita de quem olha.
-- A carta 1 fica à esquerda e cada carta seguinte fica por cima da anterior.
-- Gerado por cálculo: o leque do Armário só é posicionado pelo C++ com a aba Baralho aberta,
-- e o mod não consegue abrir essa aba (ver ledger, Tarefa 8).
local RADIUS = 40      -- cm, raio do arco
local STEP_DEG = 6     -- graus entre cartas vizinhas
local DEPTH = 0.15     -- cm, cada carta um pouco mais perto de quem olha (+Z)

local slots = {}
for i = 1, 9 do
  local deg = (i - 5) * STEP_DEG
  local a = math.rad(deg)
  slots[i] = {
    loc = { X = -RADIUS * math.sin(a), Y = RADIUS * (math.cos(a) - 1), Z = (i - 1) * DEPTH },
    rot = { Pitch = 0, Yaw = deg, Roll = 0 },
  }
end

return { socket = "card_socket_l", slots = slots }
