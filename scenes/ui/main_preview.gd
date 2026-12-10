extends Control
## Stand-alone preview of the main game screen with fake game data (no MPF needed).
## Run:  Godot --path . res://scenes/ui/main_preview.tscn
## Walks through the SS Georgie game-start mode like modes/ss_georgie does:
##   B  ball ready: boat start video, LAUNCH BALL / Hit the boat to stop it, power meter
##   Space (hold) charge, release to launch: title and power meter fade out
##   H  first playfield hit: Hi Georgie video, GET THE BOAT / Hit the sewer targets
##   G  Georgie over (1:28): PW Teeth full screen, then normal play with no text
##   D  drain (balloon pop; PW Teeth during Hi Georgie, otherwise a random drain_ clip)
## Other keys: S add score, 1-4 players, N next player, R reset scores
## Screenshot checks:  -- --shot=<file.png> [--stage=launched|georgie|teeth|normal|drain]
##                      [--wait=<s>] [--power=<0-100>] [--pop] [--multi] [--clip=<name>]

const MAIN := preload("res://slides/main.tscn")
const CALLOUT := preload("res://widgets/callout.tscn")

var _slide: MPFSlide
var _callout: Node
var _charge_start := -1.0


func _ready() -> void:
	_set_players(4 if "--multi" in OS.get_cmdline_user_args() else 1)
	_slide = MAIN.instantiate()
	add_child(_slide)
	_bg().clip_finished.connect(_on_clip_finished)
	_ball_ready()
	var stage := _arg("--stage=")
	var clip := _arg("--clip=")
	if clip != "":
		_bg().play(clip)
	var shot := _arg("--shot=")
	if shot == "":
		return
	# Save a frame after the intro animation, then quit (for checks).
	await get_tree().create_timer(1.0).timeout
	match stage:
		"launched":
			_launched()
		"georgie":
			_launched()
			_georgie()
		"teeth":
			_launched()
			_georgie()
			_teeth()
		"normal":
			_launched()
			_normal()
		"drain":
			_launched()
			_normal()
			_bg()._on_drain()
	var wait := _arg("--wait=")
	await get_tree().create_timer(float(wait) if wait != "" else 1.5).timeout
	if _arg("--power=") != "":
		_set_power(float(_arg("--power=")))
		await get_tree().create_timer(1.0).timeout
	if "--pop" in OS.get_cmdline_user_args():
		_tracker().pop(0)
		await get_tree().create_timer(1.5).timeout
	get_viewport().get_texture().get_image().save_png(shot)
	get_tree().quit()


func _arg(prefix: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(prefix):
			return a.trim_prefix(prefix)
	return ""


# --- SS Georgie stages (what the MPF config triggers in a real game) ---

func _ball_ready() -> void:
	_slide.action_update({"tokens": {"mode_title": "SS GEORGIE", "bg_video": "boat_start"}})
	_meter().show_meter()
	_show_callout("LAUNCH BALL", "Hit the boat to stop it")


func _launched() -> void:
	if is_instance_valid(_callout):
		_callout.hide_title()
	_meter().hide_meter()


func _georgie() -> void:
	_bg().play("hi_georgie")
	if is_instance_valid(_callout):
		_callout.action_update({"tokens": {"title": "GET THE BOAT", "subtitle": "Hit the sewer targets"}})


func _teeth() -> void:
	_bg().play("pw_teeth")
	_remove_callout()


func _normal() -> void:
	# SS Georgie mode over: no mode text, no callout.
	_remove_callout()
	_slide.action_update({"tokens": {"mode_title": " "}})


func _on_clip_finished(clip: String) -> void:
	if clip == "pw_teeth":
		_normal()


# --- launcher (same curve as charge_launcher.py: 0-100% over 2 s, then full; auto-fire at 6 s) ---

func _process(_delta: float) -> void:
	if _charge_start < 0:
		return
	var held := Time.get_ticks_msec() / 1000.0 - _charge_start
	if held >= 6.0:
		_fire(100.0)
	else:
		_set_power(minf(held / 2.0, 1.0) * 100.0)


func _fire(pct: float) -> void:
	_charge_start = -1.0
	_set_power(pct)
	_launched()
	await get_tree().create_timer(0.6).timeout
	_set_power(0)


func _set_power(pct: float) -> void:
	MPF.game.machine_vars["launcher_power"] = pct
	MPF.game.machine_update.emit("launcher_power", pct)


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		if event.pressed:
			_charge_start = Time.get_ticks_msec() / 1000.0
		elif _charge_start >= 0:
			_fire(MPF.game.machine_vars.get("launcher_power", 0))
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_B:
			_ball_ready()
		KEY_H:
			_georgie()
		KEY_G:
			_teeth()
		KEY_D:
			_tracker().pop(int(MPF.game.player.ball) - 1)
			# Same as a real drain: PW Teeth during Hi Georgie, otherwise a random drain_ clip.
			var was: String = _bg().current
			_bg()._on_drain()
			if was == "hi_georgie":
				_remove_callout()
			await get_tree().create_timer(1.4).timeout
			MPF.game.player.ball = min(int(MPF.game.player.ball) + 1, 3)
		KEY_S:
			MPF.game.player.score += 12345
			MPF.game.player_update.emit("score", MPF.game.player.score)
		KEY_N:
			var i: int = (MPF.game.players.find(MPF.game.player) + 1) % MPF.game.num_players
			MPF.game.player = MPF.game.players[i]
			_tracker().refresh()
			_banner().refresh_scores()
		KEY_R:
			_set_players(MPF.game.num_players)
			_tracker().refresh()
			_banner().refresh_scores()
		KEY_1, KEY_2, KEY_3, KEY_4:
			_set_players(event.keycode - KEY_0)


func _set_players(n: int) -> void:
	MPF.game.players = []
	for i in n:
		MPF.game.players.append({"score": 123456789102 if i == 0 else 0, "ball": 1, "number": i + 1})
	MPF.game.num_players = n
	MPF.game.player = MPF.game.players[0]
	MPF.game.player_added.emit(n)


func _show_callout(title: String, subtitle: String) -> void:
	_remove_callout()
	_callout = CALLOUT.instantiate()
	_slide.add_child(_callout)
	_callout.action_update({"tokens": {"title": title, "subtitle": subtitle}})


func _remove_callout() -> void:
	if is_instance_valid(_callout):
		_callout.queue_free()
	_callout = null


func _tracker() -> Node:
	return _slide.get_node("Video/BallTracker")


func _meter() -> Node:
	return _slide.get_node("Video/PowerMeter")


func _bg() -> Node:
	return _slide.get_node("Video/BgVideo")


func _banner() -> Node:
	return _slide.get_node("Banner/Scores")
