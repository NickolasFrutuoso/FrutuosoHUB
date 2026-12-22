# Grow Wings! — notas do jogo (place 135213262003668)

Universe 10775233577 · criador Scute Studios · PlaceVersion medido: 2708 (21/12/2026)
Script do Frutuoso HUB: `games/grow_wings.lua` (v0.1)

## Estrutura

- `ReplicatedStorage.GrowWings`
  - `Shared.Config` — `Species`, `Rarities` (Order: Common 1, Uncommon 2, Rare 3, Epic 4,
    Legendary 5, Mythic 6, Cosmic 7, Secret 8, Exclusive 8.5, Eternal 9, Divine 10, Ethereal 11),
    `Stages` (custo de Feathers por estágio de asa), `PetIncome(S, Z, M)`, `CatchGuard`,
    `Pets` (CatchTolerance 5, InventoryCapacity 200, RespawnMin 4, RespawnMax 9),
    `TutorialBird`, `CatchRadiusFor`, `BumpRadiusFor`.
  - `Shared.Util` — `UpgradeCost(kind, nivel)`; `Upgrade` kinds: `Training`, `Pens`, `Trampoline`.
  - `Client.Store` — `Snapshot` (Pets, Pen, PenSlots, Roost, Upgrades, Stats, Daily, Gifts,
    Passes, Boosts, Equipped, InventoryCap), `Local` (Altitude, Mode, Airspace...), `Remote(name)`.
  - `Client.PetRender` — cria `workspace.GWClientPets` (Folder local) e renderiza os bichos.
    `PetRender.Start()` recria a pasta (usado pelo Auto Fix Render).
  - `Client.Feathers` — `NestPosition()`, `TryGrow()`.
  - `Client.Flight` — `Launch`, `Hover`, `Drop`, `UseAbility`, `TakeoffMinStamina`...
- `ReplicatedStorage.GrowWings.Remotes` (54 remotes):
  - `Catch` (E) `FireServer(petId)` — cliente dispara sozinho ao encostar no bicho.
  - `Molt` (E) — cresce as asas (Stage) gastando Feathers.
  - `Upgrade` (F) `InvokeServer(kind)` → true/false.
  - `PetAction` (F) `InvokeServer("Pen"|"Store"|"Sell", id[, slot])` → (ok, msg). Exige
    `FlightState == "Grounded"`.
  - `ClaimDaily`, `ClaimGift`, `SkyTree`, `EventPrompt("Claim")`, `FreePet("Check"|"Claim")`,
    `IndexClaim`, `RedeemCode(code)` — RemoteFunctions, retornam true quando resgatam.
  - `GoNest`, `Ability`, `Bat`, `Fusion`... (não usados no script).

## Bichos

- Selvagens: modelos em `workspace.GWClientPets` com nome `w<numero>` — **o nome É o Id** —
  e atributos `Species`, `Size`, `Mutation`.
- Capturados: Id `p<numero>` (Snapshot.Pets: `{Id, S, Z, M, T, ...}`).
- O cliente renderiza só a camada perto do jogador: no ninho aparecem ~140 bichos baixos
  (Y de 1 a ~800, maioria < 120); no céu (Y 4000–7000) aparecem os bichos do céu.
- `Snapshot.Stats.Catches` é o contador real de capturas (usado pelo script).

## CatchGuard (anti-cheat do servidor)

Lido em `Shared.Config.CatchGuard`:

- `Enforce = true`, `Kick = true`, `KickStrikes = 3` em `StrikeSeconds = 30`,
  `MinRarity = "Cosmic"` (Order 7): teleportar para bicho **Cosmic ou acima** = strike e
  kick com a mensagem "You were removed for teleporting to rare pets...". Até Mythic (6) é liberado.
- `RefuseNotice = "It slipped out of your grip! Try again in a minute."`, `RefusalSaveGap = 60`:
  depois de uma recusa o servidor segura as capturas (~1 min).
- `Pad = 60`, `TrustRadius = 100`, `TrustSeconds = 8`, `TaintUp = 150`, `TaintHealUp = 600`:
  validação de distância/latência ("taint") — disparar `Catch:FireServer` na mão, logo após um
  teleporte, é recusado (o servidor ainda acha que você está no lugar antigo).
- `Exhausted` (Stamina 0): não captura e o servidor devolve o jogador para o ninho.

## Como o script captura (modo ímã)

1. Escolhe bicho selvagem com `Order <= limite seguro` (Mythic por padrão) e `Y <= Max Height`
   (padrão 120) — os bichos altos/do céu são rápidos demais e escapam.
2. Teleporta em cima do bicho (`root.CFrame = pet.Position + (0,-1,0)`) e **fica colado**,
   re-pivotando a cada ~0.18s por até ~2.4s. Quem dispara o `Catch` é o **próprio cliente**
   (`PetRender`), que passa na validação do servidor; o executor nunca chama `Catch:FireServer`.
3. Quando captura, o jogo guarda na mochila; se estiver na zona do ninho vai direto pro banco.
   Se ficar "carregando", o script teleporta pro ninho (`Feathers.NestPosition()`) e espera recolher.
4. Sem bicho baixo disponível → espera (`sem bicho`), sem insistir.
5. Stamina baixa (<15%) ou `Exhausted` → descansa no ninho até `Grounded` e stamina >= 35%.
6. `GWClientPets` sumiu (cliente perdeu o render depois de um "rescue" por exaustão) →
   `Client.PetRender.Start()` restaura (botão/toggle "Auto Fix Render", máx. 10 vezes).

Medido ao vivo: **~0.6 captura/s** (18 capturas em 30 s, 0 misses) com `Max Height 120` e
`Target: Rarity`; 5/5 no teste manual do ímã. Com `Max Height 600` ou alvos do céu a taxa
cai para ~0 (bichos escapam).

## Economia (tudo verificado ao vivo)

- `Molt:FireServer()` — gasta `Config.Stages[Stage+1].Cost` Feathers (Stage 4→5 = 100,
  5→6 = 900, 6→7 = 6000, 7→8 = 22000...) e cresce Growth. Só com `CarryingPetId == ""`.
- `Upgrade:InvokeServer("Training" | "Pens" | "Trampoline")` — `TrainingLevel`, `PenLevel`,
  `TrampolineLevel`; custos por `Util.UpgradeCost` (ex.: Training 1→2 = 1000; Trampoline 4 = 12M,
  retornou false = nível máximo).
- `PetAction:InvokeServer("Pen", id)` — coloca no primeiro slot livre; `("Pen", id, slot)` troca
  o bicho do slot (testado: trocou `p9` por `p13` no slot 5, IncomePerSec subiu);
  `("Sell", id)` vende (Pigeon $30, refund = 30 s de renda).
- `PenSlots` cresce com `Pens` (3 → 5 → 7 → 9...). Inventário limitado a 200 bichos.
- `PetIncome(S, Z, M)` dá a renda por segundo de cada bicho (ThunderBat ~$240K/s).

## Abas do script (v0.2)

- **Farm** — Auto Catch (ímã), Auto Deposit, Teleport to Pet, Target (Rarity/Near), **Rarity**
  (Any / Common / Uncommon / Rare / Epic / Legendary / Mythic — escolhe a raridade exata; Any = tudo
  até Mythic), Delay, Max Height, Cooldown, **Auto Climb**, Auto Fix Render, botões Catch Now /
  Go to Nest; status: Cash, Stage, Wilds, Phase, Target, Tries, Caught, Misses, Deposits, Carrying,
  Molt, Cooldown, **Reach** (Y máximo do alvo agora), **Rest** (ilha/ninho onde está descansando),
  Message. A aba Exploits foi removida (pedido do usuário).
- **Upgrades** — Auto Training / Pens / Trampoline + botões de compra + níveis e próximos custos.
- **Pets** — Auto Pen Best, Auto Sell Weak, Sell Up To (raridade), Sell Below ($/s).
- **Rewards** — Auto Claim All, Auto Grow Wings (Molt), Redeem code.
- **Player** — Anti AFK, teleportes, status de voo/stamina/stage/tutorial.
- **Config** — Save/Reload UI/Unload/Rejoin/Copy Script URL.

Controle headless: `ScreenGui FrutuosoGrowWingsState` → `BindableFunction FrutuosoGrowWingsControl`
(`Status`, `Configure`, `Start`, `Stop`, `Fire` com `catch|gonest|molt|upgrade|upgradetraining|upgradepens|upgradetramp|pen|claims|rejoin|code<txt>`, `Unload`).
Debug: `getgenv().__frutuosoGrowWingsDebug = {RX, S, ui}`. Prefs: `FrutuosoGrowWings/prefs.json`.

## v0.2 — farm revisado, raridade e ilhas do céu

**Stamina / altura (medido ao vivo)**
- `Config.Flight.FreeClimbMargin = 60`, `FreeClimbShare = 0.5`, `ClimbCostPerStud = 1.667`;
  `Config.Stamina.FullRecoverySeconds = 3` (parado no chão/ilha enche em ~3 s).
- `Config.FreeClimbCap(Y)` = teto de subida grátis (Y + margem até o próximo tier).
  Pular muito acima dele deixa a stamina **negativa** na hora (teste: de Y 582 para 900 →
  206k → 16k, vira `Exhausted` e o servidor devolve o jogador ao ninho). Por isso o alvo é
  limitado por `reachCap`: `FreeClimbCap(âncora) + 55`, com teto absoluto `TARGET_MAX_Y = 520`.
- A **âncora** (`S.anchorY`) é o último Y com `FlightState == "Grounded"` — não a posição atual.
  Sem isso cada captura em altura aumentava o alcance e o script escalava até o céu (bichos
  rápidos, 0 capturas, stamina zerada).
- **Ilhas do céu**: `workspace.GrowWingsWorld.Islands` (31 modelos) com `SurfaceType="Rest"` e
  `Tier` 1..5 (Y do topo: T1 ≈ 85-93, T2 ≈ 162-176, T3 ≈ 314-327, T4 ≈ 571-590, T5 ≈ 910-945).
  Ponto de pouso = maior peça chamada `Top` (+3 studs). Pousar ali dá `Grounded` e recupera a
  stamina. Ao descansar (stamina < 15% ou `Exhausted`) o script pousa na ilha Rest mais próxima
  alcançável (`dy <= 100` acima, `>= -900` abaixo; TheRoost e ChristmasIsland ignoradas); com
  stamina negativa/`Exhausted` vai para o ninho (o servidor puxa de volta se você tentar subir).
- **Auto Climb**: com raridade escolhida e nenhum bicho dela no alcance, o script pula para a
  próxima ilha Rest alcançável (`reachCap(150)`, teto `HOP_MAX_Y = 340`) até achar a raridade —
  T1 → T2 → T3. Ex.: `Rarity = Rare` sobe sozinho para T2/T3 e captura (4 Rares em 40 s, 0-2 misses).
- Acima de ~500 studs os bichos do céu são rápidos demais para o ímã (muitos misses) — daí o teto.

**Outros bugs corrigidos**
- Inventário cheio (200/200) fazia o ímã tentar para sempre (tries/misses subindo, 0 capturas):
  agora para em `inventario cheio` e pede Auto Sell (com Auto Sell ligado ele vende e volta a capturar).
- Preferência `teleport` salva como false (bug de SetValue em toggle) deixava o farm em `sem bicho`:
  corrigido com a guarda `S._applying`; prefs agora só salvam com `S.alive`.
- `RX.islandSpots` quebrava com cache de Vector3 (`spot.Position`); corrigido.

Números v0.2 (ao vivo, mesma sessão): Any 15 capturas em 25 s (4 misses, stamina 100%);
Any 23 em 40 s (0 misses); Rare 4 em 40 s com subida automática de ilhas; 5/5 no teste manual do ímã.


## v0.3 — Auto Sell, árvore de habilidades (auto buy), Gift/Index (auto collect) e bichos parados

**Auto Sell (limite de pets: inventário 200)**
- O botão deixou de depender do filtro `$/s`: agora vende também quando o inventário está chegando
  no limite. Novos controles na aba Pets: `Sell Up To` (raridade máxima que pode ser vendida),
  `Sell Below` ($/s) e `Keep Free` (slots que devem ficar livres, padrão 8).
- Regra: vende pet fora do pen, **não marcado como favorito (`L == true`)**, com raridade <= `Sell Up To`
  e (`income < Sell Below` OU `#Pets >= InventoryCap - Keep Free`). Quando o inventário está cheio a
  venda tem prioridade e o intervalo cai para 0,45 s (~2 vendas/s).
- O pen nunca é vendido; o pet de maior `$/s` continua indo para o pen (`Auto Pen`).
- Se não houver candidato (ex.: só sobraram Uncommon/Rare e `Sell Up To = Common`) aparece
  `inventario cheio: suba Sell Up To`. Medido: 12 vendas e 12 capturas em 20 s, pets estável em 189.

**Árvore de habilidades (`Config.SkyTree`) — aba Upgrades**
- `SkyTree.List` = 146 nós: 38 `Spine` (viram `Upgrade(node.Upgrade)`: Training/Pens/Trampoline),
  100 `Branch`, 4 `Cap`, 3 `Bridge` + `Start`. Estado: `T.Owns(node, owned, upgrades)`,
  `T.CanReach(node, owned, upgrades)`, `C.NodHidden`/`C.NodeLockZone(node, BestY)`;
  preço = `T.Price(node, T.CreepFor(node, owned))` (creep encarece nós já comprados).
- Compra: `SkyTree:InvokeServer("Buy", nodeId)` (Kind ~= Spine) ou `Upgrade:InvokeServer(node.Upgrade)`.
- `Auto Buy Tree` (padrão ON): a cada ~0,9 s pega o nó comprável mais barato que o dinheiro paga.
  Aba: tiles Nodes / Bought / Training / Pens, linhas Next Node / Next Cost / Trampoline / Message,
  botões Buy Node, Refresh, Buy Training, Buy Pens, Buy Trampoline, Buy Any Spine.
- Medido: 26 nós comprados em 28 s (TreeOwned 10 → 36), depois para em `$698M` (Extra Talon II)
  quando o dinheiro acaba.

**Presentes (aba de coletas)**
- `Config.PlaytimeGifts` = 8 faixas (1, 3, 6, 10, 15, 20, 30, 45 min); `ClaimGift(i)` exige
  `attr GiftPlaytime >= Minutes*60` e `Snapshot.Gifts.Claimed[tostring(i)]` vazio. Retorna `true, "..."`.
- `Auto Gift` (padrão ON): varre as faixas a cada 3 s e resgata as liberadas. Teste real: 6 faixas
  resgatadas (3→8) — +dinheiro, stamina e boosts.

**Index (coleção)**
- `IndexClaim:InvokeServer("All")` resgata tudo que está pendente (espécies + zonas) e devolve
  `{Species={...}, Zones={...}, Potions, Growth}`; sem nada pendente devolve `nil, "Nothing to claim."`.
- `Auto Index` (padrão ON): chama `"All"` a cada 8 s; linhas Info: `Index Pets` (descobertas) e
  `Index Claims`. Teste real: 15 espécies + 3 zonas (`Puff Layer`, `Meadow Air`, `Low Breeze`).
- `Snapshot.IndexRewards` fica `{}` mesmo depois de resgatar — não usar para calcular pendências.

**Bichos parados x bichos que se mexem (o que o script causou)**
- `Client.PetRender.Start()` cria uma pasta nova `workspace.GWClientPets`; a pasta antiga **fica órfã**
  com os modelos congelados (sem atributo de probe, sem atualização). Eram esses os "pets bugados
  parados". E só os bichos que se mexem podem ser capturados (`Catch` valida no servidor).
- Causa: o script chamava `PetRender.Start()` para curar o render e nunca limpava a pasta antiga;
  chegou a empilhar 2-3 pastas. Pior: **destruir** a pasta antiga deixa os `PetTag` do jogo com
  `Parent` travado (`The Parent property of PetTag is locked, current parent: NULL`) → o `update()`
  do PetRender passa a dar erro todo frame (atributo `LastError` na pasta) e o render morre de vez.
- Correções: (1) `RX.healRender` só chama `PetRender.Start()`, **nunca destrói pasta**;
  (2) `RX.activeBox` escolhe a pasta ativa pela movimentação (amostra 0,15 s; ou attr `ProbeAllMs`),
  não pelo número de filhos; (3) `RX.wilds` mede movimento por bicho (janela 0,35 s, > 0,3 studs) e
  `RX.wildAllowed` só aceita `moving == true` (fantasma nunca é alvo);
  (4) detecção de render morto: todos os bichos parados por > 3 s → `healRender` (máx. 10 curas,
  intervalo 6 s); se não resolver, `Rejoin` pela aba Config.
- Medido depois da correção: 12 capturas em 20 s (0 misses), 24 em 30 s, 2 pastas (1 fantasma + 1
  ativa), `loopErr = nil`.


## v0.4 — Raridades multi escolha (mais raro primeiro), farm de penas no plot, radar do céu e reset de 5 min

**Raridades (multi escolha)**
- Dropdown `Rarities` virou `Multi = true` (Any / Common / Uncommon / Rare / Epic / Legendary / Mythic);
  `S.rarities` = mapa `{ Legendary = true, Mythic = true }`; `RX.normRarities`, `RX.rarityWanted`,
  `RX.rarityText` ("Legendary+Mythic"). "Any" (ou nada) = tudo até Mythic (Cosmic+ continua fora: kick).
- `RX.pickWild` sempre escolhe pelo **mais raro primeiro** (`score = -order*100000 + dist`) — não existe
  mais o dropdown Target/Near. `S.wantCount` = alvos desejados visíveis, `S.wantAbove` = existe alvo
  acima do alcance atual.
- `RX.wildWanted(w)` = movimento + ordem segura + raridade marcada + `y <= RX.maxTargetY()`.

**Altura que dá para alcançar (ilhas Rest)**
- `FreeClimbCap(y) ≈ 1.3*y + 60`; com âncora no topo de uma ilha, `reach = FreeClimbCap(âncora) + 55`.
- As ilhas Rest vão até o Tier 5 (Y ≈ 915). `RX.topIslandY()` anda a corrente de pulos
  (`cap(âncora)+200`) e dá 937; `RX.maxTargetY()` = `FreeClimbCap(topo)+55` → ~1270 (limitado pelo
  slider Max Height, padrão 1200). Medido: pular T4 (582) → T5 (915) custou **0 de stamina** (pousar
  em ilha Rest recupera), então o pulo usa margem 200; `RX.nextHop`/`RX.hopToward` sobem de 1 em 1.
- Bands (Config.World.Bands) por altitude: B4 328-560 (SkyWhale Legendary), B5 588-900
  (ThunderBat Mythic, Hummingbird/Raiju Epic, FeatheredSerpent Secret), B6 930-1478 (Pegasus Mythic).
  B7+ só com âncora acima de 915 — fora do alcance.

**Radar do céu (`Runtime.Pets`)**
- PetRender só desenha a ~700-820 studs; quem está no chão não "vê" o Mythic do band 5.
  `Runtime.Pets` (445 Configurations) tem TODOS: `Species`, `State="Wild"`, `CX/CY/CZ`, `Band`.
  `RX.skyRadar` (cache 0,8 s) + `RX.radarPick` (mais raro primeiro; empate pelo mais baixo) => alvo e
  altura; `RX.anchorFor(y)` = ilha Rest mais baixa que já alcança o bicho; `RX.hopToward` sobe até ela.
  Linha `Radar` no status (ex.: `ThunderBat · Mythic · y 833` ou `— (N na sky)`).
- Medido com Rarities = Legendary+Mythic: achou ThunderBat (Mythic, y 833) pelo radar, subiu
  chão→T2→T3→T4→T5 em ~5 s, capturou e colocou no pen (`swap slot 9: SkyWhale -> ThunderBat`);
  depois, sem alvo, ficou nas penas (+717 penas em 40 s).

**Farm de penas no plot (fallback)**
- Nada desejado no alcance/radar => `Auto Feather` (padrão ON): `workspace.GWFeathers.OutlinedGroup`
  tem modelos `GWFeather` (penas de pen; nascem a cada 70-110 s por pet do pen, PenCap 25) e
  `GWFeatherBeacon` (feixe). Basta chegar a ~9 studs (PenMagnet 9; pickup é automático no servidor).
  `RX.featherStep` teleporta para a pena mais perto (Y+2), cooldown 0,4 s; sem pena no chão, fica no
  ninho (`Feathers.NestPosition`) esperando nascer. Penas do céu (SkyHeap) valem 2,2x (SkyMult).
- `RX.featherCount` soma o delta do attr `Feathers` (linha `Feathers`: `+ganhas · N no chão`).
- Prioridade: `pickWild` (modelo visível) e o radar rodam todo tick (0,06 s) ANTES das penas — bicho
  que aparece (inclusive leva nova pós-reset) puxa o script na hora; penas só quando não há alvo.
- Se o alvo existe mas exige outra altura e não há ilha alcançável, `S.noHopUntil` (8 s) evita ficar
  subindo/descendo; upgrades (árvore) continuam rodando no loop de economia.

**Reset do céu (5 min) — `Config.SkyReset`**
- `Period = 300`, `FogSeconds = 15` (fase ≥ 285 = névoa/reset), `SoonSeconds = 60`
  ("Sky resets in 1 minute!"), `FreshWaveRareBoost = 1.5` (leva nova vem mais rara), `GraceSeconds = 5`.
- `RX.skyInfo()` usa `Config.SkyPhase(workspace:GetServerTimeNow(), Runtime.SkyOffset)` →
  `S.skyEta` (segundos até o reset), `S.skyFog`, `soon`; `RX.skyTick` (loop de economia) detecta a
  troca de ciclo e marca `S.freshUntil = now + 20`, limpa `S.missUntil` e avisa "ceu resetou: nova leva".
- Linha `Sky Reset` no status: `3m 21s`, `soon 0m 45s` ou `FOG 12s`.

Números v0.4 (ao vivo): Legendary+Mythic → ThunderBat Mythic capturado em ~4 s (radar + 4 pulos),
depois 40 s de penas (+717); Epic+Legendary+Mythic → CloudSheep (y 201) e Raiju (y 679) capturados,
0 misses, e volta para as penas; Any → 11 capturas em 20 s (1 miss), 0 erro (`loopErr = nil`).


## v0.5 — Walk para penas, raridades acima de Mythic e o que eram os nomes preto/dourado

**O que apareceu na tela (análise)**
- `Client.Notices.RareSpawn(species, size, bandName, mutation)` anuncia no chat/topo
  "A <NOME na cor da raridade> appeared in The <band>!" toda vez que o servidor gera um pet raro.
  A cor vem de `Config.Rarities[r].Color` (hex):
  - **Secret** (Order 8): cor `0.180,0.180,0.180` = `#2e2e2e` → **preto** (ex.: FeatheredSerpent no
    band 5, Meganeura, Sphinx, RedPanda, FrostOwl na neve, VoidRaven no band 8).
  - **Divine** (Order 10): cor `0.984,1,0` = `#fbf000` → **dourado** (CelestialLong, GalaxyDragon,
    RelicSpinosaur, Narwhal...).
  - Demais acima de Mythic: Cosmic (7, roxo `#4100aa`), Exclusive (8.5, azul, só de evento),
    Eternal (9, magenta `#ff1ef0`), Ethereal (11, branco shimmer).
- Por que o script não pegou: `Config.CatchGuard.MinRarity = "Cosmic"` (Order 7). O script limitava os
  alvos a `safeOrder() = 6` (até Mythic) porque teleportar para Cosmic+ dá **strike** (3 em 30 s =
  kick "You were removed for teleporting to rare pets") e, quando não dá kick, o pet **escapa** com
  "It slipped out of your grip! Try again in a minute." (bloqueia ~60 s).
- Além disso, essas raridades nascem quase sempre em bands altos: no momento do teste o céu tinha
  13 Secret e 154 Cosmic+ (Cosmic 141, Mythic 25...), praticamente todos em Y 1500+ até 11k, fora do
  alcance máximo (~1270 do Tier 5). Exceções de band baixo: FeatheredSerpent (band 5, Y 588-900),
  Meganeura/Sphinx/etc. (eventos).

**Novidades v0.5**
- Lista de raridades completa no dropdown: ... Mythic, Cosmic, Secret, Exclusive, Eternal, Divine,
  Ethereal (`RX.RARITY_LIST`). `RX.guardOrder()` = Order de `CatchGuard.MinRarity`; `RX.isRare(order)`.
- Toggle `Rare Pets (Cosmic+)` (S.allowRare, padrão OFF): libera essas raridades com um método
  conservador -> **um único teleporte** até o pet (`S.planGuarded`), sem re-magnet (o ímã normal
  teleporta ~12x e isso é strike), espera 0,9 s pelo Catch do cliente; se não capturar, `S.rareUntil`
  = +60 s (cooldown do guard) e avisa "raro nao capturou: espera 1 min (CatchGuard)". Capturou também
  entra em cooldown (o taint sobe do mesmo jeito). Status: `rareReadyIn`.
- Radar ignora pets com `Band` vazio (ex.: `w52917 MeteorBeetle Cosmic y=145 band=nil`, o PetRender
  não cria modelo para ele) e tem `S.radarSkip` (id ignorado 30 s se o modelo não renderizar em 6 s
  depois de chegar na ilha certa) — antes disso um pet assim deixava o script em "aguardando" para sempre.

**Feather Mode: Walk (novo padrão)**
- Dropdown `Feather Mode` = `Walk` | `Teleport`. Em `Walk`, `RX.featherWalk` usa
  `Humanoid:MoveTo(pos)` (reemite a cada 0,3 s; WalkSpeed 22 → ~15 studs/s medidos) até a pena mais
  perto; o pickup é automático a ~9 studs. Sem pena no chão, caminha até o ninho e espera.
- Se o personagem estiver no céu/ilha (`FlightState ~= "Grounded"` ou Y >= 40), desce UMA vez para o
  ninho (`RX.tp`) e segue andando.
- Anti-travamento: se a distância não cai em 2,2 s -> `Humanoid.Jump = true` e reemite o MoveTo; após
  3 tentativas sem progresso -> um tp curto para desencalhar. `S.featherDist` no status.
- Medido: 28 s de modo Walk no plot = +309 penas, personagem andando entre (-24,4,120) e (-71,4,133),
  fases `penas (walk)` / `penas (ninho)`, 0 erro.


## v0.5.1 — Por que "Rare Pets (Cosmic+)" ligado nao pega nada (medido)

- `RX.radarPick` agora guarda `S.rareSky` (raros >= Cosmic na sky) e `S.rareReach` (quantos dentro
  de `maxTargetY`); a linha `Radar` mostra `— (raros 157 · 0 no alcance)` quando nada e alcancavel.
- Estado medido na sessao: 423 wilds, 157 raros (>= Cosmic), **0** dentro do teto `maxTargetY = 1270`.
  O raro mais baixo era MoonMoth (Cosmic, band 7) em Y 2160 — band 7 comeca em 1510.
- Subir por teleporte: T5 (915) -> 2160 custou **70% da stamina** (100% -> 30%); hover de 1,1 s no
  pet (CFrame a cada 0,05 s) custou outros ~39% e mesmo assim `Catch` **nao foi disparado** pelo
  cliente (hook em `Catch.FireServer`: 0 chamadas; modelo renderizou, `CarryingPetId` vazio, sem
  aviso). Ou seja, alem da altura, o cliente so dispara Catch de raro quando o jogador chega voando
  de verdade (sem teleporte) — o que o script nao faz.
- Conclusao: o toggle so serve quando um Cosmic+ nasce dentro do alcance (<= ~1270): FeatheredSerpent
  (Secret, band 5, so em storm) ou eventos. Para os bands 7+ (Y 1510-11120) nao da por teleporte.
- Bands e raridades (Config.World.Bands): B5 588-900 (ThunderBat Mythic etc.), B6 930-1478
  (Pegasus Mythic), B7 1510-2168 (MoonMoth Cosmic, Albatross/Baku/Cockatrice Epic, Owl Rare).


## v0.6 — High Climb: subir acima do Tier 5 (T6 1492, T7 2181, T8 2979, ... T17 11150)

- As ilhas de Tier 6+ EXISTEM no mundo (Island_T6_1, Island_T7_2, Island_T9_1 ...), mas nao ficam no
  workspace: StreamingEnabled carrega so as proximas do jogador. Por isso `IslandSpots` antigo so
  achava T1..T5.
- Posicao sai de `Config.World.Tiers[t]` = {Y, Count, R, R2, Angle}:
  angulo = (Angle - 360) + (i - 1) * 360 / Count; raio = R (i impar) / R2 (i par); Y = t.Y + 45.
  Conferido nos modelos reais: T5_1 r233/ang-102, T6_1 r240/ang-40, T7_2 r430/ang119, T8_1 r224/ang98
  (Tier 1 e especial e nao segue a formula - por isso sinteticos so para tier >= 6).
- `RX.hopToward(goalY)`: (1) pulo de graca dentro de `FreeClimbCap(ancora)+200`, preferindo ilha ja
  carregada e mais perto na horizontal; (2) pulo PAGO (passa do cap) so com `S.allowHighClimb` e
  stamina >= 92%: vai para o tier mais baixo acima do cap (ate cap+650), pousando numa ilha Rest que
  recupera a stamina (~1,5 s para 100%).
- Medido (stamina antes/depois): T5(915)->T6(1494) ~11%; T6->T7(2214) 32%; T7->T8(2992) 40%.
  Causa: `Config.ThinAirAt(Y)` multiplica o custo de voar: 1x no chao, 25x em 571, 1100x em 1492,
  6500x em 2181, 20000x em 2979, 80000x em 4259. Acima de ~1500 CADA teleporte custa stamina
  (hover de 1,1 s em 2160 custou 39%) -> em altura o ima fica limitado a 4 tentativas e para com
  stamina < 40%; resting em ilha nao teleporta mais (espera parado).
- `RX.chainTop()` anda a corrente chao->T1->... com cap+650 e para em `RX.CLIMB_MAX_Y = 3100`
  (T8): ancora 2995 -> reach 3696. `maxTargetY` = min(reach, S.maxAlt) (slider agora 100..4000,
  padrao 3600).
- Descida: se o alvo mais raro esta alcancavel de uma ilha mais baixa (`RX.anchorFor(y)`), o script
  desce para ela em vez de ficar esperando la em cima (ests bailarinas de band 5/6 x 8).
- Radar ignora `Band` vazio e pets em `radarSkip` por 30 s se o modelo nao renderizar em 6 s.
- Resultado ao vivo (Epic+Legendary+Mythic, 45 s): 6 capturas (CloudSheep, SkyWhale Legendary,
  Hummingbird…), subiu a T6/T7/T8 (ancoras 1487, 2214, 2997) e desceu quando o alvo era mais baixo;
  `loopErr = nil`. Com Any: capturas normais + escada de tiers funcionando.
- Risco conhecido: em band 8+ a stamina some rapido (ThinAir 20000x) e o PulO PAGO pode falhar se a
  ilha destino ainda nao carregou -> o personagem cai e re-sobe (15-20 s). Band 5-7 e o ponto doce.
