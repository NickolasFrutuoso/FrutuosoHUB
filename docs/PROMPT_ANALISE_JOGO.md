# Prompt pronto — Análise completa de jogo (Frutuoso HUB)

Copie o bloco abaixo e envie para o Hermes Agent. Troque apenas os campos entre `〈 〉`.

```text
Carregue as skills `roblox:real-mcp` e `roblox:frutuoso-game-script-dev` e siga o workflow do Frutuoso HUB.

Analise POR COMPLETO o jogo Roblox 〈NOME DO JOGO〉 (PlaceId 〈PLACE_ID〉) usando o Real MCP no cliente já aberto. Quero um diagnóstico técnico e um mapa de possibilidades para decidirmos o que vale a pena automatizar. Nesta primeira fase NÃO edite arquivos do jogo nem implemente nada: apenas investigue, teste hipóteses com segurança e entregue o relatório.

Contexto do que já construímos no Frutuoso HUB (use como referência de padrão e qualidade, mas não presuma que este jogo tem os mesmos sistemas):
- Repo fonte da verdade: C:\Users\Frutuoso\Documents\FrutuosoHUB (Loader, Dispatcher, Library gerada via scratch/obsidian/build_noliar.py, UIKit.luau, UIKit.md, games/*.lua).
- O menu usa a Library do Frutuoso HUB + UIKit (abas com coluna CONTROLES só com nativos da Library e coluna STATUS só com componentes do UIKit, labels curtas em inglês, tema padrão, sem botões inertes).
- Em BLADE ODYSSEY já mapeamos e automatizamos: farm de mobs/bosses com dropdowns multi-select, Auto Attack M1 e Auto Skills pelos toggles nativos do jogo, troca de alvo, teleporte para spawners/ilhas, auto bounties com board/cooldown, quests Golden e Battle Pass com Auto Complete/claim/restart, aba Collect com ProximityPrompt, pesca, relics/Void Dealer, Boss Rush e Dungeon com arena guard, ESP, câmera/teleport, configurações salvas e controle headless.
- Aprendizados que devem ser respeitados: nada de inventar remotes, pastas, módulos ou propriedades; usar as APIs reais do jogo; validar no cliente; nunca mover/teleportar o personagem durante CastingSkill (ancorar o root no cast quando estiver em Physics/sem colisão, senão cai pelo mapa); conferir coerção/retorno real dos remotes; manter textos do script em inglês e nomes curtos; fazer commit apenas dos arquivos que você alterar.

O que investigar e documentar:
1. Metadados e estado do cliente: placeId, placeVersion, jobId, personagem, nível, moedas/recursos, inventário, UI principal, serviços e pastas relevantes em ReplicatedStorage/workspace/PlayerGui/PlayerScripts.
2. Catálogo técnico do jogo:
   - todos os remotes (nomes, tipo, ação, argumentos e retorno reais observados ou pelo código dos scripts);
   - módulos de configuração (mobs, bosses, ilhas/mapas, armas/skills, itens, quests, passes, lojas, receitas, eventos, relíquias, traits, raças etc. — só o que existir);
   - scripts/LocalScripts/ModuleScripts relevantes com caminho e trecho-chave;
   - regras de servidor: distância, cooldown, custo, limite, checks, anti-cheat e o que não pode ser burlado.
3. Sistemas e possibilidades de automação: para cada sistema (farm, quests, passe, coleta, pesca, mineração, craft, lojas, trade, dungeons, arena, boss, eventos, daily/weekly, upgrades, rerolls etc.) explique:
   - como funciona e o loop completo;
   - requisitos, custos, cooldowns e recompensas;
   - se dá para automatizar, como (API/remotes/prompts/UI nativa), dificuldade e risco;
   - o que falta descobrir ou o que precisa de teste manual.
4. Mapa do mundo: ilhas/mapas, como viajar, onde ficam NPCs, estações, boards, colecionáveis, spawners, chefes e zonas perigosas/água.
5. UI/UX proposta: quais abas faria sentido criar no padrão Frutuoso HUB, quais controles (toggles, dropdowns multi-select, sliders, botões) e quais status somente leitura, sem repetir dado.
6. Prioridades: liste em ordem o que dá mais valor (seguro e lucrativo) primeiro, o que é médio e o que é arriscado/não recomendado, com justificativa.

Método obrigatório:
- Use `mcp__real__get_game_info`, `recall_game_memory`, `list_clients`/`set_active_client` se precisar e `remember_game` para salvar descobertas importantes.
- Use `get_descendants_tree`, `dump_visible_ui`, `search_scripts`, `script_grep`, `get_script_content`, `get_script_strings`, `get_instance_properties`, `search_instances`, `list_connections` e `eval` para confirmar tudo ao vivo.
- Pode usar `start_job`/`await_job` ou `eval` com esperas curtas para monitorar estados; evite compras/gastos/riscos desnecessários e não altere a conta permanentemente sem necessidade.
- Para cada afirmação importante, cite a evidência: caminho do script, nome do remote, atributo ou saída de teste.
- Se algo não existir ou não puder ser confirmado, escreva "não confirmado" em vez de chutar.

Formato da resposta:
- Relatório em português, direto, em listas/tabelas.
- Seções: Resumo executivo · Mapa técnico · Sistemas e possibilidades (tabela: sistema | como funciona | automatizável? | API/remote | risco/observação) · Mundo e NPCs · Proposta de abas/controles · Roadmap priorizado · Dúvidas/bloqueios.
- No final, diga claramente o que você recomenda construir primeiro e o que precisa do meu OK.

FASE 1: apenas análise, sem editar nenhum arquivo e sem implementar. Aguarde meu "pode implementar" antes de mexer no script.
```
