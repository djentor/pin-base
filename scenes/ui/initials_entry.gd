extends Control
## Styles the high score initials picker (GMC MPFTextInput) on slides/high_score.tscn
## with the game's fonts, and blinks the letter being chosen.
## Controls (modes/high_score/config/high_score.yaml): flippers move left/right,
## launch button picks the letter. DEL removes the last letter, END saves.

const UiFont := preload("res://scenes/ui/ui_font.gd")
const RED := Color(0.741, 0.016, 0.02)

@export var input_path: NodePath = ^"Letters"
@export var display_path: NodePath = ^"../Initials"

var _cursor_on := true


func _ready() -> void:
	var input := get_node(input_path)
	var letters := LabelSettings.new()
	letters.font = UiFont.get_font("Shadow of the deads Over", ["Impact"])
	letters.font_size = 64
	letters.font_color = Color.WHITE
	letters.outline_size = 16
	letters.outline_color = Color.BLACK
	var special := letters.duplicate() as LabelSettings
	special.font_size = 44
	input.character_appearance = letters
	input.special_appearance = special
	input.highlight_color = RED
	# Initials box: letters picked so far, "_" for the empty slots (e.g. "AB_").
	input.text_changed.connect(_show_initials)
	_show_initials("")
	# Blink the initials so the letter being picked stands out.
	var t := Timer.new()
	t.wait_time = 0.4
	t.autostart = true
	t.timeout.connect(_blink)
	add_child(t)


## Grow the letter being picked so it's obvious which one the launch button will take
## (GMC's own highlight only pulses its colour).
func _process(_delta: float) -> void:
	var input := get_node(input_path)
	for i in input.get_child_count():
		var c := input.get_child(i) as Control
		var target := 1.35 if i == input.selected_index else 1.0
		c.pivot_offset = c.size / 2.0
		c.scale = c.scale.lerp(Vector2.ONE * target, 0.35)


func _show_initials(text: String) -> void:
	var input := get_node(input_path)
	var display := get_node_or_null(display_path) as Label
	if display:
		display.text = text + "_".repeat(maxi(0, int(input.max_length) - text.length()))


func _blink() -> void:
	_cursor_on = not _cursor_on
	var display := get_node_or_null(display_path) as Label
	if display:
		display.modulate.a = 1.0 if _cursor_on else 0.55
