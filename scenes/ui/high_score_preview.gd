extends Control
## Stand-alone preview of the high score initials entry screen (no MPF needed).
## Run:  Godot --path . res://scenes/ui/high_score_preview.tscn
## Keys: Z / Slash = left / right flipper, Space = launch button (pick).
## Screenshot check:  -- --shot=<file.png> [--type=AB] [--wait=<s>]

const SLIDE := preload("res://slides/high_score.tscn")

var _slide: Node


func _ready() -> void:
	_slide = SLIDE.instantiate()
	add_child(_slide)
	_slide.action_update({}, {"player_num": 2, "value": 1234567, "award": "1"})
	var typed := _arg("--type=")
	for ch in typed:
		await get_tree().create_timer(0.15).timeout
		_pick_letter(ch)
	var shot := _arg("--shot=")
	if shot == "":
		return
	var wait := _arg("--wait=")
	await get_tree().create_timer(float(wait) if wait != "" else 1.0).timeout
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()


## Move to a letter and pick it, as the flippers and launch button would.
func _pick_letter(ch: String) -> void:
	var input = _slide.get_node("Entry/Letters")
	while input.get_child(input.selected_index).text != ch:
		_send("right")
	_send("select")


func _send(action: String) -> void:
	MPF.server.text_input.emit({"action": action})


func _arg(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return ""


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_Z:
			_send("left")
		KEY_SLASH:
			_send("right")
		KEY_SPACE:
			_send("select")
