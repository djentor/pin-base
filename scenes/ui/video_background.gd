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
##   ball_will_end           -> pw_teeth    (if Hi Georgie is playing; boat_start just stops)
##   pw_teeth                -> full screen over all text and the score bar, plays once,
##                              then posts pw_teeth_done to MPF and the still image shows

const VIDEO_DIR := "res://videos"

signal clip_finished(clip: String)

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
	"ball_will_end": {"hi_georgie": "pw_teeth", "boat_start": ""},
}
## Clip that just finished -> next clip. Missing = hide the video (still image shows).
@export var after_clips: Dictionary = {"hi_georgie": "pw_teeth"}
## Clips that cover the whole screen (above text, widgets and the score bar).
@export var fullscreen_clips: PackedStringArray = ["pw_teeth"]
## Clip -> MPF event posted when it finishes.
@export var finish_events: Dictionary = {"pw_teeth": "pw_teeth_done"}

var current := ""
var _player: VideoStreamPlayer      # behind the UI, inside this control
var _full: VideoStreamPlayer        # full screen, on its own top canvas layer
var _full_layer: CanvasLayer
var _active: VideoStreamPlayer
var _handlers: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player = VideoStreamPlayer.new()
	_player.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_player.expand = true
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player.finished.connect(_on_finished)
	add_child(_player)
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
	for ev in from_clips:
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
	_active = _full if clip in fullscreen_clips else _player
	_active.stream = stream
	_active.loop = clip in looping
	_active.play()
	print("Background video: %s%s" % [clip, " (full screen)" if _active == _full else ""])
	visible = _active == _player
	_full_layer.visible = _active == _full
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
	current = ""
	_halt()


## Ball drained (used by the preview; MPF uses the ball_will_end entry in from_clips).
func _on_drain() -> void:
	var map: Dictionary = from_clips.get("ball_will_end", {})
	if map.has(current):
		_go(map[current])


func _on_finished() -> void:
	var done := current
	if after_clips.has(done):
		play(after_clips[done])
	else:
		stop()
	if finish_events.has(done) and not Engine.is_editor_hint():
		MPF.server.send_event(finish_events[done])
	clip_finished.emit(done)
