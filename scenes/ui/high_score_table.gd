extends Control
## Top 5 high score list for the attract screen (Figma "Attract - High Scores", node 7:29).
## Reads MPF's high score machine vars (score1_name / score1_value ... score5_*), set by
## the high_score mode (modes/high_score/config/high_score.yaml).
## Rows slide in from the bottom one after another, stay up, slide away and come back
## every `replay_every` seconds while attract runs.

const UiFont := preload("res://scenes/ui/ui_font.gd")

@export var rows := 5
## Seconds between replays of the slide-in (0 = only once).
@export var replay_every := 20.0
## Delay between rows sliding in.
@export var stagger := 0.12
@export var slide_time := 0.6

# Layout from Figma (1920x1080): rows start at y 240, 40 px text box + 100 px gap.
const ROW_TOP := 240.0
const ROW_PITCH := 140.0
const ROW_BOX := 40.0
const NAME_X := 436.84
const NAME_W := 250.0
const SCORE_X := 837.66
const SCORE_W := 799.0
const FONT_SIZE := 100
const ROW_H := 140.0       # label height (the 100 px font overflows Figma's 40 px box)

var _rows: Array[Control] = []
var _names: Array[Label] = []
var _scores: Array[Label] = []
var _anim: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in rows:
		var row := Control.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.size = Vector2(1920, ROW_H)
		row.position = Vector2(0, _row_y(i))
		var n := _label(NAME_X, NAME_W)
		var s := _label(SCORE_X, SCORE_W)
		row.add_child(n)
		row.add_child(s)
		add_child(row)
		_rows.append(row)
		_names.append(n)
		_scores.append(s)
	refresh()
	if not Engine.is_editor_hint():
		MPF.game.machine_update.connect(_on_machine_update)
	play_in()


func _exit_tree() -> void:
	if not Engine.is_editor_hint() and MPF.game.machine_update.is_connected(_on_machine_update):
		MPF.game.machine_update.disconnect(_on_machine_update)


## Fill the rows from the machine vars. Empty slots stay blank.
func refresh() -> void:
	var vars: Dictionary = {} if Engine.is_editor_hint() else MPF.game.machine_vars
	for i in rows:
		var initials = vars.get("score%d_name" % (i + 1), "")
		var value = vars.get("score%d_value" % (i + 1), null)
		_names[i].text = str(initials) if initials != null else ""
		_scores[i].text = _fmt(value)


## Slide every row up from below the screen, one after another.
func play_in() -> void:
	if _anim and _anim.is_valid():
		_anim.kill()
	_anim = create_tween().set_parallel()
	for i in _rows.size():
		var row := _rows[i]
		row.position.y = 1080.0 + i * 40.0
		row.modulate.a = 0.0
		var d := i * stagger
		_anim.tween_property(row, "position:y", _row_y(i), slide_time).set_delay(d) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)   # no overshoot into the title
		_anim.tween_property(row, "modulate:a", 1.0, slide_time * 0.5).set_delay(d)
	if replay_every > 0.0:
		_anim.chain().tween_interval(replay_every)
		_anim.chain().tween_callback(_play_out)


## Slide the rows away upward, then bring them back in.
func _play_out() -> void:
	_anim = create_tween().set_parallel()
	for i in _rows.size():
		var d := i * stagger * 0.5
		_anim.tween_property(_rows[i], "position:y", _row_y(i) - 60.0, 0.35).set_delay(d) \
			.set_ease(Tween.EASE_IN)
		_anim.tween_property(_rows[i], "modulate:a", 0.0, 0.35).set_delay(d)
	_anim.chain().tween_interval(0.3)
	_anim.chain().tween_callback(play_in)


func _row_y(i: int) -> float:
	# Centre the tall label on Figma's 40 px row box.
	return ROW_TOP + i * ROW_PITCH + ROW_BOX / 2.0 - ROW_H / 2.0


func _label(x: float, w: float) -> Label:
	var l := Label.new()
	l.position = Vector2(x, 0)
	l.size = Vector2(w, ROW_H)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", FONT_SIZE)
	l.add_theme_color_override("font_color", Color.WHITE)
	var f := UiFont.new()
	f.family = "Melted Monster"
	f.spacing = 10.0           # Figma tracking 10%
	f.stroke = 4.0
	f.stroke_color = Color.BLACK
	l.add_child(f)
	return l


func _fmt(value) -> String:
	if value == null or str(value) == "":
		return ""
	var n := int(value)
	if Engine.is_editor_hint() or n < 1000:
		return str(n)
	return MPF.util.comma_sep(n)


func _on_machine_update(var_name: String, _value) -> void:
	if var_name.begins_with("score") and (var_name.ends_with("_name") or var_name.ends_with("_value")):
		refresh()
