# Ideia: mapas com rolagem e três fases para eles

> **Proposta de 2026-12-12, não implementada.** Hoje todo mapa é uma tela fixa de 40×20 casas (1280×640 px). A
> proposta é ter mapas maiores, com a câmera seguindo o grupo e mostrando zonas novas quando ele chega perto da
> beirada. As ideias de missão saíram de uma rodada com o Codex (gpt-6-sol), que leu o GDD e propôs seis. A escolha
> de três, os mapas, os números e o plano técnico são desta sessão.
>
> **IP:** câmera que rola e exploração com névoa são recursos de gênero. Nomes, textos, mapas e arte destes
> documentos são novos; nenhum asset de outro jogo é usado nem consultado.

## As três fases escolhidas

| Fase | Mapa | Rolagem | Objetivo | Novidade | Documento |
|---|---|---|---|---|---|
| **G · O Cristal do Reator** (era "O Pomar de Pedra"; em desenvolvimento) | 80×40 (2×2 telas) | nos dois sentidos | `reactor` (novo): buscar o cristal no fundo do mapa, levá-lo ao reator e segurar a base 2 min | base em 3 anéis de muro na primeira tela, cerco no ritmo do Bastião | [FASE_G_CRISTAL_DO_REATOR.md](FASE_G_CRISTAL_DO_REATOR.md) |
| **H · A Escada de Basalto** | 40×80 (1×4 telas) | vertical | `demolish` (casamata no topo) | subida em zigue-zague, poleiros atirando de cima, continuação do Desembarque | [FASE_H_ESCADA_DE_BASALTO.md](FASE_H_ESCADA_DE_BASALTO.md) |
| **I · A Linha de Recuo** | 120×24 (3 telas) | horizontal | `evacuate` (**novo**) | retirada com uma **frente de pressão** que toma os setores atrás do grupo | [FASE_I_LINHA_DE_RECUO.md](FASE_I_LINHA_DE_RECUO.md) |

Por que estas três:
- Cobrem as três formas de rolagem (aberta, vertical e horizontal). Os problemas de câmera, névoa e caminho do
  tanque aparecem cedo, e numa forma de cada vez.
- Têm três ritmos diferentes: explorar sem pressa, subir debaixo de fogo e fugir de uma frente que não para.
- A G e a H só usam objetivos que já existem. A I é a única com regra nova, e a mais diferente de tudo que o jogo
  tem.

O Codex recomendava começar por G, H e **O Fio Partido** (relés num corredor horizontal). Troquei o Fio Partido
pela Linha de Recuo porque o corredor com relés repete a M2 e a Linha de Recuo dá à rolagem um motivo próprio: o
chão atrás de você deixa de ser seu.

### As seis ideias do Codex (resumo)

1. **O Fio Partido.** 120×24: três relés ao longo de um cabo enterrado, cada trecho com um jeito diferente de o
   enxame chegar.
2. **O Pomar de Pedra.** Escolhida (G). O dono trocou depois por "O Cristal do Reator": buscar o cristal e
   segurar a base, no mesmo tamanho de mapa.
3. **A Escada de Basalto.** Escolhida (H).
4. **Trilho de Duas Margens.** 112×32: escolta que precisa reconhecer qual de duas estradas está livre antes de
   mandar o comboio. A mecânica nova seria a escolha de rota.
5. **O Centro Oco.** 64×64: cristal no meio de anéis de rocha, com a extração num setor que ninguém explorou.
6. **A Linha de Recuo.** Escolhida (I).

Quatro e cinco são boas candidatas para uma segunda leva.

---

## O motor da rolagem (o que precisa existir antes das fases)

Hoje o tamanho do mundo é fixo (`Bal.COLS/ROWS/WORLD_W/WORLD_H`, usado em 13 arquivos) e o `GameRoot` desenha o
mapa inteiro em (0, 48) (GDD §8, "Câmera"). A simulação já não depende da câmera, então a mudança é mais de
apresentação do que de regra.

### 1. Mapa de qualquer tamanho
- `missions.gd`: o mapa continua em linhas de caracteres, de qualquer largura e altura (todas iguais).
  O `validate` passa a checar só a consistência.
- `Grid`, `SpatialHash` e chão saem do tamanho do mapa: `world.size` no lugar de `Bal.WORLD_W/H`.
- O snapshot guarda a posição em meio pixel com int16, o que dá até 16 383 px (512 casas). Folga de sobra.

### 2. Câmera compartilhada (1–4 jogadores numa tela)
- Uma `Camera2D` segue o centro dos comandantes vivos deste PC, presa às bordas do mapa.
- Quando o grupo se espalha além de ~26×12 casas, afasta devagar até 0,8×.
- No limite (~32×16 casas), quem tenta sair da tela é segurado na borda: aparece uma faixa de aviso e o
  comandante não passa. É o jeito clássico de co-op local numa tela só.
- Em rede, cada máquina tem a sua câmera seguindo o próprio comandante, sem trava.
- O tremor de tela e o pós-processamento continuam iguais (o `Stage` já trabalha sobre o viewport).

### 3. Névoa e descoberta
- Cada casa tem um de três estados: **nunca vista** (preta), **já vista** (escurecida, mostra terreno e
  estruturas, mas não insetos) ou **à vista** (normal).
- A visão sai dos humanos: raio de ~10 casas, e rocha e muro bloqueiam.
- O mapa de casas vistas é do time inteiro. O host é a autoridade e manda as casas novas por evento confiável
  (`reveal`). É pouco dado, porque só cresce.
- A névoa é desenho, não regra: uma textura de 1 pixel por casa, ampliada com borda suave por cima do chão. A
  simulação não lê a névoa, exceto nas zonas dormindo (abaixo).

### 4. Zonas dormindo (o que dá a surpresa e o desempenho)
- Ninho, sentinela, poleiro e inseto parado numa casa **nunca vista** não age até a casa ser vista ou até um
  humano chegar a 8 casas. Quando acorda, tem um tempo de reação de 1 a 3 s.
- Isso dá a surpresa da descoberta e deixa barato um mapa com 6× mais casas: só o que acordou entra no `tick`.

### 5. Hordas, campos de fluxo e tanque
- As hordas nascem em **tocas** (marcador novo no mapa) e nas bordas fora da vista de todos os jogadores, sempre
  com caminho válido até eles. É a regra de hoje, `_edge_spawn_point` com `ff_bug`, aplicada fora da tela.
- **Campos de fluxo.** Num mapa de 80×40 cada campo custa ~4× o de hoje. A proposta:
  - calcular só numa **janela ativa**: a área da câmera mais 15 casas de margem, recortada do mapa;
  - inseto fora da janela anda pelo caminho por casas (`path_next`) até entrar nela;
  - a CLAUDE.md, regra 8, continua valendo: um campo a cada 4 quadros, pulando os sem uso.
- **Tanque.** A busca por blocos 2×2 já é uma busca em largura barata; nos mapas grandes, limitar a 1 500 nós.

### 6. Minimapa e setas
- O minimapa fica no canto do HUD, com 1 pixel por casa e o mapa de casas vistas. Mostra os comandantes nas
  cores dos jogadores, os alvos do objetivo já descobertos e a faixa da frente de pressão (fase I).
- Uma seta na borda da tela aponta o alvo do objetivo quando ele está fora da tela.

### 7. Rede
- O host continua com a autoridade.
- O snapshot passa a levar só as entidades perto das câmeras dos jogadores (com margem), além das que alguém já
  vê. Hoje vai tudo, e num mapa grande o pacote cresceria demais.
- Muros, teias, sacos e casas vistas continuam indo por evento confiável, para que um cliente que não estava
  olhando não perca a mudança.

### 8. Ordem de implementação

> **Estado em 2026-12-12 (com a fase G):**
> - **Feito:**
>   - passo 1, mapa de qualquer tamanho;
>   - passo 2, câmera e trava, ainda sem zoom;
>   - passo 3, névoa de três estados e minimapa, com visão por raio e ainda sem paredes bloqueando;
>   - do passo 4, os ninhos dormindo.
> - **Falta:**
>   - a janela ativa dos campos de fluxo (o desempenho do 80×40 ficou bom sem ela);
>   - o passo 5, rede por interesse (a névoa já é calculada no cliente).

| # | Passo | Tamanho |
|---|---|---|
| 1 | Mapa de qualquer tamanho (`world.size`, `validate`, chão) e uma missão de teste 80×40 vazia | médio |
| 2 | Câmera compartilhada com zoom e trava + seta para o objetivo | médio |
| 3 | Névoa (três estados) + minimapa | médio |
| 4 | Zonas dormindo + tocas + janela ativa dos campos de fluxo | grande |
| 5 | Rede: entidades por interesse e evento `reveal` | médio |
| 6 | Fase G (só dados e balanceamento) | pequeno |
| 7 | Fase H (dados, poleiros virados para baixo) | pequeno |
| 8 | Fase I (frente de pressão e `evacuate`) | médio |

Testes do motor:
- `_test_big_map` valida e carrega um mapa 80×40; o tanque alcança tudo.
- `_test_camera_leash`: com 2 jogadores, quem tenta sair da tela fica preso na borda.
- `_test_fog_reveal`: as casas atrás de uma rocha não aparecem.
- `_test_sleeping_zone`: um ninho que ninguém viu não solta inseto.
- `_test_loopback_big`: o cliente recebe as casas vistas e as entidades perto da câmera dele.
- Desempenho: o perfil do `World.update` num mapa 80×40 cheio não pode passar de 1,5× o da M5 de hoje.

## Decisões

1. **Co-op local numa tela:** trava nas bordas (adotado para começar).
2. **Névoa:** três estados (adotado para começar).
3. **Onde entram (em aberto):** como fases da campanha (G cedo, H depois do Desembarque, I depois da M6) ou como uma
   campanha separada só de mapas grandes?
