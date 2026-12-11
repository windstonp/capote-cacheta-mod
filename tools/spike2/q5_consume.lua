-- Q5: cria em tempo de execução uma ação e um contexto de entrada que engolem teclas do jogo (prioridade alta).
local KEYS = KEYS or { "E", "A", "D", "SpaceBar", "LeftShift", "H" }
local ia_cls = StaticFindObject("/Script/EnhancedInput.InputAction")
local imc_cls = StaticFindObject("/Script/EnhancedInput.InputMappingContext")
local outer = FindFirstOf("CapoteGameInstance")
if not (G.q5imc and G.q5imc:IsValid()) then
  G.q5ia = StaticConstructObject(ia_cls, outer, FName("Cacheta_IA_Swallow"))
  G.q5imc = StaticConstructObject(imc_cls, outer, FName("Cacheta_IMC_Swallow"))
  for _, k in ipairs(KEYS) do G.q5imc:MapKey(G.q5ia, { KeyName = FName(k) }) end
end
p("ia", G.q5ia:GetFullName(), "imc", G.q5imc:GetFullName())
local maps = G.q5imc.DefaultKeyMappings and G.q5imc.DefaultKeyMappings.Mappings or G.q5imc.Mappings
p("mapeamentos", #maps, "consume", tostring(G.q5ia.bConsumeInput))
local sub = FindFirstOf("EnhancedInputLocalPlayerSubsystem")
p("sub", sub and sub:IsValid() and sub:GetFullName())
if ADD ~= false then sub:AddMappingContext(G.q5imc, 1000, {}) end
p("tem", sub:HasMappingContext(G.q5imc, {}))
