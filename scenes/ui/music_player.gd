extends Node
## Gameplay music: plays Music/music_track_1, music_track_2, ... in order, then loops
## back to track 1. Lives on the main game slide, so it starts with the game and stops
## when the game ends. Add more tracks by dropping in music_track_<n>.mp3 (or .ogg/.wav);
## gaps in the numbering are fine, they play in number order.

const MUSIC_DIR := "res://Music"    # folder name is case-sensitive in exports
const PREFIX := "music_track_"
const EXTENSIONS := ["mp3", "ogg", "wav"]

## Music volume in dB (0 = full).
@export var volume_db := -6.0
## Seconds to fade in when the game starts.
@export var fade_in := 1.5
## Background video node (video_background.gd). While it plays a clip, the music ducks.
@export var video_path: NodePath = ^"../Video/BgVideo"
## How much quieter the music gets while a video plays (dB, negative).
@export var duck_db := -18.0
## Seconds to fade down to / back up from the ducked level.
@export var duck_fade := 0.4

const SILENT_DB := -40.0

var _player: AudioStreamPlayer
var _tracks: PackedStringArray = []
var _index := -1
var _ducked := false
var _vol_tween: Tween


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.bus = "Master"
	_player.volume_db = SILENT_DB if fade_in > 0.0 else volume_db
	_player.finished.connect(_next)
	add_child(_player)
	var video := get_node_or_null(video_path)
	if video and video.has_signal("clip_changed"):
		video.clip_changed.connect(_on_clip_changed)
		_ducked = str(video.get("current")) != ""
	_tracks = _find_tracks()
	if _tracks.is_empty():
		push_warning("No %s*.mp3/.ogg/.wav in %s" % [PREFIX, MUSIC_DIR])
		return
	_next()
	_fade_to_target(fade_in)


## Duck under any video; come back up when the video stops.
func _on_clip_changed(clip: String) -> void:
	var duck := clip != ""
	if duck == _ducked:
		return
	_ducked = duck
	print("Music: %s" % ("ducked under video" if duck else "back to full"))
	_fade_to_target(duck_fade)


func _fade_to_target(seconds: float) -> void:
	var target := volume_db + (duck_db if _ducked else 0.0)
	if _vol_tween and _vol_tween.is_valid():
		_vol_tween.kill()
	if seconds <= 0.0:
		_player.volume_db = target
		return
	_vol_tween = create_tween()
	_vol_tween.tween_property(_player, "volume_db", target, seconds)


func _next() -> void:
	if _tracks.is_empty():
		return
	_index = (_index + 1) % _tracks.size()
	var path := _tracks[_index]
	var stream := _load(path)
	if stream == null:
		push_warning("Couldn't load music: %s" % path)
		return
	_player.stream = stream
	_player.play()
	print("Music: %s" % path.get_file())


func _load(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is AudioStream:
			if "loop" in res:
				res.loop = false    # each track plays once; the playlist does the looping
			return res
	match path.get_extension():
		"mp3":
			return AudioStreamMP3.load_from_file(path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"wav":
			return AudioStreamWAV.load_from_file(path)
	return null


## music_track_<n>.<ext> files, sorted by n.
func _find_tracks() -> PackedStringArray:
	var by_number := {}
	for file_name in DirAccess.get_files_at(MUSIC_DIR):
		var f: String = file_name.trim_suffix(".import").trim_suffix(".remap")
		if not f.begins_with(PREFIX) or f.get_extension() not in EXTENSIONS:
			continue
		var n := f.get_basename().trim_prefix(PREFIX)
		if n.is_valid_int():
			by_number[int(n)] = MUSIC_DIR.path_join(f)
	var numbers := by_number.keys()
	numbers.sort()
	var out: PackedStringArray = []
	for n in numbers:
		out.append(by_number[n])
	return out
