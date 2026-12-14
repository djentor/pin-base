extends Control
## Full-screen background video that switches clips on MPF events.
## Clips live in res://videos/<name>.ogv (Godot only plays Ogg Theora).
## If a clip is missing, the still image underneath (if any) stays visible.
##
## Main screen flow (events posted by modes/ss_georgie/config/ss_georgie.yaml):
##   slide token bg_video    -> that clip   (ss_georgie sends bg_video: boat_start with its
##                                           main-slide update; loops until the first hit)
##   georgie_started         -> hi_georgie  (first playfield hit, not the boat target)
##   georgie_ended           -> pw_teeth    (after 1:28, only if Hi Georgie is still on)
##   ball_will_end (drain)   -> pw_teeth if Hi Georgie is playing; otherwise a random
##                              drain_*.ogv clip, full screen, once (a playing pw_teeth
##                              is left to finish)
##   pw_teeth                -> full screen over all text and the score bar, plays once,
##                              then posts pw_teeth_done to MPF and the still image shows
## Drain clips: any videos/drain_<name>.ogv is picked up automatically. For mode-specific
## drain clips later, add {clip playing now: drain clip} entries under from_clips[drain_event].

const VIDEO_DIR := "res://videos"

signal clip_finished(clip: String)
## Emitted whenever the playing clip changes; clip is "" when no video is playing.
## The music player uses it to duck the music under videos.
signal clip_changed(clip: String)

## Clip to start with when this node appears (e.g. "trailer" in attract). Empty = none.
@export var start_clip := ""
## Clips that loop until something else replaces them. Others play once, then go to
## after_clips (or hide the video if there's no entry).
@export var looping: PackedStringArray = ["trailer", "boat_start"]
## MPF event -> clip name (always switches).
@export var event_clips: Dictionary = {
	"georgie_started": "hi_georgie",
}
## MPF event -> {clip playing now: clip to switch to}. "" = stop. Ignored if another clip is on.
@export var from_clips: Dictionary = {
	"georgie_ended": {"hi_georgie": "pw_teeth"},
	"ball_will_end": {"hi_georgie": "pw_teeth"},
	# Sewer shot made during the hurry-up: SS Georgie won, no PW Teeth.
	"sewer_shot_made": {"hi_georgie": ""},
}
## MPF event for a ball drain. from_clips[drain_event] is checked first; if the playing
## clip has no entry, a random drain clip plays. Empty = no drain clips (e.g. attract).
@export var drain_event := "ball_will_end"
## Clips named <drain_prefix><anything>.ogv are the random drain clips (full screen, once).
@export var drain_prefix := "drain_"
## Clips a drain never interrupts.
@export var drain_keep: PackedStringArray = ["pw_teeth"]
## Clip that just finished -> next clip. Missing = hide the video (still image shows).
@export var after_clips: Dictionary = {"hi_georgie": "pw_teeth"}
## Clips that cover the whole screen (above text, widgets and the score bar).
@export var fullscreen_clips: PackedStringArray = ["pw_teeth"]
## Zoom for the in-UI player, centred (cropped to this control). E.g. 1.34 crops the
## trailer's baked-in letterbox bars so it fills the screen top to bottom.
@export var zoom := 1.0
## Clip -> MPF event posted when it finishes.
@export var finish_events: Dictionary = {"pw_teeth": "pw_teeth_done"}

var current := ""
var _player: VideoStreamPlayer      # behind the UI, inside this control
var _full: VideoStreamPlayer        # full screen, on its own top canvas layer
var _full_layer: CanvasLayer
var _active: VideoStreamPlayer
var _handlers: Dictionary = {}
var _drain_clips: PackedStringArray = []
var _last_drain := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player = VideoStreamPlayer.new()
	_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_player.expand = true
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player.finished.connect(_on_finished)
	add_child(_player)
	if zoom != 1.0:
		clip_contents = true
		_player.scale = Vector2.ONE * zoom
		_player.resized.connect(func(): _player.pivot_offset = _player.size / 2.0)
		_player.pivot_offset = _player.size / 2.0
	_full_layer = CanvasLayer.new()
	_full_layer.layer = 100
	_full_layer.visible = false
	add_child(_full_layer)
	_full = VideoStreamPlayer.new()
	_full.size = Vector2(1920, 1080)
	_full.expand = true
	_full.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_full.finished.connect(_on_finished)
	_full_layer.add_child(_full)
	visible = false
	if Engine.is_editor_hint():
		return
	for ev in event_clips:
		var clip: String = event_clips[ev]
		_handlers[ev] = func(_p = null): play(clip)
		MPF.server.add_event_handler(ev, _handlers[ev])
	if drain_event != "":
		_drain_clips = _find_drain_clips()
		_handlers[drain_event] = func(_p = null): _on_drain()
		MPF.server.add_event_handler(drain_event, _handlers[drain_event])
	for ev in from_clips:
		if ev == drain_event:
			continue    # handled by _on_drain
		var map: Dictionary = from_clips[ev]
		_handlers[ev] = func(_p = null) -> void:
			if map.has(current):
				_go(map[current])
		MPF.server.add_event_handler(ev, _handlers[ev])
	# slide_player tokens: bg_video: <clip> (or "" to stop)
	var slide = MPF.util.find_parent_slide_or_widget(self)
	if slide:
		slide.register_updater(self)
	if start_clip != "":
		play(start_clip)


## Called by the parent slide on slide_player "update" actions.
func update(settings: Dictionary, kwargs: Dictionary = {}) -> void:
	var clip = kwargs.get("bg_video", settings.get("tokens", {}).get("bg_video"))
	if clip != null:
		_go(str(clip).strip_edges())


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		return
	var slide = MPF.util.find_parent_slide_or_widget(self)
	if slide:
		slide.remove_updater(self)
	for ev in _handlers:
		MPF.server.remove_event_handler(ev, _handlers[ev])


## Play a clip by name. Returns false (and hides the video) if the file is missing.
func play(clip: String) -> bool:
	var path := VIDEO_DIR.path_join(clip + ".ogv")
	if not ResourceLoader.exists(path) and not FileAccess.file_exists(path):
		push_warning("Background video missing: %s" % path)
		stop()
		return false
	var stream := VideoStreamTheora.new()
	stream.file = path
	_halt()
	current = clip
	_active = _full if (clip in fullscreen_clips or _is_drain_clip(clip)) else _player
	_active.stream = stream
	_active.loop = clip in looping
	_active.play()
	print("Background video: %s%s" % [clip, " (full screen)" if _active == _full else ""])
	visible = _active == _player
	_full_layer.visible = _active == _full
	clip_changed.emit(clip)
	return true


func _go(clip: String) -> void:
	if clip == "":
		stop()
	else:
		play(clip)


func _halt() -> void:
	for p in [_player, _full]:
		p.stop()
	visible = false
	_full_layer.visible = false


## Hide the video so the still image underneath shows.
func stop() -> void:
	var was := current
	current = ""
	_halt()
	if was != "":
		clip_changed.emit("")


## Ball drained: the mode-specific clip from from_clips[drain_event] if there is one for
## what's playing now, otherwise a random drain clip. Also called by the preview (D key).
func _on_drain() -> void:
	if current in drain_keep:
		return
	var map: Dictionary = from_clips.get(drain_event, {})
	if map.has(current):
		_go(map[current])
		return
	var clip := random_drain_clip()
	if clip != "":
		play(clip)


## A random drain clip, not the same one twice in a row (when there's more than one).
func random_drain_clip() -> String:
	if _drain_clips.is_empty():
		return ""
	var pick := _last_drain
	while pick == _last_drain:
		pick = _drain_clips[randi() % _drain_clips.size()]
		if _drain_clips.size() == 1:
			break
	_last_drain = pick
	return pick


func _is_drain_clip(clip: String) -> bool:
	return drain_prefix != "" and clip.begins_with(drain_prefix)


## Clip names in VIDEO_DIR that start with drain_prefix (works in the editor and exports).
func _find_drain_clips() -> PackedStringArray:
	var found: PackedStringArray = []
	if drain_prefix == "":
		return found
	for file_name in DirAccess.get_files_at(VIDEO_DIR):
		var f: String = file_name.trim_suffix(".import").trim_suffix(".remap")
		if f.get_extension() == "ogv" and f.begins_with(drain_prefix):
			var clip := f.get_basename()
			if clip not in found:
				found.append(clip)
	if found.is_empty():
		push_warning("No %s*.ogv drain clips in %s" % [drain_prefix, VIDEO_DIR])
	return found


func _on_finished() -> void:
	var done := current
	if after_clips.has(done):
		play(after_clips[done])
	else:
		stop()
	if not Engine.is_editor_hint():
		if finish_events.has(done):
			MPF.server.send_event(finish_events[done])
		elif _is_drain_clip(done):
			# modes/game_over waits for this on the last ball before GAME OVER.
			MPF.server.send_event("drain_clip_done")
	clip_finished.emit(done)
