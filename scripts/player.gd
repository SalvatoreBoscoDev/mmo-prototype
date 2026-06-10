extends CharacterBody3D
## One player. The SERVER simulates all movement; clients only send input.
## Position/rotation replicate to everyone via MultiplayerSynchronizer.

const SPEED := 5.5
const JUMP_VELOCITY := 8.0
const GRAVITY := 20.0
const MOUSE_SENSITIVITY := 0.003

var peer_id := 1
var player_name := "Player"

# Server-side latest input from this player's client.
var _input_dir := Vector2.ZERO
var _jump_held := false

@onready var cam_rig: Node3D = $CamRig
@onready var spring_arm: SpringArm3D = $CamRig/SpringArm3D
@onready var camera: Camera3D = $CamRig/SpringArm3D/Camera3D


func _ready() -> void:
	$Label3D.text = player_name

	# Stable per-player color derived from peer id.
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color.from_hsv(fposmod(float(peer_id) * 0.6180339887, 1.0), 0.65, 0.9)
	$Mesh.material_override = mat

	spring_arm.rotation_degrees.x = -20.0
	spring_arm.add_excluded_object(get_rid())

	if _is_local():
		camera.current = true
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		cam_rig.visible = false


func _is_local() -> bool:
	return peer_id == multiplayer.get_unique_id()


func _input(event: InputEvent) -> void:
	if not _is_local():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		cam_rig.rotation.y -= event.relative.x * MOUSE_SENSITIVITY
		spring_arm.rotation.x = clampf(
			spring_arm.rotation.x - event.relative.y * MOUSE_SENSITIVITY,
			deg_to_rad(-75.0), deg_to_rad(20.0))
	elif event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed \
			and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not Net.chat_active:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if _is_local():
		_gather_and_send_input()
	if multiplayer.is_server():
		_simulate(delta)


func _gather_and_send_input() -> void:
	var dir := Vector2.ZERO
	var jump := false
	if not Net.chat_active and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		dir = dir.rotated(-cam_rig.rotation.y)  # camera-relative movement
		jump = Input.is_action_pressed("jump")
	if multiplayer.is_server():
		_input_dir = dir
		_jump_held = jump
	else:
		send_input.rpc_id(1, dir, jump)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func send_input(dir: Vector2, jump: bool) -> void:
	# Server only, and only from the peer that owns this player.
	if not multiplayer.is_server():
		return
	if multiplayer.get_remote_sender_id() != peer_id:
		return
	_input_dir = dir.limit_length(1.0)
	_jump_held = jump


func _simulate(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	elif _jump_held:
		velocity.y = JUMP_VELOCITY

	var dir3 := Vector3(_input_dir.x, 0.0, _input_dir.y)
	velocity.x = dir3.x * SPEED
	velocity.z = dir3.z * SPEED

	if dir3.length_squared() > 0.01:
		$Mesh.rotation.y = lerp_angle($Mesh.rotation.y, atan2(-dir3.x, -dir3.z), 12.0 * delta)

	move_and_slide()
