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
