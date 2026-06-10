extends CanvasLayer
## Chat HUD. Enter opens the box, Enter sends, Esc cancels.

var log_label: RichTextLabel
var input_edit: LineEdit


func _ready() -> void:
	# No UI needed on a dedicated server.
	if DisplayServer.get_name() == "headless":
		return

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	panel.offset_left = 12.0
	panel.offset_right = 452.0
	panel.offset_top = -244.0
	panel.offset_bottom = -12.0
	panel.self_modulate = Color(1, 1, 1, 0.75)
	root.add_child(panel)

	var box := VBoxContainer.new()
	panel.add_child(box)

	log_label = RichTextLabel.new()
	log_label.scroll_following = true
	log_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_label.add_theme_font_size_override("normal_font_size", 14)
	box.add_child(log_label)

	input_edit = LineEdit.new()
	input_edit.placeholder_text = "Press Enter to chat"
	input_edit.editable = false
	input_edit.text_submitted.connect(_on_submitted)
	input_edit.focus_exited.connect(_close_chat)
	box.add_child(input_edit)

	var hint := Label.new()
	hint.text = "WASD move | Space jump | Mouse look | Enter chat | Esc free mouse"
	hint.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hint.position = Vector2(12, 8)
	hint.add_theme_font_size_override("font_size", 13)
	hint.self_modulate = Color(1, 1, 1, 0.6)
	root.add_child(hint)


func _unhandled_input(event: InputEvent) -> void:
	if input_edit == null:
		return
	if event.is_action_pressed("open_chat") and not Net.chat_active:
		_open_chat()
		get_viewport().set_input_as_handled()


func _open_chat() -> void:
	Net.chat_active = true
	input_edit.editable = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	input_edit.grab_focus()


func _close_chat() -> void:
	Net.chat_active = false
	input_edit.editable = false
	input_edit.text = ""
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_submitted(text: String) -> void:
	if not text.strip_edges().is_empty():
		get_parent().submit_chat.rpc_id(1, text)
	input_edit.release_focus()  # triggers _close_chat


func add_message(from: String, text: String) -> void:
	if log_label == null:
		return
	log_label.push_bold()
	log_label.add_text("%s: " % from)
	log_label.pop()
	log_label.add_text(text + "\n")
