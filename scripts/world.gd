extends Node3D
## The shared zone. Server-authoritative: only the server spawns players,
## simulates movement, relays chat, and talks to the persistence service.

const PlayerScene := preload("res://scenes/player.tscn")
const SAVE_INTERVAL := 30.0

@onready var spawner: MultiplayerSpawner = $PlayerSpawner
@onready var players: Node3D = $Players
@onready var hud := $HUD

# Set in the zone container; empty when playing locally -> persistence skipped.
var _persist_url: String = OS.get_environment("PERSIST_URL")


func _ready() -> void:
	$Sun.rotation_degrees = Vector3(-55, -30, 0)
	# Spawn function must be set on every peer BEFORE any spawn replication arrives.
	spawner.spawn_function = _spawn_player

	match Net.mode:
		Net.Mode.SERVER, Net.Mode.HOST:
			if Net.start_server(Net.join_port) != OK:
				_back_to_menu("Could not start server (port in use?)")
				return
			multiplayer.peer_disconnected.connect(_on_peer_left)
			if _persist_url != "":
				var timer := Timer.new()
				timer.wait_time = SAVE_INTERVAL
				timer.timeout.connect(_save_all)
				add_child(timer)
				timer.start()
			if Net.mode == Net.Mode.HOST:
				Net.player_names[1] = Net.local_name
				_spawn_with_saved_position(1, Net.local_name)
		Net.Mode.CLIENT:
			multiplayer.connected_to_server.connect(_on_connected)
			multiplayer.connection_failed.connect(func(): _back_to_menu("Connection failed."))
			multiplayer.server_disconnected.connect(func(): _back_to_menu("Disconnected from server."))
			if Net.join_server(Net.join_ip, Net.join_port) != OK:
				_back_to_menu("Could not create connection.")
		_:
			_back_to_menu("")


func _on_connected() -> void:
	register_player.rpc_id(1, Net.local_name)


@rpc("any_peer", "call_remote", "reliable")
func register_player(pname: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	pname = pname.strip_edges().substr(0, 20)
	if pname.is_empty():
		pname = "Player%d" % id
	Net.player_names[id] = pname
	_spawn_with_saved_position(id, pname)
	chat_message.rpc("[SERVER]", "%s joined the world." % pname)


func _spawn_with_saved_position(id: int, pname: String) -> void:
	var pos := _random_spawn()
	if _persist_url != "":
		var saved := await _load_player(pname)
		if not saved.is_empty():
			pos = Vector3(saved.x, saved.y + 0.5, saved.z)
	# Peer may have disconnected while we awaited the database.
	if not Net.player_names.has(id) and id != 1:
		return
	spawner.spawn({"id": id, "name": pname, "pos": pos})


func _random_spawn() -> Vector3:
	var angle := randf() * TAU
	return Vector3(cos(angle) * 3.0, 0.5, sin(angle) * 3.0)


func _spawn_player(data: Variant) -> Node:
	var p := PlayerScene.instantiate()
	p.name = str(data.id)
	p.peer_id = data.id
	p.player_name = data.name
	p.position = data.pos
	return p


func _on_peer_left(id: int) -> void:
	var node := players.get_node_or_null(str(id))
	var pname: String = Net.player_names.get(id, "Player%d" % id)
	if node:
		_save_player(pname, node.position)
		node.queue_free()
	Net.player_names.erase(id)
	chat_message.rpc("[SERVER]", "%s left the world." % pname)


func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server():
		return
	for p in players.get_children():
		if p.position.y < -25.0:
			p.position = Vector3(0, 2, 0)
			p.velocity = Vector3.ZERO


# ---------- Persistence (server only) ----------

func _load_player(pname: String) -> Dictionary:
	var http := HTTPRequest.new()
	add_child(http)
	var err := http.request(_persist_url + "/player/" + pname.uri_encode())
	if err != OK:
		http.queue_free()
		return {}
	var result: Array = await http.request_completed
	http.queue_free()
	# result: [result_code, response_code, headers, body]
	if result[0] != HTTPRequest.RESULT_SUCCESS or result[1] != 200:
		return {}
	var parsed: Variant = JSON.parse_string(result[3].get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed


func _save_player(pname: String, pos: Vector3) -> void:
	if _persist_url == "":
		return
	var http := HTTPRequest.new()
	add_child(http)
	var body := JSON.stringify({"name": pname, "x": pos.x, "y": pos.y, "z": pos.z})
	var err := http.request(_persist_url + "/player", ["Content-Type: application/json"],
		HTTPClient.METHOD_POST, body)
	if err != OK:
		http.queue_free()
		return
	await http.request_completed
	http.queue_free()


func _save_all() -> void:
	for p in players.get_children():
		var pname: String = Net.player_names.get(int(str(p.name)), "")
		if pname != "":
			_save_player(pname, p.position)


# ---------- Chat ----------

@rpc("any_peer", "call_local", "reliable")
func submit_chat(text: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = multiplayer.get_unique_id()
	text = text.strip_edges().substr(0, 200)
	if text.is_empty():
		return
	var pname: String = Net.player_names.get(id, "Player%d" % id)
	chat_message.rpc(pname, text)


@rpc("authority", "call_local", "reliable")
func chat_message(from: String, text: String) -> void:
	print("[chat] %s: %s" % [from, text])
	if hud.has_method("add_message"):
		hud.add_message(from, text)


func _back_to_menu(reason: String) -> void:
	if not reason.is_empty():
		Net.set_meta("last_error", reason)
	Net.leave()
	get_tree().change_scene_to_file.call_deferred("res://scenes/main.tscn")
