# Servidor de salas online (Cloudflare)

O modo **ONLINE — CÓDIGO DE SALA** usa WebRTC. O servidor não roda a partida: ele entrega o código da sala e
repassa as mensagens que o WebRTC precisa para ligar os jogadores. Depois disso o jogo vai **direto** entre os PCs
ou, quando o roteador de alguém não deixa, pelo **relay TURN** da Cloudflare.

| Peça | Onde | Custo |
|---|---|---|
| Salas (código + troca de mensagens por WebSocket) | Worker `enxame-2199-salas` + Durable Object `Room` (`worker/`) | plano grátis dos Workers |
| STUN (descobrir o endereço externo) | `stun.cloudflare.com` | grátis, sem limite |
| TURN (relay) | Cloudflare Realtime | 1.000 GB/mês grátis, depois US$ 0,05/GB |

Endereço publicado: `https://enxame-2199-salas.marshmallow-run-server.workers.dev` (é o `Net.ROOM_SERVER_DEFAULT`).
Cada jogador pode trocar em **JOGAR EM REDE → Servidor**, e os testes usam `-- --room-server=URL`.

Consumo: um convidado recebe ~400 bytes × 30 por segundo (~45 MB por hora). Mesmo que todos passassem pelo relay,
a cota grátis cobre mais de 20 mil horas de jogo por mês.

## Rotas

- `GET /ice`: servidores ICE para o WebRTC: STUN e credenciais TURN de 24 h, geradas na hora com a chave TURN
  guardada nos segredos do Worker. Sem os segredos, devolve só o STUN.
- `WebSocket /host`: cria uma sala; responde `{type:"hosted", code}`.
- `WebSocket /join/CÓDIGO`: entra na sala; responde `{type:"joined", id}` e avisa o host com `{type:"peer", id}`.
- Mensagens `offer`, `answer`, `candidate` e `full` com `to` são repassadas ao destino com `from`. Se o host sai, a
  sala avisa os outros e fecha. `ping` é respondido com `pong` sem acordar a sala.

## Publicar de novo

Precisa do Node 18+. Na pasta `worker/`, com as credenciais da conta **só no ambiente** (nunca em arquivo):

```bash
export CLOUDFLARE_API_KEY=... CLOUDFLARE_EMAIL=... CLOUDFLARE_ACCOUNT_ID=...
npx wrangler@4 deploy
```

Segredos do TURN (uma vez; criados em **Realtime → TURN** no painel ou pela API `calls/turn_keys`):

```bash
npx wrangler@4 secret put TURN_KEY_ID
npx wrangler@4 secret put TURN_KEY_API_TOKEN
```

Conferir: `curl https://enxame-2199-salas.marshmallow-run-server.workers.dev/ice` deve listar `turn:` com usuário.

## Testar

```bash
godot --headless --path . -- --net-host-online --mission=3 --net-start-when=2 --net-log --quit-after=40
```

O host imprime `NET room=CÓDIGO`. Em outra janela:

```bash
godot --headless --path . -- --net-join-code=CÓDIGO --net-bot --net-log --quit-after=25
```

O cliente imprime `link=webrtc`. Com `--net-relay` **nos dois** comandos, só candidatos do TURN são trocados e a
partida passa pelo relay (`link=relay`; no teste de 01/12/2026, ~25 ms de ping contra ~7 ms direto).

## Histórico

Antes do WebRTC, o modo online usava o [noray](https://github.com/foxssake/noray) (ENet sobre UDP). Ele precisava
de um VPS, porque a Cloudflare não recebe UDP de fora; foi trocado em 01/12/2026.
