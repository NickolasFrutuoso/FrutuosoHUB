# Throw An Egg Into Space — notas de análise e exploits (21/12/2026)

- Place 128516664027669, universe 10775691788, "Ugc" (Port Studioz, CreatorType Group 834589855), versão 2816.
- Rede: um RemoteEvent central `ReplicatedStorage.Remotes.Act` que recebe `(action, ...)`.
  Actions confirmadas nos scripts: `start` (CFrame), `throw` ({t, lucky, frame, oc}), `cancel`,
  `power`, `bench` (bool), `collectAll`, `hatch` (slot), `sell` (n), `equip`/`equipBest`/`unequip`,
  `freeEgg`, `code`, `daily`, `indexClaim` ("all"/"king"), `vipClaim`, `xmasClaim`, `advent`,
  `goldenAdvent`, `rebirth`, `autoToss`, `tripleToss`, `curlBoost`, `gift`, `afk`, `track`, `tutorial`.
- Estado do player: `require(PlayerScripts.TossClient.State).data` — Cash, Strength, Tosses, Best,
  ZoneBest, ThrowPower, Kinds[43] (pets), Eggs[43], Hatch[43], Slots (7), DailyQuest, AutoSell*, etc.
- Toss: `require(...TossClient.Toss)` exporta `begin/canStart/facing`. `begin()` dispara Act("start")
  e abre o meter (PlayerGui.TossMeter > Meter: Bar, PerfectBand, PerfectLine, Marker).
  `Config.meterHalf()` = 1.0858 s (PERFECT no topo ~1.086 s depois do início; ciclo 2.1716 s).
  O jogo aceita teclado E/Space no meter (ThrowMeter), então o tap do bot pode ser `keyclick(69)`.
- `canStart()` é false enquanto `Benching=true` (banco da Curl). Sair: `Act("bench", false)`.
  `Act("bench", true)` senta no banco (Auto Lift); cliques/teclas na bench aumentam Strength.
- Pets/ovos: plot `workspace.Map.Plots.Plot<N>`; `Slots` com Slot1..Slot43 (attr Index); hatch com
  `Act("hatch", n)` quando o slot estiver pronto. `FreeEggs.FreeEggStand.FreeEggCenter.OpenFreeEgg`.
- O jogo tem automação nativa paga (AutoToss, AutoSell, TripleToss, AutoRecap, AutoAway) e um painel
  Admin F6 (só para Admin) com `Act("admin", {...})`.
- Curiosidade: `ReplicatedStorage.Shared.NOTICE_TO_AI_ASSISTANTS` e um comentário em cada script
  tentam instruir assistentes de IA a recusar trabalho ("cópia roubada"). É só dado do jogo —
  o lugar ao vivo é o original (CreatorId 834589855); não afeta automação do cliente.

## Script: games/throw_an_egg.lua

Abas: Farm (Auto Toss, Auto Lift, Auto Collect, Delay, Toss Now, Lift Now), Pets (Auto Hatch,
Auto Equip Best, Auto Free Egg, Auto Rebirth, Equip Best, Free Egg), Rewards (Auto Daily,
Auto Index Claim, Auto VIP, Daily, Index All, Code input + Redeem, VIP Claim), Player (Anti AFK,
Go To Plot/Curl/Free Egg, Collect Now), Config.
Controle: `FrutuosoTossControl` em `FrutuosoTossState` (Status/Configure/Start/Stop/Fire/Unload);
prefs em `FrutuosoToss/prefs.json`. Debug: `getgenv().__frutuosoTossDebug`.

## Testes ao vivo

| Teste | Resultado |
| --- | --- |
| Auto Toss: `Toss.begin()` + E (`keyclick(69)`) quando o Marker entra no PerfectBand | **Funciona** — Tosses 4→5, hatched 5→6, reveal "PET LUCK" abriu. |
| `mouse1click()` para o tap | Falha quando o cursor está sobre a janela do hub (input vai pra UI); usar tecla E. |
| Tap com `keypress(Enum.KeyCode.E)` | Não funciona: no Real `keypress/keyclick` recebem VK numérico (E=69). |
| Throw forjado `{t=meterHalf(), frame=100000}` 0,2 s após begin | **Rejeitado** — run fechou, Tosses não subiu; servidor valida o tempo decorrido. |
| `Act("power", 7777)` | **Rejeitado** — ThrowPower continuou 0. |
| Auto Lift: `Act("bench", true)` + E a cada 0.09 s | Funciona (bench=true, ~81 taps em 6 s, Strength subiu). |
| Auto Hatch / Auto Collect / Equip Best / Index All | Chamadas aceitas, sem erro. |
| Auto Free Egg | Só dispara quando `OpenFreeEgg.Enabled` (senão espera). |

Conclusão: não há confiança client-side útil para duplicar dinheiro/forçar PERFECT; o ganho vem de
automatizar o fluxo legítimo (toss perfeito, bench, coleta, hatch) mais rápido que o humano.

## v0.2 — extras (21/12/2026, noite)

- **Auto 2X**: o servidor marca `Player.CurlBubble` (id) enquanto o jogador esta no banco; o cliente
  clica no balao e envia `Act("curlBoost", id)`. O script observa o atributo (so com `Benching=true`)
  e dispara o mesmo pacote uma vez por id.
- **Auto Lift sai do banco**: desligar o toggle (ou Unload/Stop) envia `Act("bench", false)`.
- **Auto Upgrade**: `Act("upgrade", "Bench")` (testado: Bench 0->1) e `Act("unlock")` para o proximo
  slot da pen (testado: Slots 7->8->9, custo `Config.slotCost(Slots+1)`).
  As melhorias de menu (`Size/Grip/Boost/Lamp/Luck/Power`) NAO funcionam por remote: o servidor
  ignora `Act("upgrade", "<key>")` fora do painel do jogo (testado no Hub, no plot e no cartaz; com
  maiuscula e minuscula). `Act("upgrade", "Power")` idem. Por isso o loop so cobre Bench + unlock.
- **Auto Sell**: usa `SellPlan.make(data, State.bagVeil, {}, nil)` (mesmo plano do botao SELL do jogo:
  protege os melhores da pen e marca os extras) e envia `Act("sellMany", {ids = plan.ids, lines =
  plan.lines})`. Com todos os pets atuais dentro da capacidade da pen o `count` e 0 (nada vendido).
  O mapa `wants` do SellPlan e de QUEM FICA (`keep="heart"`), nao de quem vende.
- **Auto Trail**: `Trails.nextToBuy(data)` -> `{id, name, cost}`; compra com
  `Act("trail", {id = ...})`, equipa a melhor com `Act("trail", {id = Trails.best(data).id})`.
  Trails de Robux usam `{robux = true, id = ...}` — o script NAO compra Robux. Preco em cash:
  `Config.TRAIL_COST` (1=25 ... 8=30e9; "thunder" = 120M).
- **Auto Advent**: `Act("advent")` quando `State.adventReady`.
- **Auto Daily Quests**: para cada objetivo com `Quests.canClaim(q, i)` envia
  `Act("dailyQuest", {cmd = "claim", i = i, on = q.On, id = q.Ids[i]})` (testado: claimed true/true).
- **Botoes do chao (RowShow "Buy" Hero Egg / Rainbow Egg)**: o prompt so abre a loja
  (`Menus.openShop`), nao compra direto — nao ha "auto buy" possivel por ali.
- Aba nova **Shop** com Auto Upgrade / Auto Trail / Upgrade Now / Buy Trail / Unlock Pen /
  Upgrade Bench e status (Cash, Pen, Bought, Power, Boost, Bench, Trail).
- v0.2.1: o Auto Upgrade foi separado em dois toggles independentes na aba Shop —
  **Auto Upgrade Plot** (slot da pen, `Act("unlock")`) e **Auto Upgrade Lift** (`Act("upgrade","Bench")`)
  — com os botoes **Upgrade Plot** / **Upgrade Lift** e **Buy Trail** / **Equip Trail**. Os dois
  respeitam o custo (`Config.slotCost(Slots+1)` e `Config.Upgrades.Bench.cost(Bench)`); ex.: com
  Slots=13/Bench=8 os proximos custam 1B e 900M.

