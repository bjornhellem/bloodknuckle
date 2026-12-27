extends Node
## Connection handling, LAN discovery and every RPC. The server is authoritative: clients
## send button presses and receive world state. The same code runs with or without graphics.
signal joined(info: Dictionary)
signal failed(why: String)
signal lost(why: String)

const PORT := 27960
const DISCOVERY := 27961
const MAGIC := "BLOODKNUCKLE?"
const MAX_PLAYERS := 8

var world = null          # set by World while a game is running
var online := false
var port := PORT
var beacon: PacketPeerUDP = null
var probe: PacketPeerUDP = null
var found: Array[Dictionary] = []
var nonce := str(randi())

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	port = int(Cfg.args.get("port", PORT))
	multiplayer.peer_disconnected.connect(func(id): if world and multiplayer.is_server(): world.drop_player(id))
	multiplayer.connected_to_server.connect(func(): hello.rpc_id(1, Defs.PROTOCOL, Cfg.player_name, -1 if Cfg.dice else Cfg.fighter))
	multiplayer.connection_failed.connect(func(): close(); failed.emit("Could not connect to the server."))
	multiplayer.server_disconnected.connect(func(): close(); lost.emit("The server closed the game."))

func is_server() -> bool:
	return not online or multiplayer.is_server()

func host() -> Error:
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, MAX_PLAYERS + 2)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	online = true
	beacon = PacketPeerUDP.new()
	if beacon.bind(DISCOVERY) != OK:
		push_warning("LAN discovery port %d is busy; players must join by address." % DISCOVERY)
		beacon = null
	return OK

func join(address: String) -> Error:
	var host_part := address.strip_edges()
	var pt := port
	if host_part.count(":") == 1:
		pt = int(host_part.get_slice(":", 1))
		host_part = host_part.get_slice(":", 0)
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(host_part, pt)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	online = true
	return OK

func close() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	online = false
	if beacon:
		beacon.close()
	beacon = null

# --- LAN discovery ---------------------------------------------------------
func find_games(seconds := 1.2) -> Array[Dictionary]:
	found = []
	probe = PacketPeerUDP.new()
	probe.set_broadcast_enabled(true)
	probe.bind(0)
	var targets := {"255.255.255.255": 1, "127.0.0.1": 1}
	for ip in IP.get_local_addresses():
		if ip.count(".") == 3 and not ip.begins_with("127."):
			targets[ip.substr(0, ip.rfind(".")) + ".255"] = 1
	var end := Time.get_ticks_msec() + int(seconds * 1000)
	var next := 0
	while Time.get_ticks_msec() < end:
		if Time.get_ticks_msec() >= next:
			next = Time.get_ticks_msec() + 300
			for t in targets:
				probe.set_dest_address(t, DISCOVERY)
				probe.put_packet(MAGIC.to_ascii_buffer())
		await get_tree().process_frame
		while probe.get_available_packet_count() > 0:
			var data = JSON.parse_string(probe.get_packet().get_string_from_utf8())
			var ip := probe.get_packet_ip()
			if data is Dictionary and data.get("game") == "BloodKnuckle" and int(data.get("proto", 0)) == Defs.PROTOCOL:
				var addr := "%s:%d" % [ip, int(data.get("port", PORT))]
				# One server answers on several interfaces: list it once.
				if not found.any(func(g): return g.nonce == str(data.get("nonce"))):
					found.append({address=addr, name=Defs.clean(str(data.get("name", "?")), 24), players=int(data.get("players", 0)), max=MAX_PLAYERS, nonce=str(data.get("nonce"))})
		if not found.is_empty() and Time.get_ticks_msec() > end - int(seconds * 1000) + 500:
			break
	probe.close()
	probe = null
	return found

func _process(_d: float) -> void:
	while beacon and beacon.get_available_packet_count() > 0:
		var pkt := beacon.get_packet()
		if pkt.get_string_from_ascii() != MAGIC or world == null:
			continue
		beacon.set_dest_address(beacon.get_packet_ip(), beacon.get_packet_port())
		beacon.put_packet(JSON.stringify({game="BloodKnuckle", proto=Defs.PROTOCOL, port=port, nonce=nonce, name=Cfg.player_name + "'s game", players=world.human_count()}).to_utf8_buffer())

# --- RPCs: client to server ------------------------------------------------
@rpc("any_peer", "call_remote", "reliable")
func hello(proto: int, pname: String, cls: int) -> void:
	var id := multiplayer.get_remote_sender_id()
	if world == null or not multiplayer.is_server():
		return
	if proto != Defs.PROTOCOL:
		refuse(id, "Different game version. Update both computers.")
	elif world.human_count() >= MAX_PLAYERS:
		refuse(id, "That game is full.")
	elif not world.players.has(id):
		world.admit(id, Defs.clean(pname, 16), cls)

func refuse(id: int, why: String) -> void:
	refused.rpc_id(id, why)
	await get_tree().create_timer(0.5).timeout
	if online and multiplayer.is_server() and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)

@rpc("any_peer", "call_remote", "unreliable")
func cmds(list: Array) -> void:
	if world and multiplayer.is_server():
		world.receive_cmds(multiplayer.get_remote_sender_id(), list)

@rpc("any_peer", "call_remote", "reliable")
func say(text: String) -> void:
	if world and multiplayer.is_server():
		world.chat(multiplayer.get_remote_sender_id(), text)

@rpc("any_peer", "call_remote", "reliable")
func pick(cls: int) -> void:
	if world and multiplayer.is_server():
		world.choose(multiplayer.get_remote_sender_id(), cls)

# --- RPCs: server to client ------------------------------------------------
@rpc("authority", "call_remote", "reliable")
func refused(why: String) -> void:
	close()
	failed.emit(why)

@rpc("authority", "call_remote", "reliable")
func welcome(info: Dictionary) -> void:
	joined.emit(info)

@rpc("authority", "call_remote", "unreliable_ordered")
func snap(data: Array) -> void:
	if world:
		world.on_snapshot(data)

@rpc("authority", "call_remote", "reliable")
func ev(type: String, a: Array) -> void:
	if world:
		world.on_event(type, a)

@rpc("authority", "call_remote", "unreliable")
func fx(type: String, a: Array) -> void:
	if world:
		world.on_event(type, a)
