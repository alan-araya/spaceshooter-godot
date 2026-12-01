class_name RoomClient
extends Node
## Cliente do servidor de salas (server/worker: Cloudflare Worker + Durable Object).
## O servidor não roda a partida: entrega o código da sala e repassa, por WebSocket, as mensagens que o
## WebRTC precisa para ligar os jogadores (offer, answer, candidate). Depois disso o jogo vai direto entre
## os PCs ou, se o roteador não deixar, pelo relay TURN da Cloudflare. As credenciais do TURN (24 h) vêm de
## GET /ice; a chave que as gera fica só no servidor.

signal message(msg: Dictionary) # tudo que chega da sala (hosted, joined, peer, offer, answer...)
signal closed

const OPEN_TIMEOUT := 8.0
const PING_EVERY := 20.0 # mantém o WebSocket vivo (a sala responde sem acordar)

var base_url := "" # https://...
var ws: WebSocketPeer = null
var _was_open := false
var _ping_t := 0.0
var _http: HTTPRequest


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = OPEN_TIMEOUT
	add_child(_http)


## "enxame.exemplo.dev" ou "https://enxame.exemplo.dev/" → "https://enxame.exemplo.dev"
static func normalize(server: String) -> String:
	var s := server.strip_edges()
	while s.ends_with("/"):
		s = s.left(-1)
	if not (s.begins_with("http://") or s.begins_with("https://")):
		s = "https://" + s
	return s


## Servidores ICE no formato do WebRTCPeerConnection.initialize(). Sem resposta: só o STUN público.
func fetch_ice() -> Array:
	var fallback: Array = [{ urls = ["stun:stun.cloudflare.com:3478"] }]
	if _http.request(base_url + "/ice") != OK:
		return fallback
	var res: Array = await _http.request_completed
	if int(res[0]) != HTTPRequest.RESULT_SUCCESS or int(res[1]) != 200:
		return fallback
	var data = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
	if not (data is Dictionary) or not (data.get("iceServers") is Array):
		return fallback
	var out: Array = []
	for s in data["iceServers"]:
		if not (s is Dictionary):
			continue
		var urls = s.get("urls", [])
		var e := { urls = urls if urls is Array else [urls] }
		if s.has("username"):
			e["username"] = str(s["username"])
			e["credential"] = str(s.get("credential", ""))
		out.append(e)
	return out if not out.is_empty() else fallback


## Abre o WebSocket em /host ou /join/CÓDIGO e espera conectar.
func open(path: String) -> Error:
	close()
	ws = WebSocketPeer.new()
	ws.inbound_buffer_size = 1 << 18
	var url := base_url.replace("https://", "wss://").replace("http://", "ws://") + path
	var err := ws.connect_to_url(url)
	if err != OK:
		ws = null
		return err
	var t := 0.0
	while ws != null and ws.get_ready_state() == WebSocketPeer.STATE_CONNECTING and t < OPEN_TIMEOUT:
		ws.poll()
		await get_tree().process_frame
		t += get_process_delta_time()
	if ws == null or ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		close()
		return ERR_CANT_CONNECT
	_was_open = true
	_ping_t = 0.0
	return OK


func is_open() -> bool:
	return ws != null and ws.get_ready_state() == WebSocketPeer.STATE_OPEN


func send(msg: Dictionary) -> void:
	if is_open():
		ws.send_text(JSON.stringify(msg))


func close() -> void:
	if ws != null:
		ws.close()
	ws = null
	_was_open = false


func _process(delta: float) -> void:
	if ws == null:
		return
	ws.poll()
	var state := ws.get_ready_state()
	if state == WebSocketPeer.STATE_OPEN:
		while ws.get_available_packet_count() > 0:
			var text := ws.get_packet().get_string_from_utf8()
			if text == "pong":
				continue
			var m = JSON.parse_string(text)
			if m is Dictionary:
				message.emit(m)
				if ws == null:
					return # quem tratou a mensagem fechou a sala
		_ping_t += delta
		if _ping_t >= PING_EVERY:
			_ping_t = 0.0
			ws.send_text("ping")
	elif state == WebSocketPeer.STATE_CLOSED:
		# mensagens que chegaram junto com o fechamento (ex.: erro "not_found")
		while ws.get_available_packet_count() > 0:
			var m = JSON.parse_string(ws.get_packet().get_string_from_utf8())
			if m is Dictionary:
				message.emit(m)
		var was := _was_open
		ws = null
		_was_open = false
		if was:
			closed.emit()


## Candidato ICE do tipo relay (passa pelo TURN)? Usado pelo teste que força o relay.
static func is_relay_candidate(sdp_name: String) -> bool:
	return sdp_name.contains(" typ relay")
