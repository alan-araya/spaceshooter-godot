# Abertura do jogo: roteiro em 3 partes de 15 s (MiniMax H3 Max)

Tom: filme de guerra de ficção científica live-action do fim dos anos 90, filmado em 35 mm num deserto de verdade,
com efeitos práticos e criaturas que parecem estar ali (sem citar o nome de filmes no prompt, para o modelo não
copiar desenhos de terceiros). Referências de desenho em `refs/` (recortes dos quadros do Gemini), cada uma com um
único papel ("attribute transfer") e a ordem de não copiar o estilo pintado.

Gerar: `FAL_KEY=... python -I tools/fal_video.py art_src/intros/game --model h3 --prompt partN_prompt.md
--images refs/... --duration 15 --resolution 1080P --expand disabled|quality --out partN_x` (~US$ 2,40 cada).
Depois as 3 partes são emendadas (ffmpeg concat) e convertidas por `tools/build_intro_video.py`.

1. **Zona de queda** (`part1_prompt.md`, refs soldado, nave, aracnídeo): dentro da nave descendo (luz vermelha,
   close no rosto do soldado), as naves descendo no deserto, a rampa abre na luz branca, o pelotão corre na poeira
   e vê o enxame surgindo na crista.
2. **A linha de fogo** (refs soldado, aracnídeo, matriarca): o pelotão atira ajoelhado, cápsulas, poeira dos
   impactos, aracnídeos caindo e chegando perto; a matriarca surge da poeira; o líder arranca o pino e lança a
   granada; explosão enorme.
3. **O horizonte** (refs soldado, colmeia, paisagem): a fumaça baixa, o comandante sobe a crista, olha o horizonte:
   ao longe a colmeia gigante, o cristal vermelho e o raio subindo ao céu; câmera avança por trás dele; corte seco
   para preto no estrondo final.
