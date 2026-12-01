// Enxame 2199: servidor de salas online (Cloudflare Worker + Durable Object).
//
// Não roda a partida. Faz duas coisas:
//   1. GET /ice: devolve os servidores ICE do WebRTC: STUN da Cloudflare (grátis) e credenciais TURN de
//      24 h do Cloudflare Realtime (o relay quando os dois lados não conseguem conexão direta). A chave do
//      TURN fica nos segredos do Worker (TURN_KEY_ID, TURN_KEY_API_TOKEN), nunca no jogo.
//   2. WebSocket /host e /join/CÓDIGO: cada sala é um Durable Object que repassa as mensagens de conexão
//      do WebRTC (offer, answer, candidate) entre o host (id 1) e quem entra (ids 2, 3...).
//
// Mensagens (JSON):
//   servidor -> host:    {type:"hosted", code}  {type:"peer", id}  {type:"peer_left", id}
//   servidor -> cliente: {type:"joined", id, code}  {type:"host_left"}  {type:"error", reason}
//   qualquer lado:       {type:"offer"|"answer"|"candidate"|"full", to, ...}  -> chega com "from"
// "ping" (texto puro) é respondido com "pong" sem acordar a sala.

const CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"; // sem I, O, 0, 1
const CODE_LEN = 6;
const MAX_JOINERS = 8; // conexões de cliente abertas ao mesmo tempo (o host recusa acima de 3 jogadores)
const RELAY_TYPES = new Set(["offer", "answer", "candidate", "full"]);
const ICE_TTL = 86400;

function newCode() {
  const bytes = crypto.getRandomValues(new Uint8Array(CODE_LEN));
  let s = "";
  for (const b of bytes) s += CODE_CHARS[b % CODE_CHARS.length];
  return s;
}

function json(data, status = 200) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { "content-type": "application/json", "cache-control": "no-store" },
  });
}

async function iceServers(env) {
  const stun = { urls: ["stun:stun.cloudflare.com:3478"] };
  if (!env.TURN_KEY_ID || !env.TURN_KEY_API_TOKEN) return [stun];
  const r = await fetch(
    `https://rtc.live.cloudflare.com/v1/turn/keys/${env.TURN_KEY_ID}/credentials/generate-ice-servers`,
    {
      method: "POST",
      headers: { authorization: `Bearer ${env.TURN_KEY_API_TOKEN}`, "content-type": "application/json" },
      body: JSON.stringify({ ttl: ICE_TTL }),
    },
  );
  if (!r.ok) return [stun];
  const data = await r.json();
  const list = Array.isArray(data.iceServers) ? data.iceServers : [data.iceServers];
  // a porta 53 é bloqueada por muitos navegadores e redes; o resto fica
  for (const s of list) {
    if (Array.isArray(s.urls)) s.urls = s.urls.filter((u) => !/:53(\?|$)/.test(u));
  }
  return list;
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, "");
    if (path === "" || path === "/health") return json({ ok: true, game: "enxame-2199" });
    if (path === "/ice") return json({ iceServers: await iceServers(env) });
    const isWs = request.headers.get("upgrade") === "websocket";
    if (path === "/host") {
      if (!isWs) return json({ error: "websocket" }, 426);
      const code = newCode();
      return env.ROOMS.get(env.ROOMS.idFromName(code)).fetch(
        new Request(`https://room/host?code=${code}`, request),
      );
    }
    const m = path.match(/^\/join\/([A-Za-z0-9]{4,12})$/);
    if (m) {
      if (!isWs) return json({ error: "websocket" }, 426);
      const code = m[1].toUpperCase();
      return env.ROOMS.get(env.ROOMS.idFromName(code)).fetch(
        new Request(`https://room/join?code=${code}`, request),
      );
    }
    return json({ error: "not found" }, 404);
  },
};

export class Room {
  constructor(ctx, env) {
    this.ctx = ctx;
    this.ctx.setWebSocketAutoResponse(new WebSocketRequestResponsePair("ping", "pong"));
  }

  socketsOf(tag) {
    return this.ctx.getWebSockets(tag);
  }

  host() {
    return this.socketsOf("host")[0] || null;
  }

  send(ws, msg) {
    try {
      ws.send(JSON.stringify(msg));
    } catch (_) {
      // conexão já fechada
    }
  }

  async fetch(request) {
    const url = new URL(request.url);
    const code = url.searchParams.get("code");
    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);

    if (url.pathname === "/host") {
      if (this.host()) {
        // código repetido (muito raro): o jogo tenta de novo
        this.ctx.acceptWebSocket(server, ["closed"]);
        this.send(server, { type: "error", reason: "code_taken" });
        server.close(4000, "code_taken");
      } else {
        await this.ctx.storage.put("next_id", 2);
        this.ctx.acceptWebSocket(server, ["host", "id:1"]);
        server.serializeAttachment({ id: 1, code });
        this.send(server, { type: "hosted", code });
      }
      return new Response(null, { status: 101, webSocket: client });
    }

    // /join
    if (!this.host()) {
      this.ctx.acceptWebSocket(server, ["closed"]);
      this.send(server, { type: "error", reason: "not_found" });
      server.close(4004, "not_found");
    } else if (this.socketsOf("joiner").length >= MAX_JOINERS) {
      this.ctx.acceptWebSocket(server, ["closed"]);
      this.send(server, { type: "error", reason: "full" });
      server.close(4003, "full");
    } else {
      const id = (await this.ctx.storage.get("next_id")) || 2;
      await this.ctx.storage.put("next_id", id + 1);
      this.ctx.acceptWebSocket(server, ["joiner", `id:${id}`]);
      server.serializeAttachment({ id, code });
      this.send(server, { type: "joined", id, code });
      this.send(this.host(), { type: "peer", id });
    }
    return new Response(null, { status: 101, webSocket: client });
  }

  async webSocketMessage(ws, data) {
    if (typeof data !== "string" || data.length > 16384) return;
    let msg;
    try {
      msg = JSON.parse(data);
    } catch (_) {
      return;
    }
    const me = ws.deserializeAttachment();
    if (!me || !RELAY_TYPES.has(msg.type)) return;
    const to = Number(msg.to);
    // cliente só fala com o host; o host fala com qualquer cliente
    if (me.id !== 1 && to !== 1) return;
    const target = this.socketsOf(`id:${to}`)[0];
    if (!target) return;
    msg.from = me.id;
    delete msg.to;
    this.send(target, msg);
  }

  async webSocketClose(ws) {
    await this.gone(ws);
  }

  async webSocketError(ws) {
    await this.gone(ws);
  }

  async gone(ws) {
    const me = ws.deserializeAttachment();
    if (!me) return;
    if (me.id === 1) {
      for (const j of this.socketsOf("joiner")) {
        this.send(j, { type: "host_left" });
        try {
          j.close(4001, "host_left");
        } catch (_) {}
      }
      await this.ctx.storage.deleteAll();
    } else {
      const h = this.host();
      if (h && h !== ws) this.send(h, { type: "peer_left", id: me.id });
    }
  }
}
