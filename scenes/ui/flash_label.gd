extends Label
## Flashes a label between two text colours (e.g. "PRESS START": red <-> white).
## The outline swaps the other way so the text always stays readable
## (red text with a white stroke, then white text with a red stroke).

@export var color_a := Color(0.741, 0.016, 0.02)   # Figma red #BD0405
@export var color_b := Color.WHITE
## Seconds each colour stays on.
@export var interval := 0.5

var _on_a := true
var _timer: Timer


func _ready() -> void:
	_apply()
	_timer = Timer.new()
	_timer.wait_time = interval
	_timer.autostart = true
	_timer.timeout.connect(func():
		_on_a = not _on_a
		_apply())
	add_child(_timer)


func _apply() -> void:
	add_theme_color_override("font_color", color_a if _on_a else color_b)
	add_theme_color_override("font_outline_color", color_b if _on_a else color_a)
