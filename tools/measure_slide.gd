extends Node
## Measures the real drawn height of every text element on a slide and the gaps between
## them (drippy fonts, strokes and scaling draw well outside their Label boxes).
## Each top-level element is rendered alone on black in an off-screen 1920x1080 viewport;
## its top/bottom are the first/last rows with drawn pixels.
## Spacing rule (README "Screen layout"): >= 8 px between lines of text, 16-24 px between
## sections.
##
## Run: Godot --path . res://tools/measure_slide.tscn -- <res://slides/x.tscn> [out.png or -] [typed letters]
## Prints one line per element, top to bottom, with the gap to the next one.

const MIN_GAP := 8
const SKIP := ["Black", "Background", "Trailer"]


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var slide_path: String = args[0]
	var out: String = args[1] if args.size() > 1 and args[1] != "-" else ""   # "-" = no screenshot
	MPF.game.players = [{"score": 1234567, "number": 1}, {"score": 98765, "number": 2},
		{"score": 4321, "number": 3}, {"score": 55555, "number": 4}]
	MPF.game.num_players = 4
	MPF.game.player = MPF.game.players[0]
	MPF.game.machine_vars["credits_string"] = "FREE PLAY"
	for i in 5:
		MPF.game.machine_vars["score%d_name" % (i + 1)] = "PEN"
		MPF.game.machine_vars["score%d_value" % (i + 1)] = 50000000
	var vp := SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = true   # anything drawn (text, strokes) is opaque; the rest is clear
	add_child(vp)
	var s = load(slide_path).instantiate()
	vp.add_child(s)
	await get_tree().process_frame
	for n in SKIP:
		if s.has_node(n):
			s.get_node(n).visible = false
	# Sample event args / tokens for every screen (initials entry, callout...). Override
	# with JSON in env vars MEASURE_TOKENS / MEASURE_ARGS, e.g. MEASURE_TOKENS={"title":"HIT SEWER","subtitle":""}
	var tokens = JSON.parse_string(OS.get_environment("MEASURE_TOKENS")) if OS.has_environment("MEASURE_TOKENS") else null
	var kw = JSON.parse_string(OS.get_environment("MEASURE_ARGS")) if OS.has_environment("MEASURE_ARGS") else null
	if tokens == null:
		tokens = {"title": "HIT SEWER", "subtitle": ""}
	if kw == null:
		kw = {"player_num": 2, "value": 1234567, "award": "1", "ticks_remaining": 10}
	s.action_update({"tokens": tokens}, kw)
	MPF.game.player_added.emit(4)
	if args.size() > 2 and s.has_node("Entry/Letters"):
		var input = s.get_node("Entry/Letters")
		for ch in args[2]:
			while input.get_child(input.selected_index).text != ch:
				MPF.server.text_input.emit({"action": "right"})
			MPF.server.text_input.emit({"action": "select"})
	await get_tree().create_timer(1.6).timeout   # let pop-ins settle
	if out != "":
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(out)

	var items: Array = []
	var nodes: Array = []
	for c in s.get_children():
		if c is CanvasItem and c.visible and c.name not in SKIP:
			nodes.append(c)
	for n in nodes:
		for other in nodes:
			other.visible = other == n
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var r := _bounds(vp.get_texture().get_image())
		if r.size.x > 0:
			items.append({"name": n.name, "top": r.position.y, "bottom": r.end.y - 1,
				"left": r.position.x, "right": r.end.x - 1})
	items.sort_custom(func(a, b): return a.top < b.top)
	var ok := true
	for i in items.size():
		var it: Dictionary = items[i]
		var line := "%-12s %4d-%4d (%3d px)" % [it.name, it.top, it.bottom, it.bottom - it.top + 1]
		if i + 1 < items.size():
			var nxt: Dictionary = items[i + 1]
			var gap: int = nxt.top - it.bottom - 1
			# Side by side (no horizontal overlap) is fine, e.g. PRESS START / FREE PLAY.
			var side_by_side: bool = nxt.left > it.right or nxt.right < it.left
			if side_by_side:
				line += "   (side by side with %s)" % nxt.name
			else:
				line += "   gap %4d px%s" % [gap, "" if gap >= MIN_GAP else "   <-- too tight"]
				ok = ok and gap >= MIN_GAP
		print(line)
	print("OK" if ok else "Some gaps are under %d px" % MIN_GAP)
	get_tree().quit()


## Bounding box of all drawn pixels, or an empty Rect2i.
func _bounds(img: Image) -> Rect2i:
	var top := -1
	var bottom := -1
	var left := img.get_width()
	var right := -1
	for y in img.get_height():
		for x in range(0, img.get_width(), 3):
			if img.get_pixel(x, y).a > 0.25:
				if top < 0:
					top = y
				bottom = y
				left = mini(left, x)
				right = maxi(right, x)
	if top < 0:
		return Rect2i()
	return Rect2i(left, top, right - left + 1, bottom - top + 1)
