extends HBoxContainer
## Bottom banner: player names and scores.
## 1 player  -> Figma "Single Player": PLAYER 1 | big score | PLAYER 1
## 2+ players -> Figma "Multiplayer": four 480px columns, score over name.

const RED := Color(0.741, 0.016, 0.02)
const SCORE_FONT := "Shadow of the deads Over"
const NAME_FONT := "Help Me"
const UiFont := preload("res://scenes/ui/ui_font.gd")

@export var preview_players := 4   # used in the editor only

var _score_labels: Array[Label] = []
var _layout_players := -1


func _ready() -> void:
	add_theme_constant_override("separation", 0)
	if Engine.is_editor_hint():
		_build(preview_players)
		return
	_build(MPF.game.num_players)
	MPF.game.player_added.connect(func(_n): _build(MPF.game.num_players))
	MPF.game.player_update.connect(_on_player_update)
	MPF.server.add_event_handler("player_turn_started", _on_turn_started)


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		MPF.server.remove_event_handler("player_turn_started", _on_turn_started)


func refresh_scores() -> void:
	for i in _score_labels.size():
		var score := 0
		if not Engine.is_editor_hint() and i < MPF.game.players.size():
			score = int(MPF.game.players[i].get("score", 0))
		_score_labels[i].text = _fmt(score)


func _build(num_players: int) -> void:
	num_players = max(num_players, 1)
	var single := num_players == 1
	if _layout_players == (1 if single else 4):
		refresh_scores()
		return
	_layout_players = 1 if single else 4
	for c in get_children():
		c.queue_free()
	_score_labels.clear()
	if single:
		add_child(_column([_label("PLAYER 1", NAME_FONT, 32, RED, 0)], true))
		var s := _label("0", SCORE_FONT, 48, Color.BLACK, 4.8, 4.0)
		_score_labels.append(s)
		add_child(_column([s], true))
		add_child(_column([_label("PLAYER 1", NAME_FONT, 32, RED, 0)], true))
	else:
		for i in 4:
			var s := _label("0", SCORE_FONT, 28, Color.BLACK, 2.8, 4.0)
			s.custom_minimum_size.y = 40
			s.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			var n := _label("PLAYER %d" % (i + 1), NAME_FONT, 32, RED, 0)
			var col := _column([s, n], false)
			# Only show players who have joined
			col.modulate.a = 1.0 if i < num_players or Engine.is_editor_hint() else 0.0
			_score_labels.append(s)
			add_child(col)
	refresh_scores()


func _column(children: Array, centered: bool) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", 80)
	m.add_theme_constant_override("margin_right", 80)
	m.add_theme_constant_override("margin_top", 32)
	m.add_theme_constant_override("margin_bottom", 32)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 24)
	v.alignment = BoxContainer.ALIGNMENT_CENTER if centered else BoxContainer.ALIGNMENT_END
	for c in children:
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(c)
	m.add_child(v)
	return m


func _label(text: String, family: String, size: int, colour: Color, spacing: float, stroke := 0.0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	var f := UiFont.new()
	f.family = family
	f.spacing = spacing
	f.stroke = stroke
	l.add_child(f)
	return l


func _fmt(n: int) -> String:
	if Engine.is_editor_hint() or n < 1000:
		return str(n)
	return MPF.util.comma_sep(n)


func _on_player_update(var_name: String, _value) -> void:
	if var_name == "score":
		refresh_scores()


func _on_turn_started(_payload = null) -> void:
	await get_tree().process_frame
	refresh_scores()
