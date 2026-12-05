extends Node
## Gives the parent Control a quick "pop" whenever a score variable goes up.
## Add as a child of the score label and set variable_name / is_machine_var.

@export var variable_name: String = "score"
## true = machine variable (bench score), false = current player variable
@export var is_machine_var: bool = false
@export var pop_scale: float = 1.15
@export var pop_time: float = 0.18

var _tween: Tween

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	if is_machine_var:
		MPF.game.machine_update.connect(_on_update)
	else:
		MPF.game.player_update.connect(_on_update)

func _on_update(var_name: String, _value: Variant) -> void:
	if var_name != variable_name:
		return
	var target: Control = get_parent()
	target.pivot_offset = target.size / 2.0
	if _tween:
		_tween.kill()
	_tween = create_tween()
	target.scale = Vector2.ONE * pop_scale
	_tween.tween_property(target, "scale", Vector2.ONE, pop_time) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
