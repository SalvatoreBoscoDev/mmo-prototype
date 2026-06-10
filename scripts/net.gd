extends Node
## Autoload: connection state, input actions, shared player registry.

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 64

enum Mode { NONE, SERVER, HOST, CLIENT }

var mode: Mode = Mode.NONE
var local_name := "Player"
var join_ip := "127.0.0.1"
var join_port := DEFAULT_PORT
var player_names := {}  # peer_id -> display name (server-side truth)
var chat_active := false  # true while the chat box has focus (blocks movement)


func _ready() -> void:
	_setup_input_actions()


func start_server(port: int = DEFAULT_PORT) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		push_error("Failed to start server on port %d (error %d)" % [port, err])
		return err
	multiplayer.multiplayer_peer = peer
	print("[server] Listening on UDP port %d" % port)
	return OK


func join_server(ip: String, port: int) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, port)
	if err != OK:
		push_error("Failed to create client (error %d)" % err)
		return err
	multiplayer.multiplayer_peer = peer
	return OK


func leave() -> void:
	if multiplayer.multiplayer_peer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	mode = Mode.NONE
	player_names.clear()
	chat_active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _setup_input_actions() -> void:
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("move_forward", [KEY_W, KEY_UP])
	_add_key_action("move_back", [KEY_S, KEY_DOWN])
	_add_key_action("jump", [KEY_SPACE])
	_add_key_action("open_chat", [KEY_ENTER, KEY_KP_ENTER])
	_add_key_action("release_mouse", [KEY_ESCAPE])


func _add_key_action(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
