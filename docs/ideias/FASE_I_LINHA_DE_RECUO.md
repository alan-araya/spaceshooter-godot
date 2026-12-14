# Ideia: fase I, "A Linha de Recuo"

> **Proposta de 2026-12-12, não implementada.** Depende do motor de mapas com rolagem
> (`docs/ideias/MAPAS_COM_ROLAGEM.md`) e de 2 mecânicas novas (objetivo `evacuate` e frente de pressão). Ideia de
> partida do Codex (gpt-6-sol); mapa, números e regras desta sessão.
>
> **IP:** exploração com câmera que rola é recurso de gênero. Nomes, textos, mapas e arte destes documentos são novos; nenhum asset de outro jogo é usado nem consultado.

| | |
|---|---|
| **Objetivo** | `evacuate` (**novo**): chegar à extração `E` e segurar a zona até a nave, com pelo menos um comandante vivo |
| **Mapa** | 120×24 casas (3 telas de largura e um pouco de altura), quatro bolsões de muro abertos para o leste |
| **Rolagem** | horizontal, para o leste; um pouco de vertical |
| **Tema / clima** | deserto (`desert`) / entardecer (`dusk`) |
| **Mecânicas novas** | **frente de pressão** (o enxame toma setores atrás do grupo) e **`evacuate`** |
| **Entra** | depois da Linha de Trincheiras (M6): agora é recuar, não segurar |

## Como joga

Uma patrulha foi cercada no oeste e precisa chegar à extração a leste. Entre os dois há quatro bolsões: arcos de
muro com duas metralhadoras de ponto, abertos para o lado da retirada e com um portão que deixa humano entrar e
segura inseto. O enxame vem do oeste como uma **frente**. A cada ~40 s ela toma o setor seguinte, com aviso 10 s
antes, e as hordas passam a nascer dentro do setor tomado. Ficar parado é ser engolido; correr demais é chegar sem
pelotão.

1. **O cerco (0–60 s).** O grupo começa dentro do 1º bolsão, já atacado. Segura um pouco com as metralhadoras e
   recua quando a frente avisa.
2. **A passagem fechada (60–200 s).** Entre o 2º e o 3º bolsão, o caminho do meio está fechado por teias. Os
   desvios de 2 casas pelo norte e pelo sul servem ao tanque, mas são mais longos. Quem para para queimar as teias
   ganha tempo de caminho e perde tempo de frente.
3. **A última posição (200 s em diante).** O 4º bolsão é o último abrigo antes da extração. Na zona de `E`, a nave
   chega em 30 s, enquanto a frente alcança o bolsão logo atrás.

## Planta baixa

![Planta baixa da fase I](img/fase_i_linha_de_recuo.png)

Fonte: os blocos `mapa` e `planta` abaixo (`python -I tools/render_plan.py docs/ideias/FASE_I_LINHA_DE_RECUO.md`).
Conferido por script: o tanque alcança todos os blocos 2×2 e a extração.

```mapa
########################################################################################################################
..................#####.......................#######.........................#####.....................###............#
..................#####.......................#######.........................#####.....................###............#
..................#####.......................#######.....^...................#####.......^.............###............#
..................#####.......6...............#######.........................#####.....................###............#
..................#####.......................#######...........4.............#####....................................#
..................#####.............................................................................2..................#
........======....................======..........................======....................======.....................#
........=.........................=...........#######.............=.........................=...................=......#
........=.s.......................=.T.........#######.............=.T.......................=.T.................=......#
........=s..s.....................=...........#######.............=.........................=..........................#
........+....R....................+...........w.....w.............+.........................+.......................E..#
........+C.s................^.....+...........w.....w.............+.....................3...+..........................#
........=.........................=...........#######.............=.........................=..........................#
........=.T.s.....................=.T.........#######.............=.T.......................=.T.................=......#
........=.s.......................=...........#######.............=.........................=...................=......#
........======....................======..........................======....................======.....................#
..................#####................................................................................................#
..................#####.......................#######.........................#####....................................#
..................#####.......................#######.......1.................#####.....................###............#
..................#####.......................#######.....^...................#####.......^.............###............#
..................#####.......................#######.........................#####.....................###............#
..................#####.......................#######.........................#####.....................###............#
########################################################################################################################
```

```planta
{
 "titulo": "Fase I · A Linha de Recuo",
 "subtitulo": "objetivo: evacuate (novo) · mapa 120×24 com rolagem horizontal (3 telas) · frente de pressão (nova)",
 "tema": "desert",
 "saida": "fase_i_linha_de_recuo.png",
 "pontos": [
  [
   9,
   12,
   "Pouso dentro do 1º bolsão: o grupo foi cercado aqui",
   [
    3,
    -5
   ]
  ],
  [
   8,
   11,
   "Portão: humano atrasado entra, inseto não",
   [
    -2,
    -5
   ]
  ],
  [
   10,
   14,
   "Metralhadoras de ponto em todo bolsão",
   [
    2,
    5
   ]
  ],
  [
   38,
   12,
   "2º bolsão",
   [
    0,
    -6
   ]
  ],
  [
   49,
   11,
   "Passagem do meio fechada por teias",
   [
    0,
    -6
   ]
  ],
  [
   49,
   6,
   "Desvio norte de 2 casas (tanque)",
   [
    4,
    -3
   ]
  ],
  [
   49,
   17,
   "Desvio sul de 2 casas",
   [
    4,
    3
   ]
  ],
  [
   70,
   12,
   "3º bolsão",
   [
    0,
    -6
   ]
  ],
  [
   96,
   12,
   "4º bolsão: o último antes da extração",
   [
    0,
    -6
   ]
  ],
  [
   116,
   11,
   "Extração: segurar a zona até a nave",
   [
    -2,
    6
   ]
  ],
  [
   60,
   19,
   "Reforço no caminho",
   [
    3,
    2
   ]
  ]
 ],
 "notas": [
  [
   "vermelho",
   "Frente de pressão: a cada ~40 s o enxame toma o setor seguinte, com aviso 10 s antes. Quem fica para trás é engolido."
  ],
  [
   "azul",
   "A câmera rola para leste com o grupo. Dá para recuar mais rápido que a frente, não para ficar parado."
  ],
  [
   "cinza",
   "Objetivo novo evacuate: chegar a E e segurar a zona até a nave; vence com pelo menos um comandante vivo."
  ]
 ],
 "hordas": "",
 "setas": [
  [
   0,
   3,
   "w"
  ],
  [
   0,
   12,
   "w"
  ],
  [
   0,
   20,
   "w"
  ]
 ],
 "zonas": [
  [
   0,
   1,
   17,
   22,
   "vermelho",
   "a frente começa aqui"
  ],
  [
   108,
   7,
   118,
   16,
   "verde",
   "extração"
  ]
 ],
 "telas": [
  [
   0,
   2,
   "tela 1: cerco"
  ],
  [
   40,
   2,
   "tela 2"
  ],
  [
   80,
   2,
   "tela 3: retirada"
  ]
 ],
 "rotas": [
  [
   [
    10,
    12
   ],
   [
    22,
    12
   ],
   [
    38,
    12
   ],
   [
    44,
    9
   ],
   [
    49,
    6
   ],
   [
    56,
    7
   ],
   [
    70,
    12
   ],
   [
    96,
    12
   ],
   [
    115,
    11
   ]
  ]
 ]
}
```

## Mecânicas novas

### Frente de pressão (`settings.front`)

- O mapa é dividido em setores por coluna, por exemplo `front = { sectors = [18, 46, 78, 104], every = 40, warn = 10 }`.
- A frente começa no setor 0. A cada `every` segundos ela avança um setor, avisando `warn` segundos antes
  (aviso e faixa vermelha no minimapa).
- Dentro dos setores tomados, as hordas nascem nas bordas e nas tocas do próprio setor e os ninhos acordam.
  Muros e metralhadoras de lá passam a valer só como obstáculo.
- A frente não depende da câmera nem da posição dos jogadores, só do tempo, o que é bom para a rede.

### Objetivo `evacuate`

- O grupo vence quando algum comandante fica `wait` segundos na zona de `E`, reaproveitando a espera da nave do
  Templo (`extraction_wait`), mas sem cristal.
- Derrota se as tropas e os comandantes acabarem, como hoje.
- Soldados vivos na zona dão mérito extra.

## Testes

- `_test_front_advances`: a frente avança no tempo certo, avisa antes, e as hordas passam a nascer no setor
  tomado.
- `_test_evacuate`: ficar na zona de `E` pelo tempo dá vitória; sair zera o relógio.
- Sonda `--probe-retreat=mi`: bot que recua de bolsão em bolsão quando a frente avisa.
