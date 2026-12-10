extends Control
## Stand-alone preview of the attract screen with fake high scores (no MPF needed).
## Run:  Godot --path . res://scenes/ui/attract_preview.tscn
## Keys: R replay the slide-in, N new random high scores.
## Screenshot check:  -- --shot=<file.png> [--wait=<s>]

const ATTRACT := preload("res://slides/attract.tscn")

var _slide: Node


func _ready() -> void:
	_fake_scores()
	MPF.game.machine_vars["credits_string"] = "FREE PLAY"
	_slide = ATTRACT.instantiate()
	add_child(_slide)
	var shot := _arg("--shot=")
	if shot == "":
		return
	var wait := _arg("--wait=")
	await get_tree().create_timer(float(wait) if wait != "" else 2.0).timeout
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()


func _fake_scores() -> void:
	var names := ["PEN", "BIL", "BEV", "BEN", "STN"]
	var value := 50000000
	for i in 5:
		_set_var("score%d_name" % (i + 1), names[i])
		_set_var("score%d_value" % (i + 1), value)
		value = int(value * randf_range(0.4, 0.8))


func _set_var(var_name: String, value) -> void:
	MPF.game.machine_vars[var_name] = value
	MPF.game.machine_update.emit(var_name, value)


func _arg(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return ""


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_R:
			_slide.get_node("HighScores").play_in()
		KEY_N:
			_fake_scores()
