extends MPFWidget
## Centre-screen callout (e.g. "LAUNCH BALL / Hit the boat to stop it").
## Text comes from widget_player tokens: title, subtitle. The big third line shows the
## event arg ticks_remaining (timer tick events = hurry-up countdown) or a token of the
## same name (e.g. the jackpot amount); empty otherwise.
## Pops in, then gently sways and breathes until removed.
## widget_player action "update" with a new title pops it in again;
## action "method" + method: hide_title fades the title out and keeps the subtitle.

@export var sway_degrees := 1.6
@export var sway_period := 3.2
@export var breathe_amount := 0.035
@export var breathe_period := 2.2

@onready var _title: Control = $Title
@onready var _subtitle: Control = $Subtitle
@onready var _countdown: Label = $Countdown

var _t := 0.0
var _idle := false
var _title_hidden := false
var _intro: Tween
var _hide: Tween


func _ready() -> void:
	_play_intro()


func action_update(settings: Dictionary, kwargs: Dictionary = {}) -> void:
	var before: String = _title.text
	var count_before: String = _countdown.text
	super(settings, kwargs)
	_layout_countdown()
	if _title.text != before and _title.text.strip_edges() != "":
		_play_intro()
	if _countdown.text != count_before:
		_swap_countdown(count_before)


## The big line sits under the subtitle, or straight under the title when there's
## no subtitle (e.g. HIT SEWER + countdown). Measured to keep >= 24 px between lines.
const COUNTDOWN_Y_UNDER_SUBTITLE := 630.0
const COUNTDOWN_Y_UNDER_TITLE := 536.0

func _layout_countdown() -> void:
	var no_subtitle: bool = (_subtitle as Label).text.strip_edges() == ""
	_countdown.position.y = COUNTDOWN_Y_UNDER_TITLE if no_subtitle else COUNTDOWN_Y_UNDER_SUBTITLE


## Big line (event arg / token ticks_remaining, e.g. the hurry-up countdown): the old
## number fades out quickly while the new one scales in from small to full size.
func _swap_countdown(old_text: String) -> void:
	if old_text != "":
		var ghost := Label.new()
		ghost.text = old_text
		ghost.position = _countdown.position
		ghost.size = _countdown.size
		ghost.horizontal_alignment = _countdown.horizontal_alignment
		ghost.vertical_alignment = _countdown.vertical_alignment
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.add_theme_font_override("font", _countdown.get_theme_font("font"))
		ghost.add_theme_font_size_override("font_size", _countdown.get_theme_font_size("font_size"))
		ghost.add_theme_color_override("font_color", _countdown.get_theme_color("font_color"))
		ghost.add_theme_constant_override("outline_size", _countdown.get_theme_constant("outline_size"))
		ghost.add_theme_color_override("font_outline_color", _countdown.get_theme_color("font_outline_color"))
		ghost.pivot_offset = ghost.size / 2.0
		add_child(ghost)
		var out := create_tween().set_parallel()
		out.tween_property(ghost, "modulate:a", 0.0, 0.15)
		out.tween_property(ghost, "scale", Vector2(0.8, 0.8), 0.15)
		out.chain().tween_callback(ghost.queue_free)
	if _countdown.text == "":
		return
	_countdown.pivot_offset = _countdown.size / 2.0
	_countdown.scale = Vector2(0.3, 0.3)
	_countdown.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_countdown, "modulate:a", 1.0, 0.12).set_delay(0.08)
	t.tween_property(_countdown, "scale", Vector2.ONE, 0.4).set_delay(0.08) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
