extends Control
## Top-right ball tracker: one balloon per ball in the game.
## Balls already played show at 25% opacity. When a ball drains, the balloon
## for that ball pops (stretch, burst, shreds) and comes back faded.

const BALLOON := preload("res://assets/ui/balloon.png")
const ICON_SIZE := Vector2(120, 104.8)
const SPENT_ALPHA := 0.25

## Centre of the balloon row inside this 380x200 frame (from the Figma layout).
@export var row_center := Vector2(201.69, 65.5)
@export var default_balls := 3

var _icons: Array[TextureRect] = []
var _row: HBoxContainer


func _ready() -> void:
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 0)
	add_child(_row)
	move_child(_row, 0)
	if Engine.is_editor_hint():
		_build(default_balls)
		return
	_build(_balls_per_game())
	refresh()
	MPF.game.player_update.connect(_on_player_update)
	MPF.server.add_event_handler("ball_will_end", _on_ball_will_end)
	MPF.server.add_event_handler("player_turn_started", _on_turn_started)


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	MPF.server.remove_event_handler("ball_will_end", _on_ball_will_end)
	MPF.server.remove_event_handler("player_turn_started", _on_turn_started)


## Show the current player's balls: used ones faded, the rest full.
func refresh() -> void:
	var ball := int(MPF.game.player.get("ball", 1)) if not Engine.is_editor_hint() else 1
	set_spent(ball - 1)


func set_spent(count: int) -> void:
	for i in _icons.size():
		var icon := _icons[i]
		icon.scale = Vector2.ONE
		icon.rotation = 0.0
		icon.modulate.a = SPENT_ALPHA if i < count else 1.0


## Pop the balloon at index (0-based). Used for the ball that just drained.
func pop(index: int) -> void:
	if index < 0 or index >= _icons.size():
		return
	var icon := _icons[index]
	if icon.modulate.a < 1.0:
		return   # already spent
	icon.pivot_offset = ICON_SIZE / 2.0
	var center := icon.global_position + ICON_SIZE / 2.0 - global_position

	var t := create_tween()
	# 1. strain: puff up and wobble
	t.tween_property(icon, "scale", Vector2(1.18, 1.1), 0.12).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(icon, "rotation", deg_to_rad(-6), 0.06)
	t.tween_property(icon, "scale", Vector2(1.28, 1.28), 0.06).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(icon, "rotation", deg_to_rad(5), 0.06)
	# 2. pop: vanish instantly and burst
	t.tween_callback(func():
		icon.modulate.a = 0.0
		icon.rotation = 0.0
		_burst(center))
	# 3. come back faded
	t.tween_interval(0.45)
	t.tween_callback(func(): icon.scale = Vector2(0.6, 0.6))
	t.tween_property(icon, "modulate:a", SPENT_ALPHA, 0.35)
	t.parallel().tween_property(icon, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _build(count: int) -> void:
	for c in _row.get_children():
		c.queue_free()
	_icons.clear()
	for i in count:
		var icon := TextureRect.new()
		icon.texture = BALLOON
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = ICON_SIZE
		_row.add_child(icon)
		_icons.append(icon)
	var width := ICON_SIZE.x * count
	_row.position = row_center - Vector2(width, ICON_SIZE.y) / 2.0
	_row.size = Vector2(width, ICON_SIZE.y)


func _burst(at: Vector2) -> void:
	# Flash ring
	var ring := _Ring.new()
	ring.position = at
	add_child(ring)
	var rt := ring.create_tween()
	rt.tween_property(ring, "radius", 70.0, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	rt.parallel().tween_property(ring, "modulate:a", 0.0, 0.25)
	rt.tween_callback(ring.queue_free)
	# Rubber shreds
	for colour in [Color(1, 0.95, 0.95), Color(1, 0.82, 0.84)]:
		var p := CPUParticles2D.new()
		p.position = at
		p.one_shot = true
		p.explosiveness = 1.0
		p.amount = 14
		p.lifetime = 0.7
		p.direction = Vector2.UP
		p.spread = 180.0
		p.initial_velocity_min = 180.0
		p.initial_velocity_max = 420.0
		p.gravity = Vector2(0, 900)
		p.damping_min = 80.0
		p.damping_max = 160.0
		p.angular_velocity_min = -720.0
		p.angular_velocity_max = 720.0
		p.scale_amount_min = 4.0
		p.scale_amount_max = 9.0
		p.color = colour
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 1))
		fade.set_color(1, Color(1, 1, 1, 0))
		p.color_ramp = fade
		add_child(p)
		p.emitting = true
		get_tree().create_timer(1.0).timeout.connect(p.queue_free)


func _balls_per_game() -> int:
	var s = MPF.game.settings.get("balls_per_game")
	if s is Dictionary and s.get("value") != null:
		return int(s.value)
	return default_balls


func _on_player_update(var_name: String, _value) -> void:
	if var_name == "ball":
		refresh()


func _on_ball_will_end(_payload = null) -> void:
	pop(int(MPF.game.player.get("ball", 1)) - 1)


func _on_turn_started(_payload = null) -> void:
	# player_turn_started arrives before GMC switches MPF.game.player
	await get_tree().process_frame
	refresh()


class _Ring extends Node2D:
	var radius := 10.0:
		set(v):
			radius = v
			queue_redraw()

	func _draw() -> void:
		draw_arc(Vector2.ZERO, radius, 0, TAU, 48, Color(1, 1, 1, 0.9), 6.0, true)
