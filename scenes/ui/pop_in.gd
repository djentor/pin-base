extends Control
## Pops this control in when it appears: grows from small with a slight tilt and
## settles, then gently breathes (used for the GAME OVER title).

@export var delay := 0.0
@export var breathe_amount := 0.03
@export var breathe_period := 2.4

var _t := 0.0
var _idle := false


func _ready() -> void:
	pivot_offset = size / 2.0
	modulate.a = 0.0
	scale = Vector2(0.3, 0.3)
	rotation = deg_to_rad(-6)
	var t := create_tween().set_parallel()
	t.tween_property(self, "modulate:a", 1.0, 0.2).set_delay(delay)
	t.tween_property(self, "scale", Vector2.ONE, 0.6).set_delay(delay) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "rotation", 0.0, 0.6).set_delay(delay) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func(): _idle = true)


func _process(delta: float) -> void:
	if not _idle:
		return
	_t += delta
	scale = Vector2.ONE * (1.0 + breathe_amount * sin(_t * TAU / breathe_period))
