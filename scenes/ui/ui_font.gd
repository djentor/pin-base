extends Node
## Applies one of the game's display fonts (and letter spacing) to its parent Control.
## Add as a child of a Label. Fonts are looked up by family name:
##   1. any .ttf/.otf in res://fonts/ whose family name matches
##   2. a font installed in Windows with that name
##   3. the fallback system fonts below (so the screen still works without them)

## Family name as used in the Figma file, e.g. "Shadow of the deads Over", "it font", "Help Me".
@export var family: String = "Shadow of the deads Over"
## Letter spacing in pixels (Figma "tracking").
@export var spacing: float = 0.0
@export var fallbacks: PackedStringArray = ["Chiller", "Impact"]
## Text stroke width in pixels, as Figma's "outside" stroke weight (0 = none).
@export var stroke: float = 0.0
@export var stroke_color: Color = Color.WHITE

const FONT_DIR := "res://fonts"
static var _bundled: Dictionary = {}   # normalized family name -> FontFile
static var _scanned := false


func _ready() -> void:
	var target := get_parent() as Control
	if target == null:
		return
	var variation := FontVariation.new()
	variation.base_font = get_font(family, fallbacks)
	variation.spacing_glyph = int(round(spacing))
	target.add_theme_font_override("font", variation)
	if stroke > 0.0:
		# Godot outline_size is ~4-5x the visible outward width; scaled to match Figma's outside stroke.
		target.add_theme_constant_override("outline_size", int(round(stroke * 5.0)))
		target.add_theme_color_override("font_outline_color", stroke_color)


static func get_font(name: String, fallback_names: PackedStringArray = []) -> Font:
	_scan()
	var key := _norm(name)
	if _bundled.has(key):
		return _bundled[key]
	for k in _bundled:   # loose match, e.g. "Help Me Regular" vs "Help Me"
		if k.begins_with(key) or key.begins_with(k):
			return _bundled[k]
	var sys := SystemFont.new()
	var names := PackedStringArray([name])
	names.append_array(fallback_names)
	sys.font_names = names
	return sys


static func _scan() -> void:
	if _scanned:
		return
	_scanned = true
	var dir := DirAccess.open(FONT_DIR)
	if dir == null:
		return
	for f in dir.get_files():
		f = f.trim_suffix(".import").trim_suffix(".remap")
		var ext := f.get_extension().to_lower()
		if ext not in ["ttf", "otf", "woff", "woff2"]:
			continue
		var font := load(FONT_DIR.path_join(f)) as FontFile
		if font == null:
			continue
		for label in [font.get_font_name(), f.get_basename()]:
			if label != "":
				_bundled[_norm(label)] = font


static func _norm(s: String) -> String:
	return s.to_lower().replace(" ", "").replace("-", "").replace("_", "")
