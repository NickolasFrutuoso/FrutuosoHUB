# Frutuoso HUB — Key System / Loader (design)

Data: 2026-12-20

## Objetivo
Recriar 1:1 o "OUROBOROS | Loader" (tela ao vivo no cliente, dump em
`C:\Users\Frutuoso\AppData\Local\Real\workspace\FrutuosoHUB\ouro_loader_dump.txt`)
como o sistema de keys do Frutuoso HUB, com validação remota de key e carga
da Library a partir do GitHub.

## Decisões (confirmadas com o usuário)
- Validação: lista remota em JSON (`keys.json` no repo NickolasFrutuoso/FrutuosoHUB).
- "Load script": valida a key e carrega `Library.lua` do GitHub (raw).
- Escopo visual: tudo — abas Home, Purchase e Settings + Console flutuante.
- Marca/links: por ora iguais aos do OUROBOROS; todos os textos/links ficam na
  tabela `BRAND` e no topo de `CONFIG`, marcados com `TODO`.

## Layout (medido do dump, janela 880×627, centro da tela)
- ScreenGui: IgnoreGuiInset, DisplayOrder 1000, ResetOnSpawn=false, ZIndexBehavior Sibling.
- Overlay preto 55% (BackgroundTransparency 0.45) cobrindo a tela.
- Janela: CanvasGroup 880×627, raio 14, UIStroke #242424 1px, fundo #161616 com
  UIGradient vertical (branco → #8C8C8C), ClipsDescendants.
- Cabeçalho 60px: `OUROBOROS` (BuilderSans Bold 16, #ECECEC) | divisor 1×16 #242424 |
  `Loader` (Regular 14, #5C5C5C); linha #1C1C1C embaixo.
- Abas 46px: Home / Purchase / Settings (Medium 14; ativa #ECECEC + sublinhado 2px,
  inativa #5C5C5C), ScrollingFrame horizontal gap 24.
- Rodapé 52px: `Ouroboros Hub` (Medium 13) | divisor | `getouroboros.xyz` (Regular 13)
  + botão `discord.gg/synapsex` (pill 32px, raio 8, fundo #1B1B1B).
- Home (ScrollingFrame padding 16, gap 12): colunas 60% / 40% (gap 12)
  - Esquerda: card do jogo (ícone 64 raio 10, título 22 Bold, pills 12),
    card Access key (selo `Key required`, descrição, input 46px raio 8 fundo #0F0F0F
    com TextBox + Hide/Delete, botões `Load script` (claro, raio 8, gradiente) e
    `Get a key` (escuro 140px), status 13px), rodapé `ENTER Load script`.
  - Direita: card Discord (ícone 44 redondo, nome + convite, linha online/members,
    botão `Join the Discord`), card Session (avatar 40 redondo, nome + @user,
    linhas Executor / Container / Place ID com divisor 1px).
- Purchase: título 22 Bold, cards Monthly/Lifetime (preço 34 Bold, botão claro 44px),
  Payment Methods (pills Stripe/PayPal/Bitcoin/Litecoin), `Open a Ticket`, copyright.
- Settings: linhas 52px (fundo #131313 raio 8) com toggle 40×22 (ON: trilho #ECECEC,
  botão #161616 à direita).
- Console: CanvasGroup 300×300 oculta à esquerda (AnchorPoint 1,0.5, x -472),
  header `Console` + contador + Copy/Clear, lista de logs; F2 abre/fecha.
- Fonte: BuilderSans (Bold/Medium/Regular) via Font.new.
- Paleta: #161616 janela, #131313 cards, #1B1B1B pills, #0F0F0F input, #1C1C1C linhas,
  #242424 strokes, #ECECEC texto claro, #8C8C8C muted, #5C5C5C dim, #AAAAAA soft,
  #0C0C0C texto em botão claro; erro: #E06C6C (nossa adição).

## Comportamentos
- "Load script" (ou ENTER): normaliza a key, baixa `keys.json` (com cache-bust),
  valida; se ok, baixa `Library.lua`, executa e fecha o Loader; erros vão para o
  status e para o Console. Barra indeterminada de 2px dentro do botão enquanto carrega.
- "Get a key": copia `BRAND.KeyLink` e escreve "Key link copied. Open it in your browser."
- Hide/Show: mascara o campo com `•` (# de bullets = tamanho da key).
- Delete: limpa o campo e a key salva.
- Play Intro: anima entrada (UIScale 0.965→1, fade do CanvasGroup e overlay).
- Show Username: alterna nome/@handle da sessão entre reais e "Hidden".
- Key e preferências salvas em `FrutuosoLoader/key.txt` e `FrutuosoLoader/prefs.json`.
- Console (F2): log com horário; Copy copia, Clear limpa.
- Botões do Discord copiam o convite; botões de compra mostram aviso de indisponível.

## Formato do keys.json
```json
{ "keys": ["FRUTU-XXXX-XXXX-XXXX-XXXX", { "key": "FRUTU-YYYY-YYYY", "expires": 1790000000 }] }
```
Também aceita array simples ou mapa `{"CHAVE": true}`.

## Fora de escopo
- Pagamentos reais, abrir navegador (executor não tem API padrão — copiamos o link).
- Validação no servidor do jogo (tudo é client-side, como no Ouroboros).

## Ajustes após a primeira versão (2026-12-20)
- Cabeçalho: texto `OUROBOROS` trocado pela logo do Frutuoso (`rbxassetid://98507253428744`, 102×34, fallback em texto `FRUTUOSO`) e botão `X` (31×31, raio 6) no canto direito.
- Popup de confirmação de fechamento: backdrop (preto 50%) + card 360×altura automática, fundo #161616 raio 14 com UIStroke #242424, texto 13 Regular muted, botões `Cancel` (escuro #131313 + stroke) e `Close` (claro #ECECEC com gradiente), mesmo padrão dos botões da Home. Fecha com Cancel, clique no backdrop, Esc ou Confirmar (confirmar chama cleanup()).
- Aba `Purchase` desativada (`addTabButton("Purchase", 2)` comentado); página segue construída e oculta.

## Ajustes 2 (2026-12-20): marca Frutuoso + tudo dinâmico
- `BRAND` sem nenhum texto do Ouroboros: Frutuoso / Frutuoso HUB / github.com/NickolasFrutuoso/FrutuosoHUB / discord.gg/frutuoso (TODO convite real) / KeyLink = URL do repo (TODO link próprio) / © 2026 Frutuoso. Logo do Discord = `rbxassetid://72895946939278` (a mesma do card de Discord da Library).
- Executor + versão lidos do cliente: `identifyexecutor()` (retorna nome, versão) → `getexecutorversion()` / `getexecutorname()` como fallback; sem versão fixa.
- Place ID já era `game.PlaceId`.
- Linha `online / members` do card do Discord: busca ao vivo em `discord.com/api/v10/invites/<código>?with_counts=true`; fica oculta se o convite não existir. `AddDiscordTab` da Library ganhou o mesmo comportamento quando `Online`/`Members` não são passados (pills só aparecem com resposta válida); defaults de `AddDiscordTab` e dos links de exemplo agora são do Frutuoso, e `Example.lua` aponta `LIB_URL` para o repo real.

## Ajustes 3 (2026-12-20): intermediário (Dispatcher)
- `Dispatcher.lua` (novo): carregado pelo Loader depois da key aceita. Lê `game.PlaceId`; se o jogo está em `GAMES` (Blade Odyssey 136167497667219 → `games/blade_odyssey.lua`) baixa e executa o script do jogo; senão mostra o aviso "This game isn't supported yet" (`FrutuosoNotice`, mesmo tema do Loader: janela 880×627, header com logo + X, rodapé, card do jogo com ícone/nome dinâmicos + badge "Unsupported game" + "Place ID <id>" + Game ID + Close, e card do Discord à direita com texto para indicar o jogo + Join the Discord). Jogo suportado com script 404 → mesma tela em "Script temporarily unavailable". `clearNotices()` no início do `main()` evita aviso antigo sobreposto.
- Loader: `CONFIG.LibraryUrl` virou `CONFIG.DispatcherUrl`; o `Load script` baixa/roda o Dispatcher (`=FrutuosoDispatcher`) e fecha o Loader. `httpGetRetry` agora rejeita corpo começando com `404`.
- Logo/fallback (Loader e Dispatcher): o fallback em texto virou filho do ImageLabel do logo e some quando `IsLoaded` vira true — antes o fallback após 5s escondia a imagem e ela nunca mais carregava em client desfocado (assets só carregam com a janela renderizando).

## Arquivos
- `Loader.lua` (novo), `keys.json` (novo), `README.md` (seção nova).
- Cópia local no workspace do Real: `FrutuosoHUB/Loader.lua`.
