# Cacheta offline com bots: design

Data: 2026-12-10. Fase 1 de 3 (1: offline com bots via UE4SS; 2: modo empacotado em .pak; 3: online).

## Objetivo

Jogar uma partida completa de Cacheta dentro do Capote: você contra 3 bots, na mesa do bar, escolhendo
"Cacheta" no seletor de modos (bloco que o mod CachetaMenu já coloca no espaço reservado do Dominó) e
apertando JOGAR. Offline, sem fila.

## Fora do escopo desta fase

Online e salas com amigos; empacotar como .pak; 5 e 6 jogadores; arte própria do bloco; anúncio "na boa";
controle/gamepad; XP, conquistas e estatísticas do jogo.

## Regras (padrões, um valor cada em `Scripts/cacheta/config.lua`)

As variantes nunca foram escolhidas; estes são os padrões até alguém trocar no config.

| Regra | Padrão |
|---|---|
| Jogadores | 4 (você + 3 bots) |
| Baralho | 2 baralhos de 52, sem Joker (104 cartas) |
| Cartas na mão | 9 |
| Vira | depois de dar as cartas, a carta do topo do monte é virada ao lado do monte e fica fora do jogo |
| Coringa | o valor seguinte ao da vira (A→2 … Q→K, K→A), qualquer naipe (8 cartas) |
| Trinca | 3 ou 4 cartas do mesmo valor e naipes diferentes |
| Sequência | 3 ou mais cartas do mesmo naipe em ordem; o Ás vale baixo (A-2-3) ou alto (Q-K-A); K-A-2 não vale |
| Coringa num jogo | substitui qualquer carta; no máximo 1 coringa por jogo; cada jogo tem pelo menos 2 cartas naturais |
| Carta do valor do coringa | pode valer como ela mesma (5♥ natural em 4♥-5♥-6♥ quando o coringa é 5) |
| Turno | compra 1 (topo do monte ou topo do lixo) e descarta 1 no lixo; não pode descartar a carta que acabou de pegar do lixo |
| Lixo | começa vazio |
| Bater | na sua vez, depois de comprar: 9 das 10 cartas em jogos e descarta a outra → os outros perdem 1 vida; as 10 em jogos ("bater de 10") → os outros perdem 2 vidas |
| Monte acabou | o lixo menos a carta do topo é embaralhado e vira o monte; se nem assim houver carta, a rodada empata e ninguém perde vida |
| Vidas | 5 por jogador (a tradição é 7 a 10; 5 deixa a partida contra bots mais curta) |
| Eliminação | com 0 vidas o jogador sai da mesa; o último com vida vence |
| Quem dá e quem começa | 1ª rodada: carteador sorteado; depois passa para o próximo vivo; começa quem está depois do carteador |

## Como aparece no jogo

- **Mesa (host):** a mesa do bar do tutorial do Truco, que já tem assentos, bots e as âncoras de monte, lixo e vira
  do `ACapoteTrucoDeck`. Precisa ser confirmada no spike (Tarefa 2). Alternativas, em ordem: a mesma mesa com
  `ACapoteRiveCharacterProof` como bots (o ator do armário: personagem + cadeira + 9 cartas em leque), ou a mesa
  do 21 da Bete (só 2 jogadores).
- **Cartas:** `ACapoteBetejackCardActor` + `ApplyCardData(DA_Card_*)`; os 52 assets carregam (testado).
- **Leque:** o formato dos 9 `PreviewCard0..8` do armário, capturado em tempo de execução; a 10ª posição é extrapolada.
- **Sua mão:** leque de frente na frente da câmera, organizado (jogos primeiro). **Bots:** leque de costas na mão de cada personagem.
- **Interação:** clique no monte ou no lixo compra; clique numa carta seleciona e o segundo clique na mesma carta descarta;
  B bate (o mod acha sozinho a melhor forma de bater); F10 abandona a partida.
- **Textos:** `TextRenderActor` no mundo: nome e vidas acima de cada assento e uma linha de status no centro da mesa.
- **Fim:** 5 s mostrando o vencedor e volta ao menu.

## Textos (cópia exata)

- `Sua vez: compre do monte ou do lixo`
- `Clique duas vezes na carta para descartar`
- `Clique duas vezes na carta para descartar ou aperte B para bater`
- `Vez de <nome>`
- `<nome> bateu! Os outros perdem 1 vida` / `… perdem 2 vidas`; quando é você: `Você bateu! …`
- `<nome> saiu da mesa`
- `O monte acabou: o lixo foi embaralhado`
- `Rodada empatada: ninguém perde vida`
- `Você venceu a Cacheta!` / `<nome> venceu a Cacheta!`
- Assento: `<nome> · 1 vida` / `<nome> · <n> vidas`
- Sufixo da linha de status: `  ·  Coringa: <A|2..10|J|Q|K>`

## Arquitetura

- **Núcleo puro (sem Unreal):** `config`, `rng`, `cards`, `melds`, `round`, `match`, `bot`, `texts`, `controls`, `fan`, `director`.
  Roda fora do jogo no lupa (Lua 5.4, a mesma versão do UE4SS) e é coberto por testes.
- **Camada Unreal (`Scripts/cacheta/ue/`):** `host`, `cardview`, `hud`, `input`, `view`, `menu`, mais `Scripts/cacheta/game.lua` e `Scripts/main.lua`.
  Testada no jogo pelo console de desenvolvimento (mod CachetaDev) e por capturas de tela.
- O `director` só conversa com a Unreal pela interface `View`; nos testes a View é falsa.

## Riscos

1. A mesa do tutorial do Truco pode não parar de distribuir cartas: o spike decide o host antes de qualquer trabalho visual.
2. O clique em carta precisa de colisão de visibilidade no mesh da carta.
3. Sair no meio da partida (Esc → sair, F10) precisa parar tudo sem erro.
4. Rodar o tutorial do Truco pode mexer no progresso salvo: faça backup dos saves antes.
