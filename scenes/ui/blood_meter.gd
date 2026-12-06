extends Control
## Vertical launcher power meter in the IT style: a scratched glass tube that
## fills with blood while the launch button is held.
## Follows the MPF machine variable "launcher_power" (0-100) that
## machine_code/charge_launcher.py updates.
## Shown when a ball starts; fades out (with its children, e.g. the POWER label)
## once the ball is launched.

const POWER_VAR := "launcher_power"
const RED := Color(0.741, 0.016, 0.02)
const BLOOD_DARK := Color(0.32, 0.0, 0.01)
const BLOOD_HOT := Color(0.88, 0.07, 0.11)
const PAPER := Color(0.953, 0.953, 0.953)

## How quickly the fill catches up to the real value (higher = snappier).
@export var ease_speed := 14.0
## Show a demo value in the editor.
@export_range(0, 100) var editor_value := 65.0

var value := 0.0          # displayed 0-100
var _target := 0.0
var _t := 0.0
var _outline: PackedVector2Array
var _drops: Array = []    # [x, y, speed, size] droplets falling from the lip when it drains
var _fade: Tween

## Seconds the meter stays up after a launch so the player sees the shot power.
@export var hide_delay := 0.6


func _ready() -> void:
	resized.connect(_build_outline)
	_build_outline()
	if Engine.is_editor_hint():
		value = editor_value
		return
	MPF.game.machine_update.connect(_on_machine_update)
	_target = _to_percent(MPF.game.machine_vars.get(POWER_VAR, 0))
	value = _target
	MPF.server.add_event_handler("ball_started", _on_ball_started)
	MPF.server.add_event_handler("launcher_fired", _on_launched)


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		MPF.server.remove_event_handler("ball_started", _on_ball_started)
		MPF.server.remove_event_handler("launcher_fired", _on_launched)


func _on_ball_started(_p = null) -> void:
	show_meter()


func _on_launched(_p = null) -> void:
	hide_meter()


func show_meter() -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	visible = true
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 1.0, 0.25)


func hide_meter() -> void:
	if _fade and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	_fade.tween_interval(hide_delay)
	_fade.tween_property(self, "modulate:a", 0.0, 0.4)
	_fade.tween_callback(hide)


func _on_machine_update(var_name: String, v: Variant) -> void:
	if var_name == POWER_VAR:
		_target = _to_percent(v)


func _process(delta: float) -> void:
	_t += delta
	if not Engine.is_editor_hint():
		var before := value
		value = lerpf(value, _target, clampf(delta * ease_speed, 0.0, 1.0))
		# Fired / reset: shed a few drips down the glass as the level drops fast.
		if before - value > 4.0 and _drops.size() < 12:
			_drops.append([randf_range(0.2, 0.8) * size.x, _level_y(before), randf_range(120, 260), randf_range(3, 6)])
	for d in _drops:
		d[1] += d[2] * delta
	_drops = _drops.filter(func(d): return d[1] < size.y - 6)
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var inner := Rect2(Vector2(8, 8), size - Vector2(16, 16))
	var full := value >= 99.0
	var shake := Vector2(randf_range(-1.5, 1.5), randf_range(-1, 1)) if full else Vector2.ZERO
	draw_set_transform(shake)

	# Tube backing
	draw_colored_polygon(_outline, Color(0, 0, 0, 0.6))

	# Blood
	if value > 1.5:
		var top := _level_y(value)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var steps := 16
		for i in steps + 1:   # wavy, sloshing surface
			var x := inner.position.x + inner.size.x * i / steps
			var wave := sin(_t * 5.0 + i * 0.9) * 3.0 + sin(_t * 2.3 + i * 0.4) * 2.0
			# Keep the surface above the tube floor so the polygon never folds over itself.
			pts.append(Vector2(x, minf(top + wave, inner.end.y - 2.0)))
			cols.append(BLOOD_HOT)
		pts.append(Vector2(inner.end.x, inner.end.y))
		cols.append(BLOOD_DARK)
		pts.append(Vector2(inner.position.x, inner.end.y))
		cols.append(BLOOD_DARK)
		draw_polygon(pts, cols)
		# Drips hanging from the surface
		for i in 3:
			var x := inner.position.x + inner.size.x * (0.25 + 0.25 * i)
			var len := (10.0 + 8.0 * sin(_t * 1.7 + i * 2.1)) * (value / 100.0)
			draw_line(Vector2(x, top), Vector2(x, top - len), BLOOD_HOT, 4.0, true)
			draw_circle(Vector2(x, top - len), 3.5, BLOOD_HOT)
		# Glossy streak on the glass
		draw_line(Vector2(inner.position.x + 8, inner.end.y - 6), Vector2(inner.position.x + 8, top + 8),
			Color(1, 1, 1, 0.18), 5.0)

	# Falling droplets
	for d in _drops:
		draw_circle(Vector2(d[0], d[1]), d[3], BLOOD_HOT)

	# Tick marks (scratched notches)
	for i in range(1, 5):
		var y := inner.end.y - inner.size.y * i / 5.0
		draw_line(Vector2(w - 8, y), Vector2(w - 22, y + 2), Color(PAPER, 0.55), 2.0)

	# Torn-paper frame, pulsing red when fully charged
	var frame := PAPER
	if full:
		frame = PAPER.lerp(RED, 0.5 + 0.5 * sin(_t * 18.0))
	var closed := _outline.duplicate()
	closed.append(_outline[0])
	draw_polyline(closed, frame, 5.0, true)
	draw_set_transform(Vector2.ZERO)


func _level_y(v: float) -> float:
	var inner_h := size.y - 16
	return 8 + inner_h * (1.0 - v / 100.0)


## Hand-drawn looking outline: a rounded tube with a little jitter on each point.
func _build_outline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6661
	_outline = PackedVector2Array()
	var w := size.x
	var h := size.y
	var r := minf(w / 2.0, 16.0)
	var j := 2.5
	# Rounded rectangle, clockwise from the top-right corner; each side gets jittered points.
	var corners := [Vector2(w - r, r), Vector2(w - r, h - r), Vector2(r, h - r), Vector2(r, r)]
	var start_angles := [-PI / 2, 0.0, PI / 2, PI]
	for c in 4:
		for i in 5:   # quarter arc
			var a: float = start_angles[c] + (PI / 2) * i / 4.0
			_outline.append(corners[c] + Vector2(cos(a), sin(a)) * r + Vector2(rng.randf_range(-j, j), rng.randf_range(-j, j)))
		var from: Vector2 = corners[c] + Vector2(cos(start_angles[c] + PI / 2), sin(start_angles[c] + PI / 2)) * r
		var to: Vector2 = corners[(c + 1) % 4] + Vector2(cos(start_angles[c] + PI / 2), sin(start_angles[c] + PI / 2)) * r
		var n := int(from.distance_to(to) / 40.0)
		for i in range(1, n):   # rough edge between corners
			_outline.append(from.lerp(to, float(i) / n) + Vector2(rng.randf_range(-j, j), rng.randf_range(-j, j)))


func _to_percent(v: Variant) -> float:
	return clampf(float(v if v != null else 0), 0.0, 100.0)
