# A jornada de desenvolvimento do Enxame 2199

> Como um jogo de ação tática em Godot foi feito em pouco menos de duas semanas com ajuda de IA: o que cada ferramenta fez,
> onde a direção humana foi indispensável e o que aprendemos. Os fatos vêm do histórico do Git, do
> [GDD](GDD.md), do [plano de idiomas](I18N_PLAN.md) e das ferramentas do projeto. As imagens estão em
> [`journey/`](journey/).

![Menu principal do Enxame 2199](journey/01_menu.jpg)
*O menu principal na versão atual (commit `16053e4`). A arte de fundo foi gerada no Codex e é a mesma desde
a primeira versão do porte.*

---

## Sumário

1. [A ideia](#1-a-ideia)
2. [O porte para Godot e a arquitetura](#2-o-porte-para-godot-e-a-arquitetura)
3. [Arte com IA](#3-arte-com-ia)
4. [A IA dos inimigos e dos soldados](#4-a-ia-dos-inimigos-e-dos-soldados)
5. [Playtests e balanceamento](#5-playtests-e-balanceamento)
6. [Multiplayer em rede](#6-multiplayer-em-rede)
7. [A reforma visual](#7-a-reforma-visual)
8. [O manual de campo (tutorial ilustrado)](#8-o-manual-de-campo-tutorial-ilustrado)
9. [Sete idiomas](#9-sete-idiomas)
10. [Jogar pela internet](#10-jogar-pela-internet)
11. [Um executável de verdade](#11-um-executável-de-verdade)
12. [Terceiro ciclo de playtest: dificuldade](#12-terceiro-ciclo-de-playtest-dificuldade)
13. [Power-ups: a barra de apoio](#13-power-ups-a-barra-de-apoio)
14. [As cores dos jogadores](#14-as-cores-dos-jogadores)
15. [Como a IA ajudou](#15-como-a-ia-ajudou)
16. [Números](#16-números)

### Linha do tempo (pelos commits)

| Data | Commit | O que entrou |
|---|---|---|
| 11/11 | `fa24dab` | Porte do MVP para Godot 4.8 com arte original (5 missões, co-op local, IA nova, testes) |
| 11/11 | `2dc65b3` | Primeiro playtest: ondas nas defesas, dificuldades, IA da matriarca, missões novas |
| 11/11 | `4ae74c0` | Multiplayer em LAN (fases 0 e 1) |
| 12/11 | `857b525` | Fortaleza Bastião mais justa (mais tropas, hordas menores) |
| 12/11 | `771e4c8` | Reforma visual, etapa 0 e piloto: luz 2D, sombras, brilho |
| 12/11 | `c94c7b4` | Gosma nos impactos; clima em todas as missões (etapa 2) |
| 12/11 | `ffa3d94` | Etapa 3: estruturas modeladas no Blender, dunas |
| 12/11 | `c92e3c3` | Etapa 4: atmosfera (nuvens, poeira, névoa, esporos) |
| 12/11 | `b162296` | Etapa 5: impacto (onda de choque, fumaça, faíscas, cápsulas, aviso de dano) |
| 13/11 | `df1bfc0` | Segundo playtest: luz do entardecer mais suave, menos brilho, hordas contínuas na Fortaleza |
| 13/11 | `02401d7` | Manual de campo ilustrado (tutorial) |
| 13/11 | `5bf1616` → `4057cc4` | Plano de idiomas, extração do texto, seletor de idioma |
| 13/11 | `e3a5c3d` | Rede recusa cliente de versão diferente |
| 13/11 | `fa2b09b`, `4ccbd2d` | Controles presos ao aparelho real; P1 sempre pode usar controle |
| 13/11 | `16053e4` | Tradução para 6 idiomas; aranhas presas na rocha; RB granada, LB ordem |
| 13/11 | `3b97e7b` → `3501c08` | Ordens só para soldados próximos; este documento; README; ícone do jogo |
| 14/11 | `6ba2757` | Rede: previsão no cliente, fila de comandos, tabela de ping (Tab), simulador de lag |
| 14/11 | `522afae` | Online por código de sala (noray: conexão direta, com relay de reserva) |
| 16/11 | `f55caf4` | Build de verdade: exportação de release com o jogo embutido num único .exe |
| 22/11 | `54d115a` | Fortaleza mais difícil por dificuldade; enxame e matriarcas escalam por jogador |
| 22/11 | `a2f91a7` | Barra de apoio (mérito → esquadrão, blindado, granadas, ataque aéreo); continuar com esquadrão |
| 22/11 | `ea71426` | Uniforme na cor do jogador; colmeia enfurecida; Trincheiras mais difícil; A/B nos menus |
| 23/11 | `f86fe38` | Trincheiras: crescimento das hordas 10% menor |

---

## 1. A ideia

O ponto de partida foi um **MVP web em Three.js** ([github.com/alan-araya/shootergame.mvp](https://github.com/alan-araya/shootergame.mvp))
inspirado na jogabilidade de *Triumph! WAR 2099* (Darksun Games, 2001, freeware): um comandante e o seu pelotão,
em tela fixa vista de cima, contra enxames de aracnídeos num planeta desértico. A contagem de tropas é a vida
do jogador, e até quatro pessoas jogam no mesmo PC.

Desde o primeiro dia o projeto tem uma **regra de propriedade intelectual**, escrita no GDD §1 e no `CLAUDE.md`:

- **pode** replicar mecânicas, regras, loop de jogo, estrutura de missões e esquema de controle;
- **não pode** copiar sprites, sons, músicas, textos, mapas, logos ou nomes do original (nem de *Starship Troopers*),
  nem extrair ou traçar assets do executável do jogo antigo.

Por isso toda a arte é original: imagens geradas no Codex a partir de descrições próprias, texturas e muros
gerados por código, estruturas modeladas por código no Blender e efeitos sonoros sintetizados em tempo de
execução (`autoload/sfx.gd`). A origem de cada grupo de assets está em [`ASSETS_LICENSES.md`](../ASSETS_LICENSES.md).

---

## 2. O porte para Godot e a arquitetura

O primeiro commit (`fa24dab`) já trouxe o jogo inteiro portado para **Godot 4.8 em GDScript**: cinco missões
do MVP descritas como dados, co-op local para até quatro comandantes, pickups com buggies, nave e robô, muros,
relés e cristal, todas as telas (menu, seleção, briefing, HUD, pausa, resultado) e uma suíte de testes sem janela.

![Primeira versão do porte, missão 1](journey/02_primeiro_porte_m1.jpg)
*Missão 1 (Queda Quente) como estava no primeiro commit, ainda sem luz: a arte do Codex sobre o chão plano. Captura
feita agora, numa cópia temporária do repositório no commit `fa24dab`.*

![Pântano de Esporos na primeira versão](journey/03_primeiro_porte_pantano.jpg)
*A missão 2 original, "Pântano de Esporos", com poças verdes. Ela saiu da campanha no primeiro playtest e deu lugar
às defesas novas.*

As decisões de arquitetura que sustentaram todo o resto:

- **Simulação própria, sem a física do Godot.** Colisão de círculo contra grade (`Grid.move_circle`), hash espacial
  (`SpatialHash`) para achar vizinhos e **campos de fluxo** (`FlowField`, Dijkstra com várias fontes) para centenas
  de insetos acharem caminho até os humanos. Tudo roda em passo fixo de **60 Hz**.
- **Atores leves**: cada unidade é um `Node2D` com `tick(dt)`, chamado pelo `World` numa ordem determinística, e
  `sync_visual()` no fim do quadro. A lógica nunca lê o visual.
- **Dados separados de código**: todos os números de jogo em `scripts/core/bal.gd`; missões como mapas ASCII de
  40×20 tiles em `scripts/sim/missions.gd`, com uma função `validate`.
- **Arte por contrato de nomes** (GDD §7): o código procura `soldier.png`, `bug.png` etc. com uma grade de quadros
  combinada; se o PNG faltar, desenha um substituto procedural.

O custo dominante sempre foi o campo de fluxo. A regra que ficou no `CLAUDE.md`: um campo recalculado a cada
4 quadros, pulando os que ninguém usa. No teste de hoje a simulação custa de 0,32 a 1,22 ms por quadro conforme a
missão, e 6,3 ms no teste de estresse com 200 insetos vivos amontoados.

---

## 3. Arte com IA

### O pipeline

1. **Geração no Codex** (OpenAI, modelo de imagem gpt-image, rodando pela linha de comando no WSL). Cada pedido
   descreve uma folha de sprites com a grade de quadros do contrato, sempre **sobre fundo magenta (#FF00FF)**. As
   imagens-fonte e os registros de cada execução ficam em `art_src/codex/<asset>/`.
2. **`tools/process_art.py`** transforma a folha em sprite de jogo:
   - *chroma key* por preenchimento a partir das bordas: só o magenta **ligado à borda** vira transparente, porque os
     próprios sprites têm rosa e roxo por dentro (olhos, veias, pétalas);
   - remoção da franja rosada, recorte por grade (ou por caixas, como em `support/boxes.json`), alinhamento comum
     entre quadros;
   - redução com filtro de área, alfa binário, **contorno escuro de 1 px** e **quantização de paleta** sem
     pontilhado, para o pixel ficar nítido;
   - texturas de chão recebem uma mistura deslocada para emendar sem costura.
3. Uma regra prática saiu do uso: as chamadas ao Codex rodam **em sequência**, porque em paralelo o WSL quebrava.

![Folha do soldado: fonte do Codex e resultado](journey/04_codex_soldado.jpg)
*Soldado: a folha gerada pelo Codex (5 direções × 4 passos, fundo magenta) e o sprite final de 32×40 por quadro,
ampliado 4× sem suavização. As direções para oeste são espelhadas no jogo.*

![Folha do aracnídeo](journey/05_codex_aracnideo.jpg)
*Aracnídeo visto de cima, olhando para a direita: 4 passos, bote e morte. Quadros finais de 42×42.*

![Folha de apoio: pickups e veículos](journey/06_codex_apoio.jpg)
*Uma única geração rendeu os seis ícones de pickup, o buggy, a nave de transporte e o robô de apoio; o
`process_art.py` recorta cada peça pelas caixas de `boxes.json`.*

Foram oito folhas no primeiro commit (soldado, aracnídeo, matriarca, ninho, apoio, terreno, arte do menu e, mais
tarde, duas ilustrações do manual). Nenhum asset do jogo original serviu de entrada.

### Mapas de relevo

Para a reforma visual (seção 7) cada sprite ganhou um **mapa de relevo** (*normal map*) calculado por
`tools/build_normals.py`: a silhueta é "inflada" a partir da borda e o brilho de cada pixel acrescenta detalhe (o
contorno escuro vira sulco). Com isso a luz dinâmica do Godot ilumina os sprites como se tivessem volume.

![Sprite do soldado e o mapa de relevo](journey/07_relevo_soldado.jpg)
*À esquerda o sprite, à direita o mapa de relevo gerado dele (vermelho = inclinação horizontal, verde = vertical).*

---

## 4. A IA dos inimigos e dos soldados

O GDD registra que o MVP tinha uma IA fraca. O porte já trouxe uma nova (GDD §4.3):

**Soldados**
- **Alvo por ameaça**: primeiro a matriarca e os insetos perto do comandante, depois o mais próximo.
- **Sem desperdício de tiro**: evitam concentrar fogo num inseto que já vai morrer com o dano previsto.
- **Linha de tiro**: não atiram se um aliado está na frente; andam para o lado.
- **Kiting**: em Normal e Defender recuam um passo quando um inseto chega a menos de 1 tile.
- **Quatro ordens**: Normal (patrulha), Atacar (avança pelo campo de fluxo), Defender (segura o ponto) e Seguir
  (formação em anéis em volta do comandante, com espaçamento pelo ângulo áureo).
- Depois do primeiro playtest: assumem sozinhos as **metralhadoras de ponto** livres e **saem das poças de ácido**
  e do ponto onde o morteiro da matriarca vai cair.

**Insetos**
- **Papéis**: corredores que cercam pelos flancos (deslocamento lateral no campo de fluxo), cuspidores que mantêm
  distância e coletores que buscam flores.
- **Bandos**: agrupam-se antes de atacar, em vez de chegar em fila indiana.
- **Esquiva** de granadas (a proporção de insetos "espertos" cresce com a dificuldade) e **frenesi** perto de uma
  matriarca.

**A matriarca**, reescrita depois do primeiro playtest:
- fica a ~150 px dos humanos, circulando atrás da ninhada;
- dispara um **morteiro de ácido** a cada ~6 s, em arco por cima dos muros, mirando o maior grupo de humanos; um anel
  verde avisa o impacto 1,1 s antes e fica uma poça que fere;
- faz uma **investida** com empurrão quando alguém chega perto;
- abaixo de 35% de vida **recua** para o ninho; ao perder 1/3 e 2/3 da vida solta uma **ninhada de emergência**;
- no máximo três vivas ao mesmo tempo.

Uma revisão externa feita pelo próprio Codex (registrada no GDD §11) apontou falhas que foram corrigidas: cuspe
atravessando muros, relé religado sem o jogador ficar parado, soldados presos em obstáculos nas ordens Defender e
Seguir (resolvido com busca em largura), tiro através de aliado, reforço perdido no limite de 50 unidades em campo.

O último commit corrigiu um caso achado jogando: aranhas que nasciam ou eram empurradas para dentro de uma rocha
nunca mais se mexiam e travavam o objetivo "eliminar todos". Agora elas deslizam para a célula livre mais próxima e,
se continuarem presas, se autodestroem sem dar pontos — com um teste novo para o caso.

---

## 5. Playtests e balanceamento

A IA escreve código rápido, mas **não sabe se o jogo está divertido**. As mudanças mais importantes de regra vieram
de quem jogou. O ciclo foi sempre o mesmo: jogar, descrever o problema em linguagem comum, a IA traduz em
mudanças no `bal.gd` ou em `missions.gd`, adiciona um teste e mede com bots.

**Primeiro playtest** (commit `2dc65b3`, 11/11):
- as missões de defesa ficavam **paradas, sem inimigos**: entraram hordas pelas bordas até o fim, o objetivo "segurar
  até abater uma cota" e uma rede de segurança ("área segura") para defesas sem inimigos;
- as dificuldades foram recalibradas (Recruta = o antigo Soldado ~7% mais fácil, Soldado mais pressionado,
  Veterano igual) e ganharam um fator de agressividade da IA;
- a matriarca ganhou a IA descrita acima, os soldados ganharam metralhadoras de ponto;
- a campanha perdeu o pântano e ganhou duas defesas novas, **Linha de Trincheiras** e **Fortaleza Bastião**, com o Posto
  Avançado ganhando um segundo anel de muros. Os mapas em camadas saem de `tools/build_maps.py`.

![Posto Avançado Eco antes e depois do playtest](journey/08_posto_playtest.jpg)
*Posto Avançado Eco: na primeira versão um único anel de muros; depois do playtest, sacos de areia + muralha. As
manchas verdes à direita são poças do morteiro de ácido da matriarca.*

![Linha de Trincheiras](journey/09_trincheiras.jpg)
*Linha de Trincheiras, uma das missões criadas a partir do playtest: duas trincheiras com metralhadoras de ponto e
uma cota de abates.*

![Fortaleza Bastião antes da reforma visual](journey/10_fortaleza_plana.jpg)
*Fortaleza Bastião: muralhas concêntricas, portões desalinhados e metralhadoras. Ainda com o visual plano da
primeira fase.*

**Ferramentas para medir em vez de adivinhar**
- `-- --test --probe`: um bot parado no gerador, um jogador, dificuldade Soldado; mede quantas vezes a defesa
  aguenta e com quantas tropas sobrando, em várias sementes (`--probe-seeds`).
- `-- --test --timeline=m3`: o estado da missão segundo a segundo.

Com elas a **Fortaleza Bastião** foi ajustada duas vezes. Em `857b525` ficou mais justa (+4 tropas, primeira horda
aos 25 s em vez de 15, grupos menores). No segundo playtest (`df1bfc0`) o pedido foi o oposto, um **enxame quase
contínuo**: a muralha externa recuou dois tiles e as hordas viraram grupos de 2–3 insetos a cada ~2 s, crescendo
42% por minuto. Resultado da sonda com 4 sementes: no Soldado, 4 vitórias em 4 com 4–9 tropas sobrando e ~950
abates (antes, 9–13 tropas e ~250 abates); no Veterano, 0 em 4.

---

## 6. Multiplayer em rede

O multiplayer em LAN (`4ae74c0`) foi feito em duas fases no mesmo dia.

**Fase 0 — separar simulação de apresentação.** Antes de qualquer rede, a simulação deixou de chamar som, partículas
e decalques diretamente. Todo efeito passa por `world.sfx()`, `world.fx.*`, `world.toast()` e `world.shake()`, que
**gravam um evento**. Isso permitiu:
- um modo `--loopback`, em que o jogo local é desenhado pelo mesmo caminho do cliente (estado + eventos), e
- um teste automático de loopback que acusa qualquer coisa que não esteja sendo replicada.

**Fase 1 — LAN com o host autoritativo** (ENet sobre UDP, porta 24565):
- o cliente manda só **comandos** de 6 bytes por quadro, com contadores para granada e ordem (um pacote perdido não
  perde o aperto do botão);
- o host manda **snapshots** binários 30 vezes por segundo (posição em meio pixel, ângulo em 1/256 de volta) — de 0,7
  a 3 KB cada, cerca de 25 KB/s por cliente — mais a lista confiável de eventos;
- o cliente monta a mesma missão com a mesma semente e desenha ~100 ms no passado, interpolando entre dois snapshots.

O teste com duas instâncias no mesmo PC (`--net-host` e `--net-join=127.0.0.1 --net-bot`) virou rotina.

**Verificação de versão** (`e3a5c3d`). Um bug real mostrou o limite do modelo: com host e cliente em builds diferentes
(antes e depois de a muralha da Fortaleza mudar de lugar), o cliente montava o mapa pelo próprio `missions.gd` e
apagava os muros que o host não listava — sumiam as muralhas verticais. A correção: o cliente envia ao conectar uma
versão (número do protocolo + impressão digital da lista de missões) e o host recusa versões diferentes com uma
mensagem clara.

Na internacionalização (seção 9) os avisos passaram a viajar como **chave + valores**, e não como texto pronto: cada
máquina traduz no próprio idioma.

---

## 7. A reforma visual

Com o jogo funcionando, a segunda fase foi a aparência. A referência era a **técnica** de jogos 2D em pixel art com
luz dinâmica (ambiente frio, luzes quentes locais, sombras longas, brilho) — a arte continua original. A reforma
foi feita em etapas, cada uma com screenshots das seis missões para comparar (`docs/shots/before` e `docs/shots/after`).
O trabalho ficou num branch separado e o estado antigo foi marcado com uma tag, para poder voltar.

| Etapa | Commit | O que entrou |
|---|---|---|
| 0 + piloto | `771e4c8` | O mundo passa a ser desenhado num palco fixo de 1280×640 e composto com brilho, cor e vinheta; luz ambiente + sol + luzes pontuais; mapas de relevo; sombras do sol; muros com volume. Piloto: Fortaleza Bastião ao entardecer |
| 2 | `c94c7b4` | Um clima por missão: a campanha vira um dia (amanhecer, meio-dia, tarde, tempestade de areia, entardecer, interior da colmeia); gosma nos impactos de bala |
| 3 | `ffa3d94` | Gerador, metralhadora e relé modelados no Blender; relevo de dunas na areia |
| 4 | `c92e3c3` | Atmosfera: sombras de nuvens, poeira e névoa com vento, vaga-lumes, esporos, ar quente ao meio-dia |
| 5 | `b162296` | Impacto: anel de luz, torrões, faíscas, fumaça que recebe luz, onda de choque na tela, cápsulas ejetadas, aviso de dano |

### Antes e depois, missão por missão

![Missão 1 antes e depois](journey/11_luz_m1_queda_quente.jpg)
*Missão 1, Queda Quente — amanhecer.*

![Missão 2 antes e depois](journey/12_luz_m2_sinal_perdido.jpg)
*Missão 2, Sinal Perdido — meio-dia no cânion.*

![Missão 3 antes e depois](journey/13_luz_m3_posto_eco.jpg)
*Missão 3, Posto Avançado Eco — tarde.*

![Missão 4 antes e depois](journey/14_luz_m4_trincheiras.jpg)
*Missão 4, Linha de Trincheiras — céu encoberto de poeira. (Depois do segundo playtest a névoa e as rajadas de areia
desta missão foram retiradas: atrapalhavam a leitura.)*

![Missão 5 antes e depois](journey/15_luz_m5_fortaleza.jpg)
*Missão 5, Fortaleza Bastião — entardecer, com os postes nos cantos das muralhas.*

![Missão 6 antes e depois](journey/16_luz_m6_colmeia.jpg)
*Missão 6, Coração da Colmeia — interior escuro, com ninhos emitindo luz própria.*

O segundo playtest também pediu ajuste na luz: o entardecer estava escuro demais e os tiros brilhavam demais.

![Fortaleza Bastião após o ajuste do segundo playtest](journey/17_fortaleza_ajuste.jpg)
*Fortaleza ao fim da etapa 5 e depois do ajuste (`df1bfc0`): ambiente mais claro, postes a 40% com halo menor e
a muralha externa dois tiles mais para dentro.*

### Estruturas modeladas por código no Blender

Gerador, metralhadora de ponto (base + arma que gira) e relé foram **modelados por código** em
`tools/blender/props_scene.py` — formas simples, sem arquivos `.blend` nem modelos de terceiros — e renderizados com
o Blender **sem janela**, chamado por `tools/build_props.py`. A câmera ortográfica inclinada reproduz a mesma
projeção dos muros do jogo. Cada peça sai em três passes, 4× maiores que o sprite: cor chapada (a luz é a do jogo),
normais da câmera e uma máscara do que emite luz. O script reduz, limita a paleta, põe o contorno e grava
`<nome>.png`, `<nome>_n.png` e `<nome>_e.png`. Os renders brutos ficam em `art_src/blender/`.

![Passes do Blender para o gerador](journey/18_blender_gerador.jpg)
*Gerador: os três passes do Blender (cor, normais, emissão) e o sprite final. A parte emissiva é somada por cima e
continua acesa nos climas escuros.*

![Muros procedurais e o relevo](journey/19_muros.jpg)
*Muros e portões: texturas geradas por `tools/build_structures.py`, com o mapa de relevo ao lado.*

### Impacto

![Explosão](journey/20_explosao.jpg)
*Explosão disparada por `--fx-demo` ao lado do jogador: anel de luz, fumaça iluminada, faíscas e a onda de choque
que distorce a tela.*

![Aviso de dano](journey/21_dano.jpg)
*Quando o comandante local perde vida, a borda da tela pulsa em vermelho (`--hurt-demo`). É lido do estado; a
simulação não muda.*

### A regra que manteve o visual seguro

Tudo o que é visual **só lê** a simulação: não escreve nela e não usa o gerador aleatório do mundo (`Fx` tem o
próprio). Dois testes (`_test_visuals` e `_test_effects_keep_sim`) rodam a mesma missão com e sem a parte visual e
comparam o resultado. Isso garantiu que a reforma não quebrasse a rede nem o balanceamento.

Limites e custos medidos (GDD §10): o Godot aceita 16 luzes por item desenhado, então o chão foi cortado em blocos
de 128 px e clarões próximos são fundidos. Na Fortaleza o quadro passou de ~2,7 ms para ~3,6 ms, ainda no renderizador
*Compatibility*; com tudo ligado e sem V-Sync, ~388 FPS na tempestade de areia (m4) e ~328 no entardecer (m5). Um
menu de qualidade (Alto / Médio / Baixo) desliga as partes caras.

---

## 8. O manual de campo (tutorial ilustrado)

A tela de controles virou um **manual de campo** de cinco páginas (`02401d7`), que abre sozinho na primeira vez que o
jogador começa a missão 1 e fica no menu principal. As duas ilustrações foram geradas no Codex; os prompts estão em
`art_src/codex/tutorial/prompt_*.md` e terminam com a mesma exigência: designs originais, sem texto, sem logos.

![Ilustração de boas-vindas](journey/22_ilustracao_boas_vindas.jpg)
*Ilustração da página 1, gerada no Codex: o comandante diante de um mapa holográfico no posto fortificado, com o
enxame ao longe.*

![Ilustração do co-op](journey/23_ilustracao_coop.jpg)
*Ilustração da página "Jogando em grupo": quatro soldados de costas uns para os outros, cada um com a braçadeira
da cor do seu jogador.*

![Página de boas-vindas do manual](journey/24_manual_bem_vindo.jpg)
*Página 1: premissa, tropas = vidas, retorno do comandante, derrota e objetivo.*

![Página de controles do manual](journey/25_manual_controles.jpg)
*Página 2: teclas desenhadas para teclado e controle e as quatro ordens do pelotão.*

![Página "Conheça o inimigo"](journey/26_manual_inimigo.jpg)
*Página 4: cada inimigo com o sprite animado do próprio jogo e como ele ataca.*

Os controles também passaram por dois ajustes vindos do uso real (`fa2b09b`, `4ccbd2d`): os controles agora são
presos ao aparelho na ordem em que conectaram, e o jogador principal sempre pode usar um. A última correção foi
conferida com um controle Xbox real via Bluetooth.

---

## 9. Sete idiomas

O jogo foi feito em português do Brasil e ganhou mais seis idiomas: inglês (EUA), espanhol latino-americano,
português de Portugal, alemão, japonês e chinês simplificado. O trabalho seguiu o plano em [`I18N_PLAN.md`](I18N_PLAN.md):

1. **Extrair** (`82a2fed`): todo texto visível saiu do código para `i18n/strings.csv`, uma linha por frase com
   chave estável (`MENU_PLAY`, `M5_BRIEF_2`), e aparece com `L.t("CHAVE", {valor = x})`. Um teste acusa chave sem texto.
2. **Sistema** (`4057cc4`): idioma salvo, idioma do sistema na primeira execução, botão no menu, `--lang=xx`.
   Japonês e chinês aparecem no Windows pela fonte do sistema; embutir Noto CJK ficou para um lançamento em Linux.
3. **Traduzir** (`16053e4`): 276 frases em cada idioma, seguindo o [glossário](../i18n/GLOSSARY.md) — que fixa
   termos (matriarca → *matriarch*, *Matriarchin*, マトリアーク, 母巢虫…), tom militar, maiúsculas e o que não se traduz
   (o nome do jogo, nomes de teclas). Os rascunhos foram feitos por IA, um tradutor por idioma em paralelo, e juntados
   por `tools/merge_translations.py`, que recusa um idioma com frase faltando ou com `{valor}` diferente.
4. **Conferir**: um teste confere os `{valores}` dos sete idiomas e as telas de menu, briefing, manual e HUD foram
   fotografadas em todos eles, sem texto cortado.

![Menu em japonês](journey/27_menu_japones.jpg)
*Menu principal em japonês.*

![Manual em alemão](journey/28_manual_alemao.jpg)
*Página de apoio e dicas em alemão, o idioma que mais estica o texto.*

![Briefing em chinês](journey/29_briefing_chines.jpg)
*Briefing da Fortaleza Bastião em chinês simplificado.*

**Pendente**: japonês, chinês e alemão são **tradução preliminar** até revisão de um falante nativo; as telas de
rede e de resultado ainda não foram conferidas em todos os idiomas.

---

## 10. Jogar pela internet

O multiplayer em LAN funcionava, mas no primeiro teste real, **por VPN com outro jogador**, o convidado jogou com muito
lag. As duas internets eram boas e a VPN aguentava o tráfego: o problema estava no código de sincronização. Antes de
mexer, a IA pesquisou como jogos de ação fazem isso (previsão no cliente, reconciliação, *buffer* de interpolação) e
comparou com o que o jogo fazia. O diagnóstico teve quatro causas:

- **sem previsão**: o convidado só via o próprio soldado andar quando o host respondia, uma volta inteira de rede depois;
- o **controle de fluxo do ENet** descartava pacotes não confiáveis quando a rede oscilava;
- **snapshots grandes** (os muros iam em todos, ~1 KB na Fortaleza);
- o host aplicava **só o último comando** recebido e perdia os apertos que chegavam juntos.

**Etapa 1 — sincronização** (`6ba2757`, 14/11):
- cada comando ganhou um **número de sequência** e cada pacote leva os últimos 4 (redundância contra perda); o host os
  aplica um por quadro, numa fila, e devolve no snapshot o último que aplicou;
- o cliente **prevê** o próprio movimento e os próprios tiros na hora e, a cada snapshot, refaz os comandos que o host
  ainda não confirmou; a diferença que sobra é desfeita aos poucos, sem tranco;
- os muros saíram do snapshot e viraram **eventos** (só quando o dano muda de nível); na Fortaleza o snapshot caiu de
  ~1.050 para ~400 bytes;
- o atraso de desenho passou a **se adaptar** à variação medida da rede (5 a 16 quadros);
- um **simulador de rede ruim** (`--net-lag`, `--net-jitter`, `--net-loss`) permite testar lag sem sair do PC. Com
  120 ms de ping e 3% de perda, o erro da previsão ficou em 1–3 px e a perda medida de estados em 0,5–2,5%;
- **Tab** (ou View no controle) abre a tabela dos jogadores, como em qualquer FPS: papel, ping e perda de cada um, e no
  cliente o atraso de desenho, a variação e a correção da previsão.

**Etapa 2 — online por código de sala** (`522afae`). A ideia inicial era escrever um servidor de *relay* em Go ou Rust e
hospedar na Vercel. A pesquisa mostrou que não dá: a Vercel (como Netlify, Cloudflare Workers, Render e Railway) não
aceita UDP nem conexões abertas por muito tempo. A escolha foi o **[noray](https://github.com/foxssake/noray)** (MIT),
um servidor pequeno feito para o Godot:
- quem hospeda recebe um **código de 6 letras** (sem letras parecidas, como I e 1); os outros digitam o código;
- o noray troca os endereços e os dois lados "furam" o roteador para se conectar **direto**; se em 6 s não der, o
  tráfego passa pelo **relay** do próprio noray;
- a pasta `server/` tem o instalador para um VPS Ubuntu (`setup.sh`, serviço do systemd, portas no firewall) e um guia
  de onde hospedar (Oracle grátis em São Paulo, ou um VPS de US$ 5–10 por mês).

O caminho direto, o relay forçado e o código inexistente foram testados com um noray rodando no próprio PC. O servidor
público ainda não está no ar: enquanto isso, o jogo continua funcionando por IP (LAN ou VPN).

![Tela de rede com as duas formas de jogar](journey/36_rede_online.jpg)
*A tela de rede: online por código de sala (em cima) e por IP, para rede local ou VPN (embaixo).*

---

## 11. Um executável de verdade

Um colega mandou um print: ao abrir o `.exe`, aparecia o **gerenciador de projetos do Godot** em vez do jogo. A causa
estava no script de build, não no PC dele. Para fugir dos *modelos de exportação* (um pacote de 1,35 GB que o Godot
baixa à parte), o script copiava **o editor do Godot** e só trocava o nome para `Enxame2199.exe`. O editor só roda o
jogo quando acha o `.pck` com o mesmo nome ao lado; quem abria o exe de dentro do zip, ou copiava só o exe, caía no
gerenciador. Esse atalho também explicava o tamanho: **154 MB de editor** para **8 MB de jogo**.

A correção foi fazer do jeito do Godot (`f55caf4`): o dono instalou os modelos de exportação pelo próprio editor, o
preset de exportação passou a ser versionado no repositório (o mesmo do **Projeto → Exportar**) e o build virou um
`--export-release` com o `.pck` **embutido**: um único `Enxame2199.exe` de 108 MB, sem o editor dentro, com ícone,
nome e versão aplicados pelo exportador. A tela cheia, que o script remendava no `project.godot`, virou uma configuração
que só vale no build exportado. O script antigo de troca de ícone foi apagado.

Também se estudou um modelo de exportação compilado sob medida (sem 3D, sem física, só o renderizador usado), que
deve levar o exe para 25–40 MB. A decisão foi adiar: por enquanto o jogo é distribuído zipado (~40 MB).

---

## 12. Terceiro ciclo de playtest: dificuldade

Com amigos jogando, vieram pedidos bem objetivos (`54d115a`, `ea71426`, `f86fe38`):

**"A Fortaleza Bastião está muito fácil, no Soldado e no Veterano."** As missões ganharam uma **pressão por
dificuldade** (`settings.pressure`), que multiplica a frequência das hordas desde o início, o crescimento por minuto e o
menor intervalo. Na Fortaleza: Soldado ×1,3, Veterano ×1,5, Recruta igual. Na sonda, o bot do Soldado, que vencia 2 de
3, passou a cair por volta dos 180 s; o do Veterano, de ~170 s para ~115 s.

**"Com 2 ou 3 jogadores ficou fácil."** O enxame passou a **multiplicar pelo número de jogadores** (`Bal.PLAYER_SCALE`):
com 2 jogadores, ninhos e hordas vêm em dobro, a cota de abates dobra e cabem 6 matriarcas vivas em vez de 3. As
tropas não multiplicam, porque são do esquadrão. O briefing avisa, por exemplo, "3 jogadores: enxame ×3.0 e até 9
matriarcas".

**"No Posto Avançado Eco, depois que acabam os ninhos, fica fácil terminar."** Nasceu a **colmeia enfurecida**
(`hordes.after_nests`): quando o último ninho cai, aparece "A COLMEIA SE ENFURECEU!" e as hordas viram um fluxo
contínuo, dois grupos por onda, cada um por uma borda sorteada, até a evacuação. No teste automático, em 40 s chegam
mais de 4 vezes mais hordas do que com os ninhos de pé.

**"A Linha de Trincheiras está MUITO fácil; quase não preciso fazer nada."** Jogando, o dono percebeu o motivo: as
**metralhadoras montadas destruíam os ninhos sozinhas** lá do fundo. Elas escolhiam o alvo pela mesma função dos
soldados, que incluía ninhos. Agora só miram insetos, e os ninhos precisam ser destruídos a pé. A missão ganhou enxame
contínuo por três frentes desde os 10 s, a cota subiu de 400 para 650 abates e o Recruta ficou com pressão 0,7. Depois
de jogar de novo, o pedido foi reduzir em 10% o crescimento das hordas (`f86fe38`).

![Linha de Trincheiras com o enxame contínuo](journey/35_trincheiras_enxame.jpg)
*Linha de Trincheiras aos 45 s: grupos chegando por norte, leste e oeste ao mesmo tempo.*

---

## 13. Power-ups: a barra de apoio

O pedido veio com duas imagens de referência de HUD de jogos de estratégia em tempo real: **ajudar quem joga sozinho
ou perdeu todos os soldados**. Duas mudanças (`a2f91a7`):

**O "continuar" depois da derrota**, que já custava méritos, só repunha a contagem de tropas. Agora traz os
comandantes de volta na hora e **pousa um esquadrão de 5 soldados junto de cada um**.

**A barra de apoio.** O esquadrão gasta o **mérito da missão** (o que sobra ainda vai para a carreira no fim) para
chamar ajuda. Os efeitos reaproveitam os itens que já caíam no mapa; a novidade é poder escolher quando:

| Apoio | Custo | Recarga | Efeito |
|---|---|---|---|
| 1 Novo esquadrão | 80 | 30 s | buggies trazem 6 soldados até quem chamou |
| 2 Blindado | 120 | 60 s | robô aliado com canhão |
| 3 Granadas | 25 | 8 s | +3 granadas para quem chamou |
| 4 Ataque aéreo | 100 | 45 s | nave solta 4 soldados e bombardeia a faixa com mais insetos |

**O processo criativo.** A IA tirou um screenshot do jogo e mandou ao **Codex** junto com todo o contexto: a
resolução, as cores da HUD, os quatro apoios, os estados que a barra precisava mostrar (pronto, em recarga, sem
mérito) e a regra de não copiar a arte de nenhum jogo. Saíram duas imagens: um **conceito da tela** e uma **folha com os
quatro ícones** em fundo magenta. Os ícones foram recortados pelo `tools/process_art.py support_bar` e reduzidos para
64 px no **PhotoCraft**, um dos apps da ArtCraft que rodam sem janela pela linha de comando.

![Conceito do Codex e a primeira implementação no rodapé](journey/30_apoio_conceito_rodape.jpg)
*À esquerda, o conceito do Codex; à direita, a barra implementada seguindo o conceito, com nome, custo e tecla em cada
espaço.*

A primeira versão seguiu o conceito: uma barra no rodapé, com nome, custo e tecla em cada espaço. O dono não gostou:
**a barra escondia a parte de baixo do mapa**, justamente onde a luta acontece. O pedido foi "algo bem simples, um
ícone e um número, na parte de cima, perto do mérito". O número passou a ser a própria tecla (1 a 4) e as ordens diretas,
que usavam 1–4, foram para F1–F4. No controle, o dono sugeriu A, Y e X, mas A, B e X já são tiro, granada e ordem;
os apoios foram para o **direcional** (↑ → ↓ ←) e o analógico continuou movendo.

![Versão final da barra, na faixa de cima](journey/31_apoio_final.jpg)
*A versão final: quatro ícones com o número da tecla, à esquerda do mérito. Em recarga, uma varredura escura mostra os
segundos; sem mérito, o ícone apaga e o número fica vermelho; pronto, a borda fica âmbar.*

![Ícones do Codex e o resultado](journey/32_apoio_icones.jpg)
*A folha original do Codex e os ícones de 64 px que vão para o jogo (ampliados 4× para a imagem).*

Na rede, o pedido de apoio viaja no comando do jogador (que passou de 8 para 10 bytes) e as recargas voltam no
snapshot, para que todos vejam a mesma barra. O manual de campo ganhou as teclas novas.

![Manual de campo com os controles da barra de apoio](journey/34_manual_controles_apoio.jpg)
*A página de controles do manual: 1–4 para o apoio, F1–F4 para a ordem direta e o direcional no controle.*

Junto veio uma correção pedida no mesmo playtest: o **botão A do controle não confirmava nos menus**. O Godot desta
versão não liga o A ao "confirmar" por padrão; o A passou a confirmar e o B a voltar.

---

## 14. As cores dos jogadores

Com quatro comandantes e dezenas de soldados iguais na tela, era difícil achar o próprio boneco. O pedido: o uniforme do
jogador com detalhes na cor dele (`ea71426`).

O soldado não tem capacete; o uniforme inteiro é verde-oliva. Em vez de desenhar quatro folhas de sprite, a solução
foi uma **máscara calculada do próprio sprite**: o jogo marca os pixels de tecido do uniforme (os tons de oliva) e
deixa de fora pele, cabelo, botas e arma. Um shader troca só esses pixels pela cor do jogador, mantendo a luz e a
sombra do desenho. Se a arte do soldado mudar, a máscara acompanha sozinha. Os soldados da IA continuam verde-oliva.

A primeira tentativa ficou escura (o azul do P1 parecia verde-água); com o tom mais claro, as cores ficaram limpas. As
cores são as mesmas dos painéis da HUD e dos marcadores: P1 azul, P2 amarelo, P3 vermelho, P4 verde.

![Comandantes com o uniforme na cor de cada jogador](journey/33_cores_jogadores.jpg)
*Quatro jogadores: cada comandante na cor do seu P#, no meio dos soldados da IA, que continuam verde-oliva.*

---

## 15. Como a IA ajudou

### Os papéis

| Ferramenta | Papel |
|---|---|
| **Claude Code** | Desenvolvedor principal: escreveu o código GDScript, os shaders e as ferramentas Python, os testes e a documentação, e fez os commits (as linhas `Co-Authored-By` registram os modelos usados em cada etapa). Rodava o jogo sem janela para testar e com janela para tirar screenshot e **olhar o resultado** a cada mudança visual. |
| **Codex (OpenAI)** | Gerador de imagens (folhas de sprites, arte do menu, ilustrações do manual, ícone do jogo, conceito e ícones da barra de apoio) e revisor externo do código (a revisão registrada no GDD §11). |
| **ArtCraft (PhotoCraft)** | Editor de imagem comandado pela linha de comando: redução dos ícones da barra de apoio. |
| **Blender sem janela** | Renderizador das estruturas 3D, comandado por scripts que a própria IA escreveu. |
| **Subagentes em paralelo** | Tarefas independentes divididas entre vários agentes ao mesmo tempo, por exemplo um tradutor por idioma. |
| **O dono do projeto** | Direção: a ideia, a regra de IP, os playtests, o que estava chato, fácil, escuro ou confuso, e as decisões de produto (espanhol latino, chinês simplificado, manter o nome do jogo). |

### O que funcionou

- **Testes e screenshots a cada passo.** A suíte cresceu junto com o jogo (de 32 verificações no porte para 99 e depois 153) e todo
  commit diz quantas passam. Mudança visual sem screenshot não era considerada pronta (`CLAUDE.md`, regra 6).
- **Regras escritas para a IA.** O `CLAUDE.md` concentra o que não pode ser esquecido: balanceamento só em `bal.gd`,
  missões só em `missions.gd`, nada de texto no código, efeitos só por `world.sfx()` e companhia, o visual só lê a
  simulação. Cada regra nasceu de um problema real (por exemplo, campos de fluxo recalculados todo quadro).
- **Ferramentas de diagnóstico próprias** (`--probe`, `--timeline`, `--loopback`, `--shot-all`, `--seed`,
  `--fx-demo`) transformaram "acho que está difícil" em números e "acho que está bonito" em imagens comparáveis.
- **Arte em pipeline, não à mão.** Como cada sprite sai de um script, trocar uma folha do Codex ou mexer no Blender
  regenera tudo com um comando, incluindo os mapas de relevo.
- **Arquitetura pensada para o futuro.** Separar simulação de apresentação no início tornou viáveis a rede e a reforma
  visual sem reescrever a lógica.

### O que precisou de direção humana

- **Diversão e dificuldade.** Defesas sem inimigos, a Fortaleza fácil demais e depois "quero um enxame contínuo": tudo
  isso veio de jogar. A IA sabe medir, mas não sabe o que é gostoso de jogar.
- **Gosto visual.** O entardecer escuro demais, o brilho dos tiros, a névoa que atrapalhava nas trincheiras.
- **Bugs de uso real.** Muros sumindo com builds diferentes na rede, o controle indo para o jogador errado com quatro
  pessoas, aranhas presas na rocha.
- **Decisões de produto e de idioma**, e a revisão nativa das traduções, que ainda está pendente.
- **Onde a interface atrapalha.** O conceito do Codex e a primeira barra de apoio estavam corretos tecnicamente, mas
  escondiam a parte de baixo do mapa; só quem jogou viu isso.
- **O detalhe que quebra a missão.** As metralhadoras limpando os ninhos sozinhas na Trincheira só apareceram jogando:
  para o bot da sonda, a missão parecia difícil.
- **O mundo fora do código.** O exe que abria o gerenciador do Godot no PC de um colega e o lag numa VPN real.

### Lições

1. Escreva as regras do projeto num lugar que a IA lê sempre; elas valem mais do que repetir instruções.
2. Peça teste para cada mecânica nova e screenshot para cada mudança visual — e olhe as imagens.
3. Dê à IA formas de medir (bots, sondas, linhas do tempo, perfis de desempenho).
4. Separe simulação de apresentação cedo; isso paga a rede, o visual e os testes.
5. Jogue. O playtest humano foi o que mais mudou o jogo.
6. Use a IA de imagem para o **conceito**, não para a decisão: o conceito da barra de apoio foi ótimo para começar e
   mudou depois do primeiro playtest.
7. Faça o build do jeito oficial da ferramenta. O atalho (copiar o editor) economizou um download e custou um bug no PC
   de outra pessoa.

---

## 16. Números

Medidos no commit `f86fe38` (23/11/2026). Entre parênteses, os valores no commit `16053e4` (13/11), quando este
documento foi escrito pela primeira vez.

| Item | Valor |
|---|---|
| Período | 11 a 23 de novembro de 2026 (primeiro commit 11/11 21:28, último 23/11 00:02) |
| Commits | 28 (18) |
| Arquivos no repositório | ~303 (239) |
| GDScript | 41 arquivos, 12.368 linhas, 10.248 sem linhas em branco e comentários (38 arquivos, 10.621 linhas) |
| Shaders | 8 arquivos, 213 linhas (7, 198) |
| Ferramentas Python | 8 scripts, 1.491 linhas (7, 1.347) |
| Testes | 153 verificações em 32 grupos, `tests/sim_tests.gd` com 1.013 linhas, 0 falhas (99 em 22) |
| Evolução dos testes | 32 no porte → … → 99 → 118 (rede) → 127 (escala por jogador) → 144 (barra de apoio) → 153 |
| Missões | 6, com 6 climas (amanhecer, meio-dia, tarde, tempestade, entardecer, colmeia) |
| Textos | 323 frases × 7 idiomas (276) |
| Imagens geradas no Codex | 12 (9): + ícone do jogo, conceito da barra de apoio e folha de ícones |
| Estruturas do Blender | 4 peças × 3 passes = 12 renders |
| Simulação | 0,32–1,22 ms por quadro conforme a missão; 6,3 ms com 200 insetos |
| Quadro com a reforma visual | ~3,6 ms (antes ~2,7 ms) na Fortaleza; ~328–388 FPS sem V-Sync |
| Rede | snapshots a 30 Hz; Fortaleza ~400 bytes (antes ~1.050); comando de 10 bytes, com os 4 últimos repetidos |
| Executável | 1 arquivo de 108–109 MB (antes, 154 MB de editor + 8 MB de jogo); ~40 MB zipado |
---

*As capturas do estado atual e da primeira versão foram tiradas para este documento em cópias temporárias do
repositório (commits `16053e4` e `fa24dab`). As das seções 10 a 14 foram tiradas na branch `support-bar`
(`f86fe38`); o conceito e os ícones da barra de apoio estão em `art_src/codex/support_bar/`. As comparações de antes e depois da luz vêm de `docs/shots/`, e as das
missões novas, de `docs/screenshots/`.*
