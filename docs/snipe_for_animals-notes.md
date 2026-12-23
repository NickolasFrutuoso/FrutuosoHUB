# Snipe For Animals — notas do script

Place 134649509355224 · universe 10776692342 · "Snipe For Animals" · Marde Studios ·
placeVersion 1145 (21/12/2026) · 264M visits · 4.9M favoritos · 180k jogando · 6 jogadores/servidor.

Script: `games/snipe_for_animals.lua` (63 KB) · Dispatcher: place `134649509355224` →
`…/dl/games/snipe_for_animals.lua` · UI `FrutuosoHUB` · estado `FrutuosoSnipeState` →
`FrutuosoSnipeControl` (Status / Configure / Start / Stop / Fire / Unload) · prefs
`FrutuosoSnipe/prefs.json`.
Tabs: Farm · Upgrades · Pets · Rewards · Exploits · Player · Config.

## Mecânica confirmada ao vivo

- 103 remotes em `ReplicatedStorage.Remotes`. Rede de jogo: `ShotFx`, `HerdShoot`, `HerdRefused`,
  `HerdKill`, `HerdWatch`, `HerdList`, `HerdSpawn`, `ShotTarget`, `GunShopBuy`, `GunShopEquip`,
  `GunShopResult`, `FarmUpgrade`, `AfkUpgrade`, `AfkBoost`, `AfkLeave`, `ClaimTrail`, `EquipTrail`,
  `FreeChestClaim`, `OfflineEarnings`, `RedeemCode`, `EventClaim`, `EggAction`.
- Matar: `ShotFx:FireServer(pos)` + `HerdShoot:FireServer(HerdId, lucky, tostring(seq))`.
  Só é aceito com o personagem na linha de tiro (part `Workspace.Spawn.Part`, tag `ScopeZone`,
  z≈24) e o Scope ativo (`Scope.enter({yaw,pitch,introDelay})`; entra sozinho ao entrar na zona).
  Animais = `workspace.HerdView` (Model com atributo `HerdId` + filho `Hitbox`).
- `HerdKill.OnClientEvent(herdId, userId, animalName, scale, mutation, ...)`.
- `HerdRefused.OnClientEvent(herdId, "Wait")` — recusas:
  * tiro fora do alcance (`ScopeReach.edge`, ex.: edge=185 → z>185 recusado);
  * cadência rápida (< ~0.3 s) → recusado;
  * logo após um abate existe um **kill-lock de ~5 s** (Herd.KillLock=4 no módulo; medido ~5 s) —
    todos os tiros nesse intervalo voltam "Wait";
  * animal já abatido (modelo fantasma no cliente) continua "Wait" para sempre → marcar como morto.
- Alcance: `ScopeReach.edge(zoomOf(player))`; sobe com `ScopePoints`/`Range` (treino no dummy e abates).
- Economia: `leaderstats.Range` e `Earning` ("$N/s"); dinheiro em `Player:GetAttribute("Money")`.
- Pets: `require(PlayerScripts.Client.Inventory)` → `state.Pets` {Id, Animal, Cash, Sell, Scale,
  Mutation, Equipped} e `state.Equipped`; `Inventory.send(action, id)` →
  `EggAction:FireServer(action, id)` com `"Equip"`, `"Unequip"`, `"EquipBest"`, `"Sell"`, `"SellAll"`.
  Capacidade da pen: `Eggs.penHolds(FarmLevel)` (8 no nível 1, 10 no nível 2, ...).
- Armas: `GunShop.ById` (Id, Name, Price, Order) / `GunShop.Guns` (22 armas, 0 → 2e21);
  `GunShopBuy:FireServer(id)` e `GunShopEquip:FireServer(id)` — o resultado vem em
  `GunShopResult.OnClientEvent({Ok=bool, Text=...})`. **O servidor exige estar no balcão**:
  sem isso responde `{Ok=false, Text="Walk up to the shop!"}`; balcão = part com tag `GunShopPad`
  (`Workspace.Spawn.GunShop.GunShopPad`, (-76.5, 0.9, 9)). Depois de visitar o balcão a compra
  vale por alguns segundos (dá para teleportar de volta e comprar).
- Farm: modelo do dono em `workspace.Farms` (`Owner == UserId`, `Level`, `MaxLevel=6`,
  `AreaSize`, `Area` CFrame); `Farm.Prices = {2:20000, 3:4e7, 4:5e10, 5:3e13, 6:1e16}`;
  `FarmUpgrade:FireServer()` sem argumentos, com o personagem no painel `Upgrade.Screen`.
  Upgrade sobe a capacidade da pen (`Eggs.penHolds`).
- Dummy/AFK: `workspace.AfkStations[UserId]` (atributos `Origin` CFrame, `Active`, `Gain`, `Level`,
  `Owner`); `AfkStation.Levels[1..34] = {Price, Points, Name}` (1 Wood grátis, 2 Straw 1500, 3 Stone
  5000, 4 Cactus 15000, 5 Knight 60000, 6 Pirate 250000 ...); `AfkUpgrade:FireServer(nextLevel)` com o
  personagem no pad (Origin) → sobe `AfkTargetLevel`; `AfkLeave:FireServer()` sai do treino.
  Ficar no pad marca `AfkTraining=true` (impede o Scope: "LEAVE TRAINING FIRST").
- Trails: `AnimalIndex.claimable(player)` → mapa stageName→bool; `ClaimTrail:FireServer(stage)`;
  `EquipTrail:FireServer(stage)` (ou `""` para tirar); `AnimalIndex.trail(player)` = trail equipada.
- Free chest: `FreeChestClaim:FireServer()` (Config.FreeChest.Minutes=10, Multiplier=2).
- Offline: `OfflineEarnings:FireServer("ask")` / `("claim")`.
- Códigos: `RedeemCode:InvokeServer(texto)`.
- Tutorial: `Tutorial.Step {Shoot=1, Place=2, Dummy=3, Train=4, Leave=5, Gun=6, ShootAgain=7, Done=8}`;
  é client-side e bloqueia abates até o passo "ShootAgain" (tinha tutorial=1 → abates não contavam).
  A cada passo o jogo cobra uma ação (colocar pet, comprar dummy, treinar, sair, comprar arma, matar de novo).
- Adversário: `AdminRoles:InvokeServer()` = false para o jogador; remotes `Dev*` são de dev.

## Exploits testados (todos honestos)

| Teste | Resultado |
|---|---|
| `HerdShoot` com `seq` forjado / salto de número | ignorado; pairado por `ShotFx`+`seq` crescente |
| Tiro além do alcance (z > edge, ex. z=264 com edge=185) | **recusado** `HerdRefused "Wait"` |
| Cadência < 0.3 s (6 tiros em 0.09 s) | **recusado** ("Wait"); 5/6 recusados |
| `lucky=true` sem ticket (`LuckySnipes` = nil) | sem efeito (pet normal, nenhum ticket consumido) |
| `ShotTarget:FireServer(part, pos)` direto (alvo de rift) | sem abate; o caminho de animal é `HerdShoot` |
| `Act`-like `DevFreeGuns` / `DevSetStat` | não testado: `AdminRoles=false`, remotes de dev |
| Comprar arma longe do balcão | **recusado** ("Walk up to the shop!") |
| `Act("upgrade")` de menu (fora do painel) | não existe aqui; upgrades são FarmUpgrade/AfkUpgrade |

Conclusão: não há furo client-side útil no tiro — o servidor valida alcance, cadência, kill-lock,
tutorial e proximidade. O ganho vem de automatizar o fluxo legítimo: entrar na linha, dar scope,
atirar no ritmo do kill-lock (~5.2 s), vender/equipar pets, comprar arma no balcão, subir farm no
painel e dummy no pad, e coletar trails/chest/offline.

## O que o script faz

- **Farm**: Auto Snipe (mira por `ScopeReach.edge`, alvo Near/Far), Auto Scope (teleporta para a
  linha + `Scope.enter`), Leave AFK, delay configurável (0.3–3 s), contadores de tiros/kills/recusas.
  Filtra ids mortos (HerdKill), recentes (4.5 s), recusados (3.5 s) e respeita o kill-lock (5.2 s).
- **Upgrades**: Auto Gun (teleporta ao `GunShopPad`, compra a próxima arma por preço e equipa a
  melhor), Auto Upgrade Farm (teleporta ao painel, `FarmUpgrade`), Auto Upgrade Dummy (teleporta ao
  pad, `AfkUpgrade`, sai com `AfkLeave`), botões Buy Gun / Equip Best / Upgrade Farm / Upgrade Dummy.
- **Pets**: Auto Equip Best (quando um pet não equipado rende mais que o pior equipado),
  Auto Sell Extras (vende os não equipados mais fracos quando passa da capacidade da pen),
  botões Equip Best / Sell Extras / Sell Unequipped / Sell All.
- **Rewards**: Auto Trails (claim + equipa a melhor), Auto Free Chest (60 s), Auto Offline Claim,
  Redeem com input de código.
- **Exploits**: toggles de Lucky Snipe (só gasta se `LuckySnipes > 0`) + botões de teste ao vivo
  (Test Cadence / Test Range / Test Lucky / Test All) com o resultado na tela.
- **Player**: Anti AFK, Auto AFK Train (fica no pad), Speed/Jump, teleportes (linha, farm, estação).
- **Config**: prefs em `FrutuosoSnipe/prefs.json`, Save, Reload UI, Unload, copiar URL do script.

## Auto Snipe refeito (v0.2)

O que estava errado na v0.1:
- mira só por proximidade (Near) e sem noção de raridade;
- marcava bichos como "mortos" para sempre (perdia alvos bons);
- ignorava que o rebanho é **compartilhado** e que o "Wait" é transitório;
- não calculava a parede/alcance do zoom atual nem mostrava arma/alcance.

Como o jogo funciona de verdade (medido ao vivo):
- Você vai na linha (`Workspace.Spawn.Part`, tag `ScopeZone`) e o Scope entra sozinho.
- A **parede MAX RANGE** fica em `ScopeReach.edge(ScopeZoom)`. O alcance cresce com o stat
  `Range`/`ScopePoints` pelo `GunVisuals.Scope.Ladder` (ex.: 324 pontos → zoom 4,18 → parede em
  z≈188). A **arma** não muda o alcance: ela dá `Dice` (mutação/tamanho do bicho) e a lente; o
  script equipa a melhor arma e compra a próxima sozinho.
- Bichos **passam** em 3 faixas (`HerdView`, 77 surgem e 37 saem em 16 s). Cada um tem tier
  (`Common..Event`, rank em `Eggs.TierRank`) e stage (`AnimalIndex.stages()` → 200 bichos).
- Tiro: `ShotFx:FireServer(hitbox.Pos)` + `HerdShoot:FireServer(HerdId, lucky, tostring(seq))`.
  O servidor responde `HerdKill(id, userId, nome, escala, mutação, ...)` ou
  `HerdRefused(id, "Wait")`.
- `Wait` é **transitório** (kill-lock do rebanho — `Herd.KillLock = 4`, medido ~5–6 s — e cooldown
  de 0,3 s). Alguns ids recusados são "fantasmas" (bicho já abatido/inalcançável) e continuam
  recusando até sair do HerdView.

Como o novo Auto Snipe funciona:
- fase `scoping`: teleporta para a linha, entra no Scope, reentra se cair;
- fase `kill lock`: depois de cada abate espera 6,6 s (sem desperdiçar tiros);
- fase `waiting`: entre 6 e 30 bichos na tela, escolhe o alvo por **raridade** (Rarity), Near ou Far,
  respeitando o filtro "Min Tier" (Any / Uncommon+ / Rare+ / Epic+ / Legendary+) e o alcance
  `edge - 5` (atrás da parede o tiro é recusado);
- recusa: pausa 0,85 s, marca o id como fantasma se foi fora da janela de lock e escolhe outro;
- `HerdKill`: conta o abate, mostra "Last catch" com tier e mutação e inicia o kill-lock;
- Status mostra: Phase, Target, Shots, Kills, Refused, Reach (`z` da parede + zoom), Gun,
  Last catch, Income, Message; tiles: Cash, Range, Pets.
- Testes ao vivo: 45 s → 12 tiros, 7 abates (7 pets), 3 recusas; antes 16 tiros / 8 abates / 8 recusas.

## Testes ao vivo (cliente Real, conta de teste, 21/12/2026)

- Carregamento via `loadstring` e via Dispatcher real (`/dl/Dispatcher.lua`) → `control=true`, janela
  `FrutuosoHUB` com 7 abas, sem `loopErr`.
- 45 s de auto snipe: 16 tiros, 8 kills, 8 recusas, 8 pets pegos; dinheiro 164k → 258k.
- Compras automáticas: armas 1→5 (Thumper 2000, Prairie Lever 25000, Talon 300000) e `GunId=5`;
  dummy nível 2→3; farm nível 1→2 (20000). Pets vendidos: 8.
- Botões de exploit: `Test Cadence` = "refused 6/5", `Test Range` = "refused 3/3".
