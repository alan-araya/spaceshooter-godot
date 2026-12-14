# Ideia: fase G, "O Cristal do Reator" (a primeira com mapa que rola)

> **Primeira versão jogável em 2026-12-12** (missão 11, `mg`; detalhes e números da sonda no GDD §4.6).
> Ficou para depois: zoom da câmera, paredes bloqueando a visão, campos de fluxo só na janela ativa e rede por
> interesse (o snapshot ainda leva tudo).
>
> **Plano original de 2026-12-12.** É a versão do dono para o mapa 80×40 que antes era "O Pomar de Pedra":
> buscar um cristal no fundo do mapa, levá-lo ao reator da base e segurar a base por 2 minutos de hordas. Motor da
> rolagem em `docs/ideias/MAPAS_COM_ROLAGEM.md`; decisões tomadas lá: trava nas bordas da tela no co-op local e
> névoa com três estados.
>
> **IP:** nomes, textos, mapa e arte deste documento são novos; nenhum asset de outro jogo é usado nem consultado.

| | |
|---|---|
| **Objetivo** | `reactor` (**novo**): pegar o cristal `K`, levá-lo ao reator `G` e segurar a base até a contagem de 2 min acabar, com o reator de pé |
| **Mapa** | 80×40 casas (2×2 telas). A base ocupa uns 2/3 da primeira tela (colunas 1–26, linhas 22–38) |
| **Base** | 3 anéis de muro com portões de 2 casas desalinhados (como no Bastião), 7 metralhadoras de ponto, reator no canto inferior esquerdo |
| **Fora da base** | 8 ninhos que dormem até serem vistos, cristas com passagens (teias), o cristal num altar no canto nordeste guardado por sentinelas |
| **Tema / clima** | deserto (`desert`) / tarde (`afternoon`) |
| **Entra** | missão 11, antes do Coração da Colmeia |

## Como joga

1. **A busca.** Só a base começa revelada. O grupo sai pelo portão leste ou pelo norte e atravessa setores com
   ninhos. Cada ninho dorme até alguém vê-lo e então começa a soltar bandos. Hordas leves vêm das tocas das bordas
   (norte, leste e sul), sempre fora da vista. As cristas só abrem em passagens com teias.
2. **O cristal.** No canto nordeste, o altar é guardado por sentinelas dormindo e teias. Pegar o cristal soa o
   alarme: as sentinelas acordam e as hordas apertam na volta, como nas fases de cristal. O portador anda mais
   devagar e não atira.
3. **A volta e o cerco.** O cristal passa pelos portões (humano passa, inseto não) e fica ao lado do reator.
   Começa a contagem de **2 minutos**: hordas sem parar, no ritmo do Bastião, de todas as tocas e, no Veterano,
   também de tocas coladas na muralha, com matriarcas. Os soldados em Normal ou Defender ocupam as metralhadoras.
   O comandante segura os portões, monta sacos de areia e usa a barra de apoio.
   - **Alvo de equilíbrio:** no Recruta e no Soldado, as hordas tomam uns 90% da base até o fim da contagem; um
     bom jogador segura, mas com dificuldade.
   - **Vitória:** a contagem chega a zero com o reator de pé.
   - **Derrota:** o reator cai, ou acabam as tropas.

## Planta baixa

![Planta baixa da fase G](img/fase_g_cristal_do_reator.png)

Fonte: os blocos `mapa` e `planta` abaixo (`python -I tools/render_plan.py docs/ideias/FASE_G_CRISTAL_DO_REATOR.md`).
Conferido por script: o tanque alcança todos os blocos 2×2 (os portões de 2 casas deixam ele entrar na base), o
reator e o cristal; todos os ninhos são alcançáveis a pé.

```mapa
##############################...###########################...#################
#.....................................####.....................................#
#...fFff....................3.........####........................##...........#
#...ffff......................##......####.......^................##..D........#
#....................^........##......####......###...............##......K....#
#...................####......##......####......###...............##...........#
#.........N.........####......##......####........................##...........#
#...................####......##.......................N..........##w..........#
#.....................................w.............................w.......D..#
#.......................~~~...........w.............................w..D........
#.......................~~~................................^....................
#.....................................####................####..........www.....
#.......###...........................####..2.............####.................#
#.......###................N..........####..........................N..........#
#.....................................####.....................................#
#.....................................####....................5................#
#.....................................####.....................................#
#.....................................####.....................................#
############....##############################....####################....######
############....##############################....####################....######
#...................................................###...4....................#
#...................................................###........................#
#===========++=============.........................###......^............##...#
#.........................=...................###...###.....###...........##...#
#..6...........T..........=.....^.............###...###.....###...........##...#
#.....................T...=....###..................###...................##...#
#...................s.....=....###..................###.........N..............#
#=====++============....s.=....###..............................................
#..................=......=...........................w.........................
#...T..............=s..R..=...........................w.........................
#...............T..=......+.........N....^............................fFff..6..#
#................s.=..C...+.............###.....................###...ffff.....#
#=======++==.......=......=.............###.........###.~~~~....###............#
#..........=..1....=.s..s.=.............###.........###.~~~~....###............#
#......T...=.......+......=.............###.........###.~~~~...................#
#..........=.......+......=.........................###.................N......#
#...G......+.......=...T..=.......6..........N......###........................#
#..........+..T....=......=.........................###........................#
#..........=.......=......=.........................###........................#
############################################...###################...###########
```

```planta
{
 "titulo": "Fase G · O Cristal do Reator",
 "subtitulo": "objetivo: reactor (novo: buscar o cristal e segurar a base 2 min) · mapa 80×40 com rolagem (2×2 telas)",
 "tema": "desert",
 "saida": "fase_g_cristal_do_reator.png",
 "pontos": [
  [
   22,
   31,
   "Pouso dentro da muralha",
   [
    4,
    2
   ]
  ],
  [
   4,
   36,
   "Reator: o cristal vai aqui e começa a contagem de 2 min",
   [
    3,
    -3
   ]
  ],
  [
   26,
   30,
   "Portão leste (2 casas: humano e tanque passam, inseto não)",
   [
    4,
    -3
   ]
  ],
  [
   12,
   22,
   "Portão norte",
   [
    -3,
    -3
   ]
  ],
  [
   19,
   34,
   "Portões desalinhados no anel do meio",
   [
    4,
    3
   ]
  ],
  [
   8,
   32,
   "Anel interno em volta do reator",
   [
    -4,
    3
   ]
  ],
  [
   15,
   24,
   "7 metralhadoras de ponto nos anéis",
   [
    3,
    -4
   ]
  ],
  [
   36,
   30,
   "Ninhos dormem até alguém ver",
   [
    3,
    4
   ]
  ],
  [
   54,
   28,
   "Passagem com teias para o leste",
   [
    3,
    -4
   ]
  ],
  [
   71,
   30,
   "Canteiro: matriarca se ninguém pisar",
   [
    -3,
    4
   ]
  ],
  [
   71,
   18,
   "Passagem para o norte",
   [
    5,
    2
   ]
  ],
  [
   74,
   4,
   "O cristal, no fundo do mapa",
   [
    -4,
    3
   ]
  ],
  [
   70,
   3,
   "Sentinelas dormindo em volta do altar",
   [
    -5,
    2
   ]
  ],
  [
   38,
   8,
   "Passagem com teias na crista",
   [
    3,
    4
   ]
  ],
  [
   13,
   18,
   "Volta curta pela passagem norte da base",
   [
    5,
    -2
   ]
  ]
 ],
 "notas": [
  [
   "vermelho",
   "Cerco: com o cristal no reator, 2 min de hordas sem parar, no ritmo do Bastião, de todas as tocas. No Veterano também de tocas coladas na muralha, com matriarcas."
  ],
  [
   "azul",
   "Portões de 2 casas: humano e tanque passam, inseto não. Soldados em Normal ou Defender ocupam as metralhadoras."
  ],
  [
   "cinza",
   "Névoa: só a base começa revelada. Ninho no escuro dorme. O minimapa mostra o que já foi visto."
  ]
 ],
 "hordas": "",
 "setas": [
  [
   31,
   0,
   "n"
  ],
  [
   61,
   0,
   "n"
  ],
  [
   79,
   10,
   "e"
  ],
  [
   79,
   28,
   "e"
  ],
  [
   45,
   39,
   "s"
  ],
  [
   67,
   39,
   "s"
  ]
 ],
 "zonas": [
  [
   1,
   22,
   26,
   38,
   "verde",
   "base (3 anéis)"
  ],
  [
   66,
   1,
   78,
   11,
   "roxo",
   "cristal",
   true
  ]
 ],
 "telas": [
  [
   0,
   20,
   "tela 1: base"
  ],
  [
   40,
   20,
   "tela 2"
  ],
  [
   0,
   0,
   "tela 3"
  ],
  [
   40,
   0,
   "tela 4: cristal"
  ]
 ],
 "rotas": [
  [
   [
    22,
    31
   ],
   [
    28,
    30
   ],
   [
    40,
    28
   ],
   [
    53,
    29
   ],
   [
    64,
    28
   ],
   [
    72,
    21
   ],
   [
    72,
    13
   ],
   [
    74,
    6
   ]
  ],
  [
   [
    73,
    6
   ],
   [
    60,
    9
   ],
   [
    40,
    9
   ],
   [
    20,
    10
   ],
   [
    13,
    16
   ],
   [
    13,
    24
   ],
   [
    7,
    26
   ],
   [
    8,
    31
   ],
   [
    5,
    35
   ]
  ]
 ]
}
```

## Regras novas

- **Objetivo `reactor`:**
  - no mapa, um `K` (cristal no altar) e um `G` (o reator, com a vida do gerador);
  - levar o cristal até 48 px do reator deixa o cristal ali (não sai mais) e começa a contagem
    (`objective.time`, 120 s);
  - vence quando a contagem chega a zero com o reator de pé; perde se o reator cair ou acabarem as tropas.
- **Hordas em três etapas** (`settings.hordes`):
  - a base: leve, pelas bordas longe da base;
  - `after_crystal`: a volta, com o alarme;
  - `siege`: o cerco, com intervalo curto, 3 grupos, crescimento por minuto alto e matriarcas. O `near_share`
    por dificuldade é a fração que sai das tocas ao lado da muralha (Recruta 0,25, Soldado 0,4, Veterano 0,75).
- **Zonas dormindo:** ninho em casa que ninguém viu não solta inseto.
