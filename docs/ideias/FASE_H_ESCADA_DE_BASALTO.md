# Ideia: fase H, "A Escada de Basalto"

> **Proposta de 2026-12-12, não implementada.** Depende do motor de mapas com rolagem
> (`docs/ideias/MAPAS_COM_ROLAGEM.md`) e reaproveita o Desembarque (poleiros, arqueiras, casamata, objetivo
> `demolish`). Ideia de partida do Codex (gpt-6-sol); mapa, números e regras desta sessão.
>
> **IP:** exploração com câmera que rola é recurso de gênero. Nomes, textos, mapas e arte destes documentos são novos; nenhum asset de outro jogo é usado nem consultado.

| | |
|---|---|
| **Objetivo** | `demolish`: derrubar a casamata no alto da escarpa |
| **Mapa** | 40×80 casas (1 tela de largura, 4 de altura), quatro patamares de basalto em zigue-zague |
| **Rolagem** | só vertical: a câmera sobe com o grupo |
| **Tema / clima** | cânion (`canyon`) / entardecer (`dusk`) |
| **Mecânicas novas** | nenhuma além do motor; poleiros virados para baixo (a regra do poleiro já escolhe a face livre) |
| **Entra** | depois do Desembarque: é a continuação dele (a colmeia recuou para a escarpa) |

## Como joga

Cada patamar é uma faixa de rocha de duas casas que atravessa o mapa. Ela tem uma rampa larga num lado, onde o
tanque passa e onde há teias, e uma fenda de uma casa no outro, só para a infantaria. As rampas alternam de lado,
então a subida é um zigue-zague. Dois poleiros cravados na face de baixo de cada patamar atiram em quem sobe, e só
aparecem quando o patamar entra na tela.

1. **Pé da escarpa (0–60 s).** O pelotão sobe para o 1º terraço. O tanque tem de ir pela rampa larga, do lado
   oposto aos poleiros, e a infantaria pode cortar caminho pela fenda debaixo do fogo.
2. **Terraços do meio (60–240 s).** Ninhos e sentinelas dormindo nos terraços. Cada rampa que o grupo atravessa
   revela os poleiros do patamar de cima já atirando. É hora de montar sacos de areia no terraço e cobrir a rampa.
3. **O topo (240 s em diante).** A última rampa mostra a muralha em U com a casamata dentro, uma entrada só e um
   ninho do lado. A casamata só cai com explosivos, então granadas, tanque e ataque aéreo precisam chegar inteiros
   lá em cima.

## Planta baixa

![Planta baixa da fase H](img/fase_h_escada_de_basalto.png)

Fonte: os blocos `mapa` e `planta` abaixo (`python -I tools/render_plan.py docs/ideias/FASE_H_ESCADA_DE_BASALTO.md`).
Conferido por script: o tanque alcança todos os blocos 2×2, inclusive a casamata, e os poleiros têm casa vizinha a pé.

```mapa
########################################
#......................................#
#...........################...........#
#...........#..............#...........#
#....5......#..............#.....N.....#
#...........#.......Q......#...........#
#...........#..............#...........#
#.......###.#..............#.###.......#
#.......###.#..............#.###.......#
#...........#####......#####...........#
#......................................#
#......................................#
#.....D................................#
#.................................D....#
#......................................#
#......................................#
####w.....w################.############
####.......######P#########.###P########
#......................................#
#......................................#
#......................................#
#......................................#
#.....N...................##...........#
#.........................##...........#
#...........####..........##...........#
#...........####..........##...........#
#.........................##...........#
#......................................#
#.................................D....#
#......................................#
#...................6..................#
#......................................#
###########.#################w.....w####
###########.##P#######P######.......####
#......................................#
#......................................#
#......................................#
#......................................#
#...................####...............#
#......................................#
#.....###..............................#
#.....###..............................#
#..............................##......#
#..............................##......#
#....D.............................3...#
#......................................#
#......................................#
#......................................#
####w.....w#################.###########
####.......######P##########.##P########
#......................................#
#......................................#
#......................................#
#......................................#
#................................N.....#
#......................................#
#.............####.....................#
#.............####.....................#
#.......................##.............#
#.......................##.............#
#....6..................##.............#
#......................................#
#......................................#
#......................................#
#########.###################w.....w####
#########.####P#######P######.......####
#......................................#
#......................................#
#......................................#
#.............................##.......#
#.....###.....................##.......#
#.....###..............................#
#.................####.................#
#.......................s..............#
#................s.....................#
#...................C..R...............#
#...............s......................#
#.................s...s................#
#......................................#
########################################
```

```planta
{
 "titulo": "Fase H · A Escada de Basalto",
 "subtitulo": "objetivo: demolish (casamata Q) · mapa 40×80 com rolagem vertical (1×4 telas)",
 "tema": "canyon",
 "saida": "fase_h_escada_de_basalto.png",
 "pontos": [
  [
   20,
   75,
   "Pouso no pé da escarpa",
   [
    4,
    2
   ]
  ],
  [
   32,
   64,
   "Rampa larga (o tanque passa), com teias",
   [
    4,
    -3
   ]
  ],
  [
   9,
   64,
   "Fenda de 1 casa: atalho da infantaria",
   [
    -4,
    -3
   ]
  ],
  [
   14,
   65,
   "Poleiros na face do patamar: aparecem quando a câmera sobe",
   [
    3,
    4
   ]
  ],
  [
   33,
   54,
   "Ninho no 1º terraço",
   [
    -4,
    3
   ]
  ],
  [
   7,
   48,
   "Rampa do 2º patamar, do lado oposto",
   [
    4,
    -3
   ]
  ],
  [
   5,
   44,
   "Sentinela dormindo",
   [
    4,
    2
   ]
  ],
  [
   32,
   32,
   "Rampa do 3º patamar",
   [
    -4,
    -3
   ]
  ],
  [
   34,
   28,
   "Sentinela dormindo",
   [
    -4,
    2
   ]
  ],
  [
   6,
   22,
   "Ninho do 3º terraço",
   [
    4,
    2
   ]
  ],
  [
   7,
   16,
   "Última rampa",
   [
    4,
    -3
   ]
  ],
  [
   20,
   9,
   "Entrada da muralha",
   [
    5,
    3
   ]
  ],
  [
   20,
   5,
   "Casamata: só explosivo derruba",
   [
    0,
    -3
   ]
  ],
  [
   33,
   4,
   "Ninho do topo",
   [
    -3,
    4
   ]
  ]
 ],
 "notas": [
  [
   "azul",
   "Rolagem vertical: a câmera sobe com o grupo; cada patamar tapa o de cima até alguém chegar na rampa."
  ],
  [
   "vermelho",
   "Poleiros cravados na face de baixo de cada patamar atiram em quem sobe; as arqueiras acordam quando o patamar entra na tela."
  ],
  [
   "roxo",
   "Casamata: 400 PV, só explosivo. Sacos de areia nos terraços seguram a subida."
  ]
 ],
 "hordas": "",
 "setas": [
  [
   20,
   79,
   "s"
  ]
 ],
 "zonas": [
  [
   12,
   2,
   27,
   9,
   "roxo",
   "muralha da casamata"
  ]
 ],
 "telas": [
  [
   0,
   60,
   "tela 1: pouso"
  ],
  [
   0,
   40,
   "tela 2"
  ],
  [
   0,
   20,
   "tela 3"
  ],
  [
   0,
   0,
   "tela 4: casamata"
  ]
 ],
 "rotas": [
  [
   [
    20,
    74
   ],
   [
    32,
    67
   ],
   [
    32,
    62
   ],
   [
    8,
    51
   ],
   [
    8,
    46
   ],
   [
    32,
    35
   ],
   [
    32,
    30
   ],
   [
    7,
    19
   ],
   [
    7,
    14
   ],
   [
    20,
    10
   ],
   [
    20,
    7
   ]
  ]
 ]
}
```

## Números iniciais

- 8 poleiros (2 por patamar) com 2 arqueiras cada; as arqueiras de um patamar só começam a atirar quando ele
  entra na tela (zona dormindo), senão a subida inteira atiraria no pouso.
- Sem a regra do Veterano forçado (ao contrário do Desembarque): a dificuldade escolhida vale normal.
- Reforço: o esquadrão da barra de apoio desce de nave no terraço mais alto já alcançado.

## Testes

- `_test_vertical_camera`: com o grupo no pé, a tela mostra só o 1º patamar; no topo, só a casamata.
- `_test_perch_faces_down`: o poleiro numa face de baixo põe as arqueiras abaixo dele.
- Sonda `--probe-assault=mh` (a do Desembarque, com o bot subindo pelas rampas).
