--[[
  Menu: coloca o modo Cacheta no seletor de modos do Capote sem mexer nos modos existentes.
  (Veio do mod CachetaMenu; o JOGAR com a Cacheta agora chama onPlay.)

  Como funciona:
  - O seletor de modos (Rive) tem um espaço reservado para o Dominó (tDomino), escondido por
    dominoHidden=1. O mod mostra esse espaço e transforma o bloco em "Cacheta".
  - O C++ do jogo ignora cliques nesse bloco (o Dominó não está liberado), então o clique é só do mod.
  - Ao escolher Cacheta, o mod seleciona o "21 da Bete" por baixo (o único modo offline, sem fila online)
    e reescreve os textos do painel e da tela principal para Cacheta.
  - Ao apertar JOGAR, o jogo abre a tela do 21; ela fica invisível e o mod fecha essa tela na hora
    e chama onPlay.
  - Se a Cacheta continua escolhida é decidido quando o seletor fecha, comparando com o modo que o
    jogo confirmou (assim cancelar o seletor não perde a Cacheta).
  - Tudo roda no relógio da game thread (cacheta.ue.clock): o Enter é lido do PlayerController a
    cada quadro em vez de RegisterKeyBind (ledger, Tarefas 10 e 11).
]]
local clock = require("cacheta.ue.clock")
local presses = require("cacheta.presses")
local baseLog = require("cacheta.ue.log")
local gamerefs = require("cacheta.ue.gamerefs")
local logpath = require("cacheta.logpath")
local betejack = require("cacheta.ue.betejack")

local menu = {}

local TICK = 0.1 -- segundos entre leituras do menu (o CachetaMenu usava 100 ms)

local function log(msg) baseLog("menu: " .. tostring(msg)) end

local TEXT = {
    tileTitle    = "Cacheta",
    tileSubtitle = "4 jogadores · com bots",
    tileTag      = "MOD",
    tileOnline   = "MESA COM BOTS",
    heading      = "Cacheta",
    modeDesc     = "Forme trincas e sequências com as cartas da mão e bata primeiro. Quem não bate perde vida; ganha quem sobrar na mesa.",
    soloTitle    = "Mesa com bots",
    soloLine     = "Você contra os personagens do bar, sem fila.",
    soloNote     = "Modo adicionado por mod · offline",
    menuTitle    = "Cacheta",
    menuSummary  = "4 jogadores · com bots",
    menuStatus   = "Cacheta · 9 cartas · com bots",
}
-- Arte do bloco (gamerefs.menuImage = "import", spike-fase2 Q10): a mesa da Cacheta em 480x324, o
-- tamanho das imagens dos blocos do jogo, importada do PNG do mod. Reserva: a arte do Capote.
local TILE_PNG = (logpath.modDir(debug.getinfo(1, "S").source) or ".") .. "/assets/cacheta_tile.png"
local TILE_IMAGE = "/Game/0_Game/UI/Rive/Tiles/Clips/T_ModeRest_Capote.T_ModeRest_Capote"
local BETEJACK_MODE = 3     -- valor de ModePicker.Mode para o 21 da Bete
local BETEJACK_TITLE = betejack.TITLE
local TILES = { "tTruco", "tCapote", "tSinuca", "tBetejack", "tTantoFaz", "tCustom", "tAny", "tRooms" }

local state = {
    selected = false,     -- Cacheta é o modo confirmado
    clicks = {},          -- último valor de "clicks" visto por bloco/botão
    simBj = 0,            -- cliques simulados no 21 que ainda vão aparecer no contador
    image = nil,
    menuImageSet = false,
    pc = nil,             -- PlayerController do menu (lido uma vez por mapa)
    fe = nil,             -- CapoteRiveFrontend da última leitura do menu
    -- durante o seletor aberto
    pickerWasOpen = false,
    draft = nil,          -- nil (nada mudou), "cacheta", "tBetejack" ou outro bloco/modo
    lastClicked = nil,
    confirmSeen = false,
    cachetaAtOpen = false,
    lastMode = nil,
    ignoreModeUntil = 0,
    fixFocusUntil = 0,
    graceUntil = 0,
    onPlay = nil,
    installed = false,
}

local function valid(o) return o ~= nil and o:IsValid() end

local function getNum(vm, name)
    local o = {}
    if vm:GetNumberValue(name, o) then return o.OutNumber end
    return nil
end

local function getStr(vm, name)
    local o = {}
    if vm:GetStringValue(name, o) then return o.OutString:ToString() end
    return nil
end

local function getBool(vm, name)
    local o = {}
    if vm:GetBoolValue(name, o) then return o.OutValue end
    return nil
end

local function setStrIfDiff(vm, name, value)
    if getStr(vm, name) ~= value then vm:SetStringValue(name, value) end
end

local function validationField(fe, key)
    local js = fe:ValidationState():ToString()
    return js:match('"' .. key .. '": "([^"]*)"') or js:match('"' .. key .. '": ([%w%.%-]+)')
end

local function importTile()
    local krl = StaticFindObject("/Script/Engine.Default__KismetRenderingLibrary")
    return krl:ImportFileAsTexture2D(FindFirstOf("CapoteRiveFrontend"), TILE_PNG)
end

local function tileImage()
    if valid(state.image) then return state.image end
    if gamerefs.menuImage == "import" then
        local ok, tex = pcall(importTile)
        if ok and valid(tex) then
            state.image = tex
            return tex
        end
        log("erro: imagem do bloco (" .. TILE_PNG .. "): " .. tostring(tex))
    end
    state.image = LoadAsset(TILE_IMAGE)
    return state.image
end

-- Detecta mudança no contador "clicks" de um view model do Rive.
local function clicked(key, vm)
    if not valid(vm) then return false end
    local c = getNum(vm, "clicks")
    local last = state.clicks[key]
    state.clicks[key] = c
    return last ~= nil and c ~= last
end

-- Clique simulado no 21: o C++ trata como se o jogador tivesse clicado.
local function clickBetejack(mp)
    state.simBj = state.simBj + 1
    state.ignoreModeUntil = os.clock() + 0.5
    local c = getNum(mp.tBetejack, "clicks") or 0
    mp.tBetejack:SetNumberValue("clicks", c + 1)
end

local function applyTile(mp)
    if getNum(mp, "dominoHidden") ~= 0 then mp:SetNumberValue("dominoHidden", 0) end
    local t = mp.tDomino
    if not valid(t) then return end
    if getStr(t, "title") ~= TEXT.tileTitle then
        t:SetStringValue("title", TEXT.tileTitle)
        t:SetStringValue("subtitle", TEXT.tileSubtitle)
        t:SetStringValue("tag", TEXT.tileTag)
        t:SetStringValue("online", TEXT.tileOnline)
        t:SetBoolValue("locked", false)
        local img = tileImage()
        if valid(img) then t:SetImageValue("image", img) end
    end
end

local function cachetaIsDraft()
    return state.draft == "cacheta" or (state.draft == nil and state.selected)
end

local function applyPickerPanel(mp)
    if cachetaIsDraft() then
        setStrIfDiff(mp, "heading", TEXT.heading)
        setStrIfDiff(mp, "modeDesc", TEXT.modeDesc)
        setStrIfDiff(mp, "soloTitle", TEXT.soloTitle)
        setStrIfDiff(mp, "soloLine", TEXT.soloLine)
        setStrIfDiff(mp, "soloNote", TEXT.soloNote)
        mp.tDomino:SetBoolValue("selected", true)
        mp.tBetejack:SetBoolValue("selected", false)
        -- O C++ pôs o foco no 21 (o clique simulado foi nele). Passa o foco visual para a Cacheta
        -- logo após o clique; depois disso o foco volta a ser do teclado/controle.
        if os.clock() < state.fixFocusUntil then
            mp.tBetejack:SetBoolValue("focused", false)
            mp.tDomino:SetBoolValue("focused", true)
        end
    else
        mp.tDomino:SetBoolValue("selected", false)
    end
end

local function applyMainMenu(menu)
    -- Quando o C++ redesenha o cartão (título volta a ser "21 da Bete"), a foto também volta: reaplica as duas.
    if getStr(menu, "modeTitle") ~= TEXT.menuTitle or not state.menuImageSet then
        menu:SetStringValue("modeTitle", TEXT.menuTitle)
        local img = tileImage()
        if valid(img) then menu:SetImageValue("modeImage", img) end
        state.menuImageSet = true
    end
    setStrIfDiff(menu, "modeSummary", TEXT.menuSummary)
    setStrIfDiff(menu, "status", TEXT.menuStatus)
end

local function setSelected(fe, value, reason)
    if state.selected == value then return end
    state.selected = value
    state.menuImageSet = false
    if not value and valid(fe.BjStartScreen) then fe.BjStartScreen:SetRenderOpacity(1.0) end
    log((value and "Cacheta escolhida" or "Cacheta solta") .. " (" .. reason .. ")")
end

-- JOGAR com a Cacheta escolhida: o 21 não é iniciado e a partida começa.
local function startCacheta(fe)
    log("JOGAR com a Cacheta (21 da Bete não foi iniciado)")
    if state.onPlay then state.onPlay() end
end

local function onPickerOpened(mp)
    state.draft = nil
    state.lastClicked = nil
    state.confirmSeen = false
    state.cachetaAtOpen = state.selected
    state.lastMode = mp.Mode
    state.ignoreModeUntil = os.clock() + 0.3 -- o jogo ajusta o modo logo que o seletor abre
    state.clicks.confirm = getNum(mp.ConfirmButton, "clicks")
end

local function onPickerClosed(fe)
    local committed = validationField(fe, "selection_mode")
    local onBetejack = committed == "betejack"
    local keep
    if state.draft == "cacheta" then
        keep = onBetejack                                   -- confirmou a Cacheta (ou cancelou com ela já escolhida)
    elseif state.draft == nil then
        keep = state.cachetaAtOpen and onBetejack           -- abriu e fechou sem mexer
    elseif state.draft == "tBetejack" then
        keep = state.cachetaAtOpen and onBetejack and not state.confirmSeen  -- 21 confirmado tira a Cacheta
    else
        keep = state.cachetaAtOpen and onBetejack           -- outro modo: só fica se cancelou
    end
    setSelected(fe, keep, "seletor fechado; jogo confirmou " .. tostring(committed) .. ", rascunho " .. tostring(state.draft))
    state.graceUntil = os.clock() + 1.0
end

local function onCachetaClicked(fe, mp)
    if state.lastClicked == "cacheta" and cachetaIsDraft() then
        -- segundo clique no bloco escolhido confirma, como nos outros blocos do jogo
        log("Cacheta confirmada pelo segundo clique")
        state.draft = "cacheta"
        clickBetejack(mp)
        return
    end
    state.lastClicked = "cacheta"
    state.draft = "cacheta"
    state.fixFocusUntil = os.clock() + 0.6
    if validationField(fe, "picker_mode") ~= "betejack" then clickBetejack(mp) end
end

local function trackPicker(fe, mp)
    -- cliques nos blocos
    if clicked("tDomino", mp.tDomino) then onCachetaClicked(fe, mp) end
    for _, name in ipairs(TILES) do
        if clicked(name, mp[name]) then
            if name == "tBetejack" and state.simBj > 0 then
                state.simBj = state.simBj - 1
            else
                if state.lastClicked == name then state.confirmSeen = true end -- segundo clique = confirmar
                -- Com a Cacheta escolhida, o 21 já é o modo selecionado por baixo: para o jogo,
                -- clicar nele é clicar no bloco selecionado, o que confirma e fecha o seletor.
                if name == "tBetejack" and state.lastMode == BETEJACK_MODE then state.confirmSeen = true end
                state.lastClicked = name
                state.draft = name
            end
        end
    end
    if clicked("confirm", mp.ConfirmButton) then state.confirmSeen = true end

    -- troca de modo sem clique (Q/E, setas, controle)
    local mode = mp.Mode
    if mode ~= state.lastMode then
        state.lastMode = mode
        if os.clock() > state.ignoreModeUntil then
            state.draft = (mode == BETEJACK_MODE) and "tBetejack" or ("mode" .. tostring(mode))
            state.lastClicked = nil
        end
    end

    applyPickerPanel(mp)
end

local function tick()
    local fe = FindFirstOf("CapoteRiveFrontend")
    if not valid(fe) then return end
    state.fe = fe
    local mp = fe.PickerVM
    local menu = fe.MenuVM
    if not valid(mp) or not valid(menu) then return end

    applyTile(mp)

    local pickerOpen = getBool(mp, "open")
    if pickerOpen and not state.pickerWasOpen then onPickerOpened(mp) end
    if pickerOpen then
        trackPicker(fe, mp)
    else
        -- mantém os contadores em dia com o seletor fechado (o jogo pode mexer neles)
        clicked("tDomino", mp.tDomino)
        for _, name in ipairs(TILES) do clicked(name, mp[name]) end
        state.simBj = 0
    end
    if not pickerOpen and state.pickerWasOpen then onPickerClosed(fe) end
    state.pickerWasOpen = pickerOpen

    if not state.selected or pickerOpen then return end

    -- se o modo foi trocado por outro caminho (sala, convite, festa), solta a Cacheta
    if os.clock() > state.graceUntil then
        local title = getStr(menu, "modeTitle")
        if title ~= TEXT.menuTitle and title ~= BETEJACK_TITLE then
            setSelected(fe, false, "modo trocado para " .. tostring(title))
            return
        end
    end

    applyMainMenu(menu)
end

-- JOGAR: o jogo abre a tela do 21 (offline). Com a Cacheta escolhida ela fica invisível, e o mod
-- fecha a tela e inicia a Cacheta; o cartão que o jogo redesenha com o 21 volta a ser o da Cacheta.
-- A cada quadro, no frontend da última leitura do menu.
local function guardPlay()
    if not state.selected or state.pickerWasOpen then return end
    local fe = state.fe
    if not valid(fe) then return end
    betejack.frame(fe, startCacheta, applyMainMenu)
end

-- Enter confirma o seletor pelo teclado; só observa a tecla. Lido a cada quadro, só com o seletor
-- aberto.
local enterKey = nil
local function pollEnter()
    if not state.pickerWasOpen then return end
    if not valid(state.pc) then state.pc = FindFirstOf("PlayerController") end
    local pc = state.pc
    if not valid(pc) then return end
    enterKey = enterKey or { KeyName = FName("Enter") }
    if state.presses:update("Enter", pc:IsInputKeyDown(enterKey), pc:WasInputKeyJustPressed(enterKey)) then
        if state.pickerWasOpen then state.confirmSeen = true end
    end
end

-- opts = { onPlay = fun() }. Chamar uma vez, da game thread.
function menu.install(opts)
    state.onPlay = opts.onPlay
    if state.installed then return end
    state.installed = true
    state.presses = presses.new()
    local nextTick = 0
    -- laço longo: um erro só vai para o log (o agendador tiraria um ticker que falha)
    clock.every(function(now)
        local ok, err = pcall(pollEnter)
        if not ok then log("erro: Enter: " .. tostring(err)) end
        ok, err = pcall(guardPlay)
        if not ok then log("erro: JOGAR: " .. tostring(err)) end
        if now >= nextTick then
            nextTick = now + TICK
            ok, err = pcall(tick)
            if not ok then log("erro: " .. tostring(err)) end
        end
        return false
    end)
    log("instalado")
end

return menu
