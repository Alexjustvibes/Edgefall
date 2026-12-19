class_name Lan
extends Node
## 1v1 LAN multiplayer transport (ENetMultiplayerPeer raw packets),
## UDP LAN auto-discovery, and full 7-fighter Body serialization.

const DEFAULT_PORT := 7777
const DISCOVERY_PORT := 7778
const BEACON_INTERVAL := 0.45
const GAME_TTL := 3.0
const CONNECT_TIMEOUT := 6.0

signal connected_peer
signal disconnected_peer(reason: String)
signal packet_received(msg: Dictionary)
signal lan_games_updated(games: Array)

var role := "none" # "none" | "host" | "client"
var connected := false
var remote_peer_id := 0
var port := DEFAULT_PORT
var host_ip := "127.0.0.1"
var status_text := ""
var discovered: Dictionary = {} # "ip:port" -> {ip, port, host_name, fighter, theme, seen_t}

var _peer: ENetMultiplayerPeer = null
var _connect_elapsed := 0.0
var _beacon_udp: PacketPeerUDP = null
var _beacon_timer := 0.0
var _beacon_port := DISCOVERY_PORT
var _beacon_fighter := "hammer"
var _beacon_theme := "golden"
var _beacon_host_name := ""
var _beacon_in_match := false
var _browse_udp: PacketPeerUDP = null
var _browse_active := false


func _process(delta: float) -> void:
	poll_now(delta)


func _exit_tree() -> void:
	stop()
	stop_discovery()


## Start hosting a 1v1 match on bind_port and begin LAN discovery beacons.
func host(bind_port: int = DEFAULT_PORT, fighter: String = "hammer", theme: String = "golden", host_name: String = "") -> Error:
	stop()
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_server(bind_port, 1)
	if err != OK:
		status_text = "Failed to host on port %d (err %d)" % [bind_port, err]
		return err
	_peer = peer
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(_on_peer_disconnected)
	role = "host"
	port = bind_port
	var ips: Array[String] = local_ipv4s()
	host_ip = ips[0] if not ips.is_empty() else "127.0.0.1"
	connected = false
	remote_peer_id = 0
	_connect_elapsed = 0.0
	status_text = "Hosting on %s:%d — waiting for rival..." % [host_ip, port]
	var resolved_name: String = host_name.strip_edges()
	if resolved_name.is_empty():
		resolved_name = _default_host_name()
	_start_beacon(fighter, theme, resolved_name, DISCOVERY_PORT)
	return OK


## Connect as a 1v1 client to ip:connect_port.
func join(ip: String, connect_port: int = DEFAULT_PORT) -> Error:
	stop()
	var target_ip: String = ip.strip_edges()
	if target_ip.is_empty():
		target_ip = "127.0.0.1"
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(target_ip, connect_port)
	if err != OK:
		status_text = "Failed to connect to %s:%d (err %d)" % [target_ip, connect_port, err]
		return err
	_peer = peer
	_peer.peer_connected.connect(_on_peer_connected)
	_peer.peer_disconnected.connect(_on_peer_disconnected)
	role = "client"
	host_ip = target_ip
	port = connect_port
	connected = false
	remote_peer_id = 0
	_connect_elapsed = 0.0
	status_text = "Connecting to %s:%d..." % [host_ip, port]
	return OK


## Cleanly shut down ENet and UDP sockets and reset all session state.
func stop() -> void:
	_close_enet()
	_stop_beacon()
	stop_discovery()
	role = "none"
	connected = false
	remote_peer_id = 0
	_connect_elapsed = 0.0
	status_text = ""


## Start listening for UDP LAN discovery beacons on listen_port.
## Fails gracefully if another local instance already bound listen_port.
func start_discovery(listen_port: int = DISCOVERY_PORT) -> void:
	stop_discovery()
	discovered.clear()
	var udp := PacketPeerUDP.new()
	var err: Error = udp.bind(listen_port, "*")
	if err != OK:
		udp.close()
		_browse_udp = null
		_browse_active = false
		return
	_browse_udp = udp
	_browse_active = true


## Stop listening for UDP LAN discovery beacons and close the browse socket.
func stop_discovery() -> void:
	if _browse_udp != null:
		_browse_udp.close()
		_browse_udp = null
	_browse_active = false


## Update the host's advertised fighter/theme/match status for LAN beacons.
func update_beacon(fighter: String, theme: String, in_match: bool = false) -> void:
	_beacon_fighter = fighter
	_beacon_theme = theme
	_beacon_in_match = in_match
	if role == "host" and not connected and not _beacon_in_match:
		_beacon_timer = 0.0


## Return discovered LAN games sorted by host_name, then ip, then port.
func get_discovered_games() -> Array:
	var games: Array = []
	for value: Variant in discovered.values():
		if value is Dictionary:
			games.append((value as Dictionary).duplicate())
	games.sort_custom(func(a: Variant, b: Variant) -> bool:
		var da: Dictionary = a as Dictionary
		var db: Dictionary = b as Dictionary
		var an: String = String(da.get("host_name", "")).to_lower()
		var bn: String = String(db.get("host_name", "")).to_lower()
		if an != bn:
			return an < bn
		var aip: String = String(da.get("ip", ""))
		var bip: String = String(db.get("ip", ""))
		if aip != bip:
			return aip < bip
		return int(da.get("port", 0)) < int(db.get("port", 0))
	)
	return games


## Send a reliable ordered Dictionary message to the connected peer.
func send_reliable(msg: Dictionary) -> void:
	_send_packet(msg, MultiplayerPeer.TRANSFER_MODE_RELIABLE)


## Send an unreliable ordered Dictionary message (fast state/input) to the connected peer.
func send_fast(msg: Dictionary) -> void:
	_send_packet(msg, MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED)


## Poll ENet peer, drain packets, tick host beacons, and process UDP discovery.
func poll_now(dt: float = 0.0) -> void:
	if _peer != null:
		_peer.poll()

		# Monitor client connection status transitions & timeout.
		if _peer != null and role == "client":
			var st: MultiplayerPeer.ConnectionStatus = _peer.get_connection_status()
			if st == MultiplayerPeer.CONNECTION_CONNECTED:
				if not connected:
					connected = true
					remote_peer_id = 1
					_connect_elapsed = 0.0
					status_text = "Connected to %s:%d" % [host_ip, port]
					connected_peer.emit()
			elif st == MultiplayerPeer.CONNECTION_DISCONNECTED:
				var reason: String = "Disconnected from host" if connected else "Connection failed"
				_close_enet()
				role = "none"
				connected = false
				remote_peer_id = 0
				_connect_elapsed = 0.0
				status_text = reason
				disconnected_peer.emit(reason)
			elif st == MultiplayerPeer.CONNECTION_CONNECTING:
				_connect_elapsed += maxf(dt, 0.0)
				if _connect_elapsed >= CONNECT_TIMEOUT:
					var reason := "Connection timed out"
					_close_enet()
					role = "none"
					connected = false
					remote_peer_id = 0
					_connect_elapsed = 0.0
					status_text = reason
					disconnected_peer.emit(reason)

		# Drain all queued incoming ENet packets.
		while _peer != null and _peer.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _peer.get_packet()
			if pkt.is_empty():
				continue
			var data: Variant = bytes_to_var(pkt)
			if data is Dictionary:
				packet_received.emit(data as Dictionary)

	# Broadcast host discovery beacon while waiting in lobby.
	if role == "host" and _beacon_udp != null and not connected and not _beacon_in_match:
		_beacon_timer -= maxf(dt, 0.0)
		if _beacon_timer <= 0.0:
			_send_beacon()
			_beacon_timer = BEACON_INTERVAL

	# Poll LAN browser socket and expire stale hosts.
	if _browse_active:
		_poll_discovery()


## Return clean local IPv4 addresses excluding 127.* and 169.254.* (falls back to ["127.0.0.1"]).
static func local_ipv4s() -> Array[String]:
	var result: Array[String] = []
	for addr: String in IP.get_local_addresses():
		var ip: String = addr.strip_edges()
		if not _is_clean_lan_ipv4(ip):
			continue
		if not result.has(ip):
			result.append(ip)
	if result.is_empty():
		result.append("127.0.0.1")
		return result
	result.sort_custom(func(a: String, b: String) -> bool:
		var pa: int = _ipv4_priority(a)
		var pb: int = _ipv4_priority(b)
		if pa != pb:
			return pa < pb
		return a < b
	)
	return result


## Serialize every field of Body across all 7 fighters into a Dictionary.
static func pack_body(b: Body) -> Dictionary:
	return {
		"pos": b.pos,
		"vel": b.vel,
		"grounded": b.grounded,
		"air_jumps": b.air_jumps,
		"used_up": b.used_up,
		"used_side": b.used_side,
		"hitstun": b.hitstun,
		"invuln": b.invuln,
		"damage": b.damage,
		"stocks": b.stocks,
		"float_left": b.float_left,
		"hover_t": b.hover_t,
		"floating": b.floating,
		"blast_t": b.blast_t,
		"held_t": b.held_t,
		"held_pos": b.held_pos,
		"root_t": b.root_t,
		"iced_t": b.iced_t,
		"scorch_t": b.scorch_t,
		"brace_t": b.brace_t,
		"ramp": b.ramp,
		"ramp_t": b.ramp_t,
		"slam": b.slam,
		"web_t": b.web_t,
		"light": b.light,
		"hunch": b.hunch,
		"hunch_cd": b.hunch_cd,
		"hunch_t": b.hunch_t,
		"zip_t": b.zip_t,
		"zip_to": b.zip_to,
		"zip_ledge": b.zip_ledge,
		"swing_t": b.swing_t,
		"swing_len": b.swing_len,
		"swing_h": b.swing_h,
		"swing_air": b.swing_air,
		"cling_t": b.cling_t,
		"cling_n": b.cling_n,
		"clings": b.clings,
		"armored": b.armored,
		"barrier": b.barrier,
		"barrier_wait": b.barrier_wait,
		"charge": b.charge,
		"thrust_t": b.thrust_t,
		"thrust_v": b.thrust_v,
		"cube_cd": b.cube_cd,
		"slab_air": b.slab_air,
		"burrow_t": b.burrow_t,
		"burrow_v": b.burrow_v,
		"burrow_air": b.burrow_air,
		"gamble_buff": b.gamble_buff,
		"gamble_buff_t": b.gamble_buff_t,
		"slot_cd": b.slot_cd,
		"rr_chambers": b.rr_chambers,
		"rr_last": b.rr_last,
		"rr_flash_t": b.rr_flash_t,
	}


## Restore every field of Body from a packed Dictionary.
static func unpack_body(b: Body, d: Dictionary) -> void:
	b.pos = _as_vec3(d.get("pos", b.pos), b.pos)
	b.vel = _as_vec3(d.get("vel", b.vel), b.vel)
	b.grounded = bool(d.get("grounded", b.grounded))
	b.air_jumps = int(d.get("air_jumps", b.air_jumps))
	b.used_up = bool(d.get("used_up", b.used_up))
	b.used_side = bool(d.get("used_side", b.used_side))
	b.hitstun = float(d.get("hitstun", b.hitstun))
	b.invuln = float(d.get("invuln", b.invuln))
	b.damage = float(d.get("damage", b.damage))
	b.stocks = int(d.get("stocks", b.stocks))
	b.float_left = float(d.get("float_left", b.float_left))
	b.hover_t = float(d.get("hover_t", b.hover_t))
	b.floating = bool(d.get("floating", b.floating))
	b.blast_t = float(d.get("blast_t", b.blast_t))
	b.held_t = float(d.get("held_t", b.held_t))
	b.held_pos = _as_vec3(d.get("held_pos", b.held_pos), b.held_pos)
	b.root_t = float(d.get("root_t", b.root_t))
	b.iced_t = float(d.get("iced_t", b.iced_t))
	b.scorch_t = float(d.get("scorch_t", b.scorch_t))
	b.brace_t = float(d.get("brace_t", b.brace_t))
	b.ramp = int(d.get("ramp", b.ramp))
	b.ramp_t = float(d.get("ramp_t", b.ramp_t))
	b.slam = bool(d.get("slam", b.slam))
	b.web_t = float(d.get("web_t", b.web_t))
	b.light = bool(d.get("light", b.light))
	b.hunch = bool(d.get("hunch", b.hunch))
	b.hunch_cd = float(d.get("hunch_cd", b.hunch_cd))
	b.hunch_t = float(d.get("hunch_t", b.hunch_t))
	b.zip_t = float(d.get("zip_t", b.zip_t))
	b.zip_to = _as_vec3(d.get("zip_to", b.zip_to), b.zip_to)
	b.zip_ledge = bool(d.get("zip_ledge", b.zip_ledge))
	b.swing_t = float(d.get("swing_t", b.swing_t))
	b.swing_len = float(d.get("swing_len", b.swing_len))
	b.swing_h = _as_vec3(d.get("swing_h", b.swing_h), b.swing_h)
	b.swing_air = bool(d.get("swing_air", b.swing_air))
	b.cling_t = float(d.get("cling_t", b.cling_t))
	b.cling_n = _as_vec3(d.get("cling_n", b.cling_n), b.cling_n)
	b.clings = int(d.get("clings", b.clings))
	b.armored = bool(d.get("armored", b.armored))
	b.barrier = float(d.get("barrier", b.barrier))
	b.barrier_wait = float(d.get("barrier_wait", b.barrier_wait))
	b.charge = float(d.get("charge", b.charge))
	b.thrust_t = float(d.get("thrust_t", b.thrust_t))
	b.thrust_v = _as_vec3(d.get("thrust_v", b.thrust_v), b.thrust_v)
	b.cube_cd = float(d.get("cube_cd", b.cube_cd))
	b.slab_air = bool(d.get("slab_air", b.slab_air))
	b.burrow_t = float(d.get("burrow_t", b.burrow_t))
	b.burrow_v = _as_vec3(d.get("burrow_v", b.burrow_v), b.burrow_v)
	b.burrow_air = bool(d.get("burrow_air", b.burrow_air))
	b.gamble_buff = String(d.get("gamble_buff", b.gamble_buff))
	b.gamble_buff_t = float(d.get("gamble_buff_t", b.gamble_buff_t))
	b.slot_cd = float(d.get("slot_cd", b.slot_cd))
	b.rr_chambers = int(d.get("rr_chambers", b.rr_chambers))
	b.rr_last = String(d.get("rr_last", b.rr_last))
	b.rr_flash_t = float(d.get("rr_flash_t", b.rr_flash_t))


## Compact positional Array packing of Body for 60 Hz snapshots (stays well under ENet's 1392-byte MTU).
static func pack_body_fast(b: Body) -> Array:
	var flags: int = (1 if b.grounded else 0) \
		| (2 if b.used_up else 0) \
		| (4 if b.used_side else 0) \
		| (8 if b.floating else 0) \
		| (16 if b.slam else 0) \
		| (32 if b.light else 0) \
		| (64 if b.hunch else 0) \
		| (128 if b.zip_ledge else 0) \
		| (256 if b.swing_air else 0) \
		| (512 if b.armored else 0) \
		| (1024 if b.slab_air else 0) \
		| (2048 if b.burrow_air else 0)
	return [
		b.pos, b.vel, flags,
		b.air_jumps, b.stocks, b.ramp, b.clings, b.rr_chambers,
		b.hitstun, b.invuln, b.damage, b.float_left, b.hover_t, b.blast_t,
		b.held_t, b.held_pos,
		b.root_t, b.iced_t, b.scorch_t, b.brace_t, b.ramp_t, b.web_t,
		b.hunch_cd, b.hunch_t,
		b.zip_t, b.zip_to,
		b.swing_t, b.swing_len, b.swing_h,
		b.cling_t, b.cling_n,
		b.barrier, b.barrier_wait, b.charge,
		b.thrust_t, b.thrust_v,
		b.cube_cd, b.burrow_t, b.burrow_v,
		b.gamble_buff, b.gamble_buff_t, b.slot_cd, b.rr_last, b.rr_flash_t,
	]


## Restore Body from a compact positional Array produced by pack_body_fast.
static func unpack_body_fast(b: Body, a: Array) -> void:
	if a.size() < 44:
		return
	b.pos = _as_vec3(a[0], b.pos)
	b.vel = _as_vec3(a[1], b.vel)
	var flags: int = int(a[2])
	b.grounded = (flags & 1) != 0
	b.used_up = (flags & 2) != 0
	b.used_side = (flags & 4) != 0
	b.floating = (flags & 8) != 0
	b.slam = (flags & 16) != 0
	b.light = (flags & 32) != 0
	b.hunch = (flags & 64) != 0
	b.zip_ledge = (flags & 128) != 0
	b.swing_air = (flags & 256) != 0
	b.armored = (flags & 512) != 0
	b.slab_air = (flags & 1024) != 0
	b.burrow_air = (flags & 2048) != 0
	b.air_jumps = int(a[3])
	b.stocks = int(a[4])
	b.ramp = int(a[5])
	b.clings = int(a[6])
	b.rr_chambers = int(a[7])
	b.hitstun = float(a[8])
	b.invuln = float(a[9])
	b.damage = float(a[10])
	b.float_left = float(a[11])
	b.hover_t = float(a[12])
	b.blast_t = float(a[13])
	b.held_t = float(a[14])
	b.held_pos = _as_vec3(a[15], b.held_pos)
	b.root_t = float(a[16])
	b.iced_t = float(a[17])
	b.scorch_t = float(a[18])
	b.brace_t = float(a[19])
	b.ramp_t = float(a[20])
	b.web_t = float(a[21])
	b.hunch_cd = float(a[22])
	b.hunch_t = float(a[23])
	b.zip_t = float(a[24])
	b.zip_to = _as_vec3(a[25], b.zip_to)
	b.swing_t = float(a[26])
	b.swing_len = float(a[27])
	b.swing_h = _as_vec3(a[28], b.swing_h)
	b.cling_t = float(a[29])
	b.cling_n = _as_vec3(a[30], b.cling_n)
	b.barrier = float(a[31])
	b.barrier_wait = float(a[32])
	b.charge = float(a[33])
	b.thrust_t = float(a[34])
	b.thrust_v = _as_vec3(a[35], b.thrust_v)
	b.cube_cd = float(a[36])
	b.burrow_t = float(a[37])
	b.burrow_v = _as_vec3(a[38], b.burrow_v)
	b.gamble_buff = String(a[39])
	b.gamble_buff_t = float(a[40])
	b.slot_cd = float(a[41])
	b.rr_last = String(a[42])
	b.rr_flash_t = float(a[43])


func _send_packet(msg: Dictionary, mode: MultiplayerPeer.TransferMode) -> void:
	if not connected or _peer == null:
		return
	var target: int = remote_peer_id if role == "host" else 1
	if target <= 0:
		return
	_peer.transfer_mode = mode
	_peer.set_target_peer(target)
	var bytes: PackedByteArray = var_to_bytes(msg)
	_peer.put_packet(bytes)


func _on_peer_connected(id: int) -> void:
	if role == "host":
		if connected:
			return
		remote_peer_id = id
		connected = true
		status_text = "Rival connected!"
		connected_peer.emit()
	elif role == "client":
		if not connected:
			connected = true
			remote_peer_id = 1
			_connect_elapsed = 0.0
			status_text = "Connected to %s:%d" % [host_ip, port]
			connected_peer.emit()


func _on_peer_disconnected(id: int) -> void:
	if role == "host":
		if connected and id == remote_peer_id:
			connected = false
			remote_peer_id = 0
			status_text = "Rival disconnected"
			disconnected_peer.emit("Rival disconnected")
	elif role == "client":
		var reason: String = "Host disconnected" if connected else "Connection failed"
		_close_enet()
		role = "none"
		connected = false
		remote_peer_id = 0
		_connect_elapsed = 0.0
		status_text = reason
		disconnected_peer.emit(reason)


func _close_enet() -> void:
	if _peer != null:
		if _peer.peer_connected.is_connected(_on_peer_connected):
			_peer.peer_connected.disconnect(_on_peer_connected)
		if _peer.peer_disconnected.is_connected(_on_peer_disconnected):
			_peer.peer_disconnected.disconnect(_on_peer_disconnected)
		_peer.close()
		_peer = null


func _start_beacon(fighter: String, theme: String, host_name: String, broadcast_port: int = DISCOVERY_PORT) -> void:
	_stop_beacon()
	_beacon_fighter = fighter
	_beacon_theme = theme
	_beacon_host_name = host_name
	_beacon_in_match = false
	_beacon_port = broadcast_port
	_beacon_timer = 0.0
	var udp := PacketPeerUDP.new()
	udp.set_broadcast_enabled(true)
	var err: Error = udp.set_dest_address("255.255.255.255", _beacon_port)
	if err != OK:
		udp.close()
		return
	_beacon_udp = udp


func _stop_beacon() -> void:
	if _beacon_udp != null:
		_beacon_udp.close()
		_beacon_udp = null
	_beacon_timer = 0.0
	_beacon_in_match = false


func _send_beacon() -> void:
	if _beacon_udp == null:
		return
	var payload: Dictionary = {
		"game": "EDGEFALL",
		"port": port,
		"host_name": _beacon_host_name,
		"fighter": _beacon_fighter,
		"theme": _beacon_theme,
		"in_match": _beacon_in_match,
	}
	var bytes: PackedByteArray = JSON.stringify(payload).to_utf8_buffer()
	_beacon_udp.set_dest_address("255.255.255.255", _beacon_port)
	var err: Error = _beacon_udp.put_packet(bytes)
	if err != OK:
		_beacon_udp.set_dest_address("127.0.0.1", _beacon_port)
		_beacon_udp.put_packet(bytes)


func _poll_discovery() -> void:
	var now: float = Time.get_ticks_msec() * 0.001
	var changed := false
	if _browse_udp != null:
		while _browse_udp.get_available_packet_count() > 0:
			var pkt: PackedByteArray = _browse_udp.get_packet()
			var from_ip: String = _browse_udp.get_packet_ip()
			if pkt.is_empty() or from_ip.is_empty():
				continue
			var parsed: Variant = JSON.parse_string(pkt.get_string_from_utf8())
			if not (parsed is Dictionary):
				continue
			var msg: Dictionary = parsed as Dictionary
			if String(msg.get("game", "")) != "EDGEFALL":
				continue
			var p: int = int(msg.get("port", DEFAULT_PORT))
			if p <= 0 or p > 65535:
				continue
			var key := "%s:%d" % [from_ip, p]
			if bool(msg.get("in_match", false)):
				if discovered.has(key):
					discovered.erase(key)
					changed = true
				continue
			var entry: Dictionary = {
				"ip": from_ip,
				"port": p,
				"host_name": String(msg.get("host_name", from_ip)),
				"fighter": String(msg.get("fighter", "hammer")),
				"theme": String(msg.get("theme", "golden")),
				"seen_t": now,
			}
			var prev: Variant = discovered.get(key, null)
			var meta_changed: bool = prev == null
			if prev is Dictionary:
				var prev_d: Dictionary = prev as Dictionary
				if String(prev_d.get("host_name", "")) != String(entry["host_name"]) \
						or String(prev_d.get("fighter", "")) != String(entry["fighter"]) \
						or String(prev_d.get("theme", "")) != String(entry["theme"]):
					meta_changed = true
			discovered[key] = entry
			if meta_changed:
				changed = true

	if not discovered.is_empty():
		var expired: Array[String] = []
		for k_var: Variant in discovered.keys():
			var k: String = String(k_var)
			var info: Dictionary = discovered[k] as Dictionary
			var seen_t: float = float(info.get("seen_t", 0.0))
			if now - seen_t > GAME_TTL:
				expired.append(k)
		for k: String in expired:
			discovered.erase(k)
			changed = true

	if changed:
		lan_games_updated.emit(get_discovered_games())


static func _as_vec3(v: Variant, fallback: Vector3) -> Vector3:
	if v is Vector3:
		return v as Vector3
	return fallback


static func _is_clean_lan_ipv4(ip: String) -> bool:
	if ip.is_empty() or ip.contains(":"):
		return false
	var parts: PackedStringArray = ip.split(".")
	if parts.size() != 4:
		return false
	var octets: Array[int] = []
	for part: String in parts:
		if not part.is_valid_int():
			return false
		var n: int = part.to_int()
		if n < 0 or n > 255:
			return false
		octets.append(n)
	if octets[0] == 127 or octets[0] == 0:
		return false
	if octets[0] == 169 and octets[1] == 254:
		return false
	return true


static func _ipv4_priority(ip: String) -> int:
	if ip.begins_with("192.168."):
		return 0
	if ip.begins_with("10."):
		return 1
	if ip.begins_with("172."):
		var parts: PackedStringArray = ip.split(".")
		if parts.size() == 4 and parts[1].is_valid_int():
			var second: int = parts[1].to_int()
			if second >= 16 and second <= 31:
				return 2
	return 3


static func _default_host_name() -> String:
	var n: String = OS.get_environment("USERNAME").strip_edges()
	if n.is_empty():
		n = OS.get_environment("USER").strip_edges()
	if n.is_empty():
		n = OS.get_environment("COMPUTERNAME").strip_edges()
	if n.is_empty():
		n = "EDGEFALL Host"
	return n
