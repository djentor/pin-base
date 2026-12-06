extends MPFWidget
## Centre-screen callout (e.g. "LAUNCH BALL / Hit the boat to stop it").
## Text comes from widget_player tokens: title, subtitle.
## Pops in, then gently sways and breathes until removed.
## widget_player action "update" with a new title pops it in again;
## action "method" + method: hide_title fades the title out and keeps the subtitle.

@export var sway_degrees := 1.6
@export var sway_period := 3.2
@export var breathe_amount := 0.035
@export var breathe_period := 2.2

@onready var _title: Control = $Title
@onready var _subtitle: Control = $Subtitle

var _t := 0.0
var _idle := false
var _title_hidden := false
var _intro: Tween
var _hide: Tween


func _ready() -> void:
	_play_intro()


func action_update(settings: Dictionary, kwargs: Dictionary = {}) -> void:
	var before: String = _title.text
	super(settings, kwargs)
	if _title.text != before and _title.text.strip_edges() != "":
		_play_intro()


## widget_player: action: method, method: hide_title
func hide_title(_settings = null, _kwargs = null) -> void:
	_title_hidden = true
	if _intro and _intro.is_valid() and not _idle:
		# Launched mid-intro: finish the subtitle immediately so it stays.
		_intro.kill()
		_subtitle.modulate.a = 1.0
		_subtitle.scale = Vector2.ONE
		_subtitle.position.y = 532.7
		_idle = true
	var t := create_tween().set_parallel()
	_hide = t
	t.tween_property(_title, "modulate:a", 0.0, 0.35)
	t.tween_property(_title, "scale", Vector2(1.25, 1.25), 0.35).set_ease(Tween.EASE_IN)


func _play_intro() -> void:
	for tw in [_intro, _hide]:
		if tw and tw.is_valid():
			tw.kill()
	_idle = false
	_title_hidden = false
	_title.position.y = 400.0
	_subtitle.position.y = 532.7
	for n in [_title, _subtitle]:
		n.pivot_offset = n.size / 2.0
		n.modulate.a = 0.0
		n.scale = Vector2(0.35, 0.35)
	_title.rotation = deg_to_rad(-8)
	_subtitle.position.y += 40
	var t := create_tween().set_parallel()
	_intro = t
	t.tween_property(_title, "modulate:a", 1.0, 0.18)
	t.tween_property(_title, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_title, "rotation", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_subtitle, "modulate:a", 1.0, 0.3).set_delay(0.2)
	t.tween_property(_subtitle, "scale", Vector2.ONE, 0.45).set_delay(0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(_subtitle, "position:y", _subtitle.position.y - 40, 0.45).set_delay(0.2) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.chain().tween_callback(func(): _idle = true)


func _process(delta: float) -> void:
	if not _idle:
		return
	_t += delta
	# Title and subtitle drift slightly out of phase so it feels hand-held, not mechanical.
	if not _title_hidden:
		_title.rotation = deg_to_rad(sway_degrees) * sin(_t * TAU / sway_period)
		_title.scale = Vector2.ONE * (1.0 + breathe_amount * sin(_t * TAU / breathe_period))
	_subtitle.rotation = deg_to_rad(sway_degrees * 0.6) * sin(_t * TAU / sway_period + 1.3)
	_subtitle.scale = Vector2.ONE * (1.0 + breathe_amount * 0.6 * sin(_t * TAU / breathe_period + 0.9))
