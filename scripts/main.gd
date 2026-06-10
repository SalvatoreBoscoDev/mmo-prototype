extends Control
## Main menu. Also boots straight into dedicated-server mode when run headless
## or with `-- --server` on the command line.

var name_edit: LineEdit
var ip_edit: LineEdit
var port_edit: LineEdit
var status_label: Label


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or "--server" in args:
		Net.mode = Net.Mode.SERVER
		for a in args:
			if a.begins_with("--port="):
				Net.join_port = int(a.split("=")[1])
		get_tree().change_scene_to_file.call_deferred("res://scenes/world.tscn")
		return
	_build_menu()


func _build_menu() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.09, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(360, 0)
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Small MMO Prototype"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	box.add_child(title)

	box.add_child(_labeled("Character name:"))
	name_edit = LineEdit.new()
	name_edit.text = "Adventurer%d" % (randi() % 1000)
	name_edit.max_length = 20
	box.add_child(name_edit)

	box.add_child(_labeled("Server address:"))
	ip_edit = LineEdit.new()
	ip_edit.text = "127.0.0.1"
	box.add_child(ip_edit)

	box.add_child(_labeled("Port:"))
	port_edit = LineEdit.new()
	port_edit.text = str(Net.DEFAULT_PORT)
	box.add_child(port_edit)

	var join_btn := Button.new()
	join_btn.text = "Join Server"
	join_btn.pressed.connect(_on_join)
	box.add_child(join_btn)

	var host_btn := Button.new()
	host_btn.text = "Host (serve + play)"
	host_btn.pressed.connect(_on_host)
	box.add_child(host_btn)

	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.add_theme_color_override("font_color", Color(1.0, 0.6, 0.6))
	box.add_child(status_label)

	if Net.has_meta("last_error"):
		status_label.text = str(Net.get_meta("last_error"))
		Net.remove_meta("last_error")


func _labeled(text: String) -> Label:
	var l := Label.new()
	l.text = text
	return l


func _on_join() -> void:
	if not _read_fields():
		return
	Net.mode = Net.Mode.CLIENT
	get_tree().change_scene_to_file("res://scenes/world.tscn")


func _on_host() -> void:
	if not _read_fields():
		return
	Net.mode = Net.Mode.HOST
	get_tree().change_scene_to_file("res://scenes/world.tscn")


func _read_fields() -> bool:
	Net.local_name = name_edit.text.strip_edges()
	if Net.local_name.is_empty():
		status_label.text = "Enter a character name."
		return false
	Net.join_ip = ip_edit.text.strip_edges()
	Net.join_port = int(port_edit.text)
	if Net.join_port <= 0 or Net.join_port > 65535:
		status_label.text = "Invalid port."
		return false
	return true
