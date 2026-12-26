# Minefinity — notas de auditoria (Frutuoso HUB)

PlaceId `120657257260499` · PlaceVersion 28 · cliente auditado: `Noliarzs` (Level 10, Prestige 0).
Tudo abaixo foi confirmado ao vivo no cliente, com teste real. O que não foi testado está marcado como NÃO TESTADO.

## Rede
- Não há RemoteEvents individuais: tudo passa por um Blink em `ReplicatedStorage.BLINK_RELIABLE_REMOTE`.
- `require(game.ReplicatedStorage.Shared.Network.Client)` devolve a tabela viva `Net`:
  - `.fire(...)` = eventos cliente→servidor; `.on(cb)` = eventos servidor→cliente (o callback recebe buffer cru do Blink).
  - Eventos úteis: `Teleport`, `Dig`, `DigHeld`, `OpenSellBox`, `CloseSellBox`, `Moves`, `BuyLevels`,
    `BuyUpgrade`, `RedeemCode`, `OpenEnchant`, `EnchantAttempt`, `ClaimQuest`, `HandIn`, `Prestige`, `Rewind`,
    `StallBuy`, `StallSell`, `PurseMove`, `Debug*` (bloqueados no servidor).
- Dig: `Net.Dig.fire(seq, { {kind="Start", index=..., ticks=0}, {kind="Finish", index=..., ticks=N} , ... })`.
  O cliente mantém `seq` incremental e envia `Start` -> `Finish` (ticks do cliente, 20 Hz).

## Sistemas e módulos compartilhados (require no cliente)
- `Shared.PlayerState`, `Shared.Economy`, `Shared.Upgrades`, `Shared.UpgradeData`, `Shared.Pickaxe`, `Shared.PickaxePrice`,
  `Shared.EnchantTable`, `Shared.EnchantLevels`, `Shared.QuestState`, `Shared.QuestView`, `Shared.SideQuests`,
  `Shared.Spots`, `Shared.Mining.*` (Constants, Grid, BlockTable, DigState, DigProgress, BreakFormula, MineState, MineVolume, MineArea, ItemTable).
- `Shared.Mining.Constants`: `BLOCK_SIZE = 4`, `WORLD_BOX = 100x100x100`, `TICK_RATE = 20`, `REACH_BLOCKS = 4.5`,
  `MAX_BREAKS_PER_TICK = 1`, `PICKAXE_BASE_SPEED = 5`.
- `Shared.Economy.levelCost(levelOwned, prestige)` = custo em Cash do próximo nível.
  Confirmado contra o jogo: `levelCost(8,0) = 95`, `levelCost(9,0) = 105`, `levelCost(10,0) = 115`, `levelCost(11,0) = 120`.
  As duas compras reais de teste (Level 8→9 e 9→10) custaram exatamente 95 e 105.
- `Shared.Upgrades`: upgrades custam **Gems** (não Cash). `UpgradeData.upgrades`: id 1 Inventory Row (custos 1,2,3,4),
  id 5 +1 Vault (10..100), id 12 Pickup Filter (20), id 36 Walkspeed (20..600), id 2/3/4 Mine Width/Length/Depth, etc.
  `Net.BuyUpgrade.fire(id, seenLevel, requestNumber)` (via `PredictedUpgrades.buy`). NÃO TESTADO com sucesso (tentativa com id 1, seen 0 foi recusada).

## Teleportes (VALIDADO)
`Net.Teleport.fire("Mine" | "Sell" | "Enchant" | "Plot" | "PlotSearch" | "Spawn")`.
Destinos fora da lista são ignorados (`"__admin__"` não moveu). Posições observadas:
- Mine: `-136, 2.998, 3` (plataforma fora da mina; andar para dentro)
- Sell: `-71.98, 2.998, -46` (SellSpot em `-65.98, 2, -46`, prompt "Sell" tecla F, MaxActivationDistance 14)
- Enchant: `-72, 2.998, -90`
- Plot: `-260, 2.998, -328`
- PlotSearch: `-136, 2.998, -268`
- Spawn: `-136, 2.998, -52`

## Auto Mine (VALIDADO)
- O jogo minera com clique esquerdo segurado enquanto o cursor está sobre um bloco.
- Câmera programática: `workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable` e
  `cam.CFrame = CFrame.lookAt(headPos, blockPos)`; depois `VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, PlayerGui, 1)`
  (x,y = centro do viewport, `400, 299` num viewport `800x599`).
- Teste real: `Net.Dig.fire` observado: `seq 368 Start:681`, `369 Finish:681:7`, `370 Start:682`, `371 Finish:682:7`,
  `372 Start:601`, `373 Finish:601:7`, `374 Start:602` em 1,3 s. O cliente re-mira sozinho os próximos blocos enquanto o clique fica segurado.
- O alvo pode ser escolhido pelos `BasePart` de `workspace.MineCollision` (posições válidas têm `Position.Y > -9000`;
  fora da área ficam em `0, 100000, 0`). Limite do servidor: `REACH_BLOCKS = 4.5` (18 studs).
- Pegadinha: com um menu do jogo aberto (Upgrades/Sell etc.) o clique é capturado pela UI e não minera
  (TargetHighlight continua aparecendo, mas não sai Dig). Fechar o menu resolveu na hora.
- Alvo da câmera validado: `(-134, -2, 32)` a partir de `(-136, 2.998, 31.03)`; blocos quebrados em sequência:
  `680 -> 599 -> 518` (x, y) etc.
- Sem alvo ao alcance: soltar o clique e avisar. Andar para dentro da mina via `Humanoid:MoveTo(-136, 2, 32)`
  funcionou (Teleport Mine deixa em `z = 3`; a mina começa em `z = 18`).

## Auto Sell (VALIDADO de ponta a ponta)
Fluxo:
1. `Net.Teleport.fire("Sell")`; esperar chegar.
2. Prompt `Workspace.Hub.SellSpot.ProximityPrompt` ("Sell", F). Ele só fica `Enabled = true` quando há item vendável na mochila.
3. Abrir com `VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.F, false, PlayerGui)` e depois `false`.
4. No menu aberto (ScreenGui `Game`): `ImageButton` `MoveAll` e `TextButton` `Sell` (texto "Sell").
   `firesignal(botao.Activated)` em `MoveAll` (move materiais da mochila para a caixa) e depois em `Sell`.
5. Fechar com o `ImageButton` `Close` do menu (ou `Net.CloseSellBox.fire()`).
Teste real: Cash `$47.50 -> $66.00` (+$18.50) depois de `MoveAll` + `Sell`; segundo teste automatizado (F via VIM)
Cash `$66.00 -> $68.00` (+$2.00) com itens minerados por câmera + VIM.
- `Net.OpenSellBox.fire()` sozinho NÃO abriu o menu no teste; o que abriu foi o F (prompt).
- O menu Sell só aceita materiais (`Economy.isSellable`, `kind == "material"`).

## Levels (VALIDADO)
- `Net.BuyLevels.fire(arg)` recebe um enum **string**: `"One"`, `"Ten"` ou `"Max"` (passar número como `0`
  dispara `Unexpected enum: 0, expected one of "One" or "Ten" or "Max"` no validador do cliente).
- Validado com `"One"` no script: comprou exatamente 1 nível pagando `Economy.levelCost(level, prestige)`
  (ex.: Level 12→13 por $130; `levelCost(10,0)=115`, `levelCost(11,0)=120`, `levelCost(12,0)=130`).
- Automação: ler `leaderstats` (Cash formatado `"$66.00"`, Gems, Level, Prestige), calcular
  `Economy.levelCost(level, prestige)` e chamar `Net.BuyLevels.fire("One")` quando `cash >= custo + reserva`.
  O script faz isso no loop de `Auto Buy Levels` (validado: 1 compra, `levelsBought=1`, level 12→13).

## Codes (VALIDADO)
- `Net.RedeemCode.fire("Minefinity")` → Gems 1 → 16 (+15).
- `Net.RedeemCode.fire("MerryMinemas")` → Gems 16 → 46 (+30).
- `Net.RedeemCode.fire("XMAS")` → sem mudança de Cash/Gems/Level (pode ter dado outro item/boost; código é citado no anúncio do jogo).
- Anúncio no jogo: "Winter event until Jan 10th! Use codes MerryMinemas and XMAS".
- `Net.CodeRewarded` / `Net.RedeemResult` existem (callbacks recebem buffer cru).

## Debug/exploits (VALIDADO QUE ESTÃO BLOQUEADOS)
- `Net.DebugSetGems.fire(1/5/-1)`, `Net.DebugSetCash.fire(100/-1)` → sem efeito.
- `Shared.DebugAccess`: `DEBUG_USER_IDS = {38701115, 1628878}`; `allows(x)` retorna `true` para `x < 0`
  (falha lógica do módulo; hoje inútil porque o servidor usa o UserId real e nossos testes foram recusados).
- `Net.Dig.fire` com sequência errada (1..4, 358..359) e `Finish` sem `Start` foram ignorados; sem insta-break confirmado.
- `Net.BuyLevels.fire(0)` e `(-1)` não deram vantagem (só compra nível normal).
- `WipeProfile` existe no cliente mas só é disparado em `Env.isTest`; NÃO testado (apagaria o save).

## Script V0.1 — `games/minefinity.lua` (VALIDADO AO VIVO)
Estrutura Frutuoso HUB + UIKit. Abas: Farm (Auto Mine, Auto Sell + intervalo + Sell Now, Redeem Codes;
Levels: Auto Buy Levels + Keep Cash + Buy 1 Level) · Teleport (Mine/Sell/Enchant/Plot/Spawn) · Status ·
Config (Menu/Interface/SaveManager/Theme).
- Auto Mine: mira no bloco válido mais próximo de `Workspace.MineCollision` (dentro de 16,5 studs, `dxz >= 3,5`),
  põe a câmera em `Scriptable` lookAt(cabeça, bloco), esconde a janela do HUB (`Library:Toggle(false)`) quando
  o centro da tela está coberto e segura o clique esquerdo via VIM. Se não está na mina, teleporta e anda até
  `z >= 25`. Teste: 62 Dig em 12 s; 238 Dig em 36 s com ciclos de venda.
- Reabrir a UI com RightControl durante o Auto Mine pausa (`Close UI to resume`) e retoma ao fechar.
- Auto Sell: a cada `Sell Every` segundos (15–240 s), com Auto Mine ligado (ou já na mina), para o mine,
  teleporta Sell, abre com F (VIM), MoveAll + Sell via `firesignal(Activated)`, fecha, volta pra mina e retoma.
  Testes: Sell Now -> Cash $68.00 -> $111.50 (+$43.50); ciclo automático completo (sales 3, cashGain $133).
- Auto Buy Levels: com `Keep Cash`; teste real comprou 1 nível (12→13) e marcou `levelsBought=1` só com `"One"`.
- Redeem Codes: botão dispara `Minefinity`, `MerryMinemas`, `XMAS` (com trava de 5 s). Já resgatados na conta.
- Headless: `FrutuosoMinefinityState > FrutuosoMinefinityControl` com Status/Start/Stop/Configure/Fire/Unload.
- Unload testado: ScreenGui some, câmera volta a `Custom`, sem erros no console (`get_console_output problems` vazio).

## NÃO TESTADO / pendências
- `ClaimQuest` / `HandIn` / `HandInSideQuest`: assinaturas conhecidas (`ClaimQuest.fire("Daily"/"Weekly", id)`), sem teste de claim real.
- `EnchantAttempt` / `OpenEnchant` / `AddEnchantSlot` / `RemoveEnchant`, `Prestige`, `Rewind`, `OpenVault`, `PurseMove`.
- `StallBuy` (o cliente envia `{id, currency, price, count}` — preço vem do cliente; testar se o servidor valida pelo id).
- `Upgrades` via `BuyUpgrade` (ver acima; precisa descobrir o `seenLevel` real e o custo em Gems).
- `Trade*`, `PlotGrow`, `UsePerkVoucher`, `ResolvePerk`.

## Estado da conta após a auditoria + testes do script
Cash `$132.50`, Gems `54`, Level `13`, Prestige `0` (começou com Cash $82.50, Gems 1, Level 8).
Ganhos: $18.50 + $2.00 + $43.50 + vendas do ciclo automático; +45 Gems de códigos; gemas extras de mineração.
Gastos: níveis comprados em testes reais (8→9 $95, 9→10 $105, 10→11 $115, 11→12 $120, 12→13 $130).
O saldo atual reflete tudo isso.
