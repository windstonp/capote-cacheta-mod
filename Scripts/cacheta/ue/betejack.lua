-- O 21 da Bete por baixo da Cacheta escolhida (menu.lua). Chamado a cada quadro: a cada 0,1 s a
-- tela do 21 e o cartão do 21 apareciam por alguns quadros depois do JOGAR (f2_t6_entry_00,
-- f2_fix_card_07).
local M = {}

M.TITLE = "21 da Bete" -- título do cartão do menu quando o jogo o redesenha com o 21

local COLLAPSED = 1

local function valid(o) return o ~= nil and o:IsValid() end

-- A tela do 21 que o JOGAR do jogo abre fica invisível o tempo todo (opacidade 0, de novo a cada
-- chamada, porque o jogo pode devolvê-la ao abrir a tela) e, quando abre, o jogo volta à tela
-- principal. Devolve true quando ela abriu: é o JOGAR da Cacheta.
function M.screen(fe)
  local bj = fe.BjStartScreen
  if not valid(bj) then return false end
  if bj:GetRenderOpacity() ~= 0.0 then bj:SetRenderOpacity(0.0) end
  if bj:GetVisibility() == COLLAPSED then return false end
  fe:SetScreen(0)
  return true
end

-- Um quadro com a Cacheta escolhida e o seletor fechado. onPlay(fe) no JOGAR; restoreCard(menu)
-- quando o jogo redesenhou o cartão com o 21. Outro título fica: é o jogo trocando de modo.
function M.frame(fe, onPlay, restoreCard)
  if M.screen(fe) then onPlay(fe) end
  local menu = fe.MenuVM
  if not valid(menu) then return end
  local out = {}
  if menu:GetStringValue("modeTitle", out) and out.OutString:ToString() == M.TITLE then restoreCard(menu) end
end

return M
