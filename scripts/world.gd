extends Node3D
## The shared zone. Server-authoritative: only the server spawns players,
## simulates movement, and relays chat.

const PlayerScene := preload("res://scenes/player.tscn")

@onready var spawner: MultiplayerSpawner = $PlayerSpawner
@onready var players: Node3D = $Players
@onready var hud := $HUD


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
			if Net.mode == Net.Mode.HOST:
				Net.player_names[1] = Net.local_name
				_spawn(1, Net.local_name)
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
	_spawn(id, pname)
	chat_message.rpc("[SERVER]", "%s joined the world." % pname)


func _spawn(id: int, pname: String) -> void:
	var angle := randf() * TAU
	var pos := Vector3(cos(angle) * 3.0, 0.5, sin(angle) * 3.0)
	spawner.spawn({"id": id, "name": pname, "pos": pos})


func _spawn_player(data: Variant) -> Node:
	var p := PlayerScene.instantiate()
	p.name = str(data.id)
	p.peer_id = data.id
	p.player_name = data.name
	p.position = data.pos
	return p


func _on_peer_left(id: int) -> void:
	var node := players.get_node_or_null(str(id))
	if node:
		node.queue_free()
	var pname: String = Net.player_names.get(id, "Player%d" % id)
	Net.player_names.erase(id)
	chat_message.rpc("[SERVER]", "%s left the world." % pname)


func _physics_process(_delta: float) -> void:
	if not multiplayer.is_server():
		return
	# Respawn anyone who falls off the world.
	for p in players.get_children():
		if p.position.y < -25.0:
			p.position = Vector3(0, 2, 0)
			p.velocity = Vector3.ZERO


# ---------- Chat ----------

@rpc("any_peer", "call_local", "reliable")
func submit_chat(text: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:  # call_local on the host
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
