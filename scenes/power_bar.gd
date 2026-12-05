extends Control
## Launcher power meter. Follows the MPF machine variable "launcher_power"
## (0-100), which machine_code/charge_launcher.py updates while the launch
## button is held. The fill eases toward the latest value and shifts colour
## from cool to hot as power rises.

const POWER_VAR := "launcher_power"

@export var low_color: Color = Color(0.0, 0.85, 1.0)
@export var mid_color: Color = Color(1.0, 0.85, 0.1)
@export var high_color: Color = Color(1.0, 0.2, 0.15)
## How quickly the bar catches up to the real value (higher = snappier).
@export var ease_speed: float = 18.0

@onready var _bar: ProgressBar = $Bar
@onready var _fill_style: StyleBoxFlat = _bar.get_theme_stylebox("fill").duplicate()

var _target := 0.0

func _ready() -> void:
	_bar.add_theme_stylebox_override("fill", _fill_style)
	if Engine.is_editor_hint():
		return
	MPF.game.machine_update.connect(_on_machine_update)
	_target = _to_percent(MPF.game.machine_vars.get(POWER_VAR, 0))
	_bar.value = _target

func _on_machine_update(var_name: String, value: Variant) -> void:
	if var_name == POWER_VAR:
		_target = _to_percent(value)

func _process(delta: float) -> void:
	_bar.value = lerpf(_bar.value, _target, clampf(delta * ease_speed, 0.0, 1.0))
	var t := _bar.value / 100.0
	_fill_style.bg_color = low_color.lerp(mid_color, t * 2.0) if t < 0.5 \
		else mid_color.lerp(high_color, (t - 0.5) * 2.0)

func _to_percent(value: Variant) -> float:
	return clampf(float(value if value != null else 0), 0.0, 100.0)
