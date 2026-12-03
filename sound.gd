extends Node
## Music and sound effects.
##
## PLACEHOLDER AUDIO: background music and some effects are streamed at runtime from the
## player's own Ragnarok Online client folder (Settings > Audio > Sound folder). Nothing
## from that folder is copied into this project; replace with original audio before
## any distribution. Events without a matching client file use small original sounds
## synthesized below.

const CANDIDATE_DIRS := [
	"~/Documents/Games/Ragnarok Offline/Ragnarok-Portable/Ragnarok/Game (Client)",
	"~/Library/Application Support/Ragnarok Offline/state/assets",
]
## Our map id -> client map name (looked up in data/mp3nametable.txt).
const MAP_RSW := {"prontera": "prontera.rsw", "prt_fild08": "prt_fild08.rsw"}
const TITLE_TRACK := "01.mp3"
## Effect event -> client wav (relative to the client folder), used when present.
const CLIENT_WAV := {
	"blessing": "data/wav/effect/ef_blessing.wav", "incagi": "data/wav/effect/ef_incagility.wav",
	"angelus": "data/wav/effect/ef_angelus.wav", "magnificat": "data/wav/effect/priest_magnificat.wav",
	"gloria": "data/wav/effect/priest_gloria.wav", "kyrie": "data/wav/effect/priest_kyrie_eleison_a.wav",
	"impositio": "data/wav/effect/priest_impositio.wav", "overthrust": "data/wav/effect/black_overthrust.wav",
	"resurrection": "data/wav/effect/priest_resurrection.wav", "suffragium": "data/wav/effect/priest_suffragium.wav",
	"heal": "data/wav/_heal_effect.wav", "warp": "data/wav/effect/ef_portal.wav",
}
const BUFF_EVENTS := {"SC_BLESSING": "blessing", "SC_INCREASEAGI": "incagi", "SC_ANGELUS": "angelus",
	"SC_MAGNIFICAT": "magnificat", "SC_GLORIA": "gloria", "SC_KYRIE": "kyrie", "SC_IMPOSITIO": "impositio",
	"SC_OVERTHRUST": "overthrust", "SC_ADRENALINE": "overthrust"}

## Imported client audio (tools/ro_import/stage_ro_data.py): ro_data/audio = data/wav,
## ro_data/bgm = BGM. Looked at first; the client folder stays the fallback.
const RO_AUDIO := "res://ro_data/audio"
const RO_BGM := "res://ro_data/bgm"
const JOB_TEST_TRACK := "02.mp3"     ## the Knight's, Priest's, Wizard's, Hunter's, Sage's and Crusader's test halls
## more game events -> original sounds (paths relative to data/wav)
const RO_EVENT_WAV := {
	"hit": "data/wav/_hit_fist1.wav", "crit": "data/wav/effect/ef_hit5.wav", "crit_body": "data/wav/effect/ef_hit4.wav", "pickup": "data/wav/effect/ef_readyportal.wav",
	"levelup": "data/wav/effect/st_job_level_up.wav", "ui_click": "data/wav/버튼소리.wav",
	"hit_dagger": "data/wav/_hit_dagger.wav", "hit_sword": "data/wav/_hit_sword.wav", "hit_mace": "data/wav/_hit_mace.wav",
	"hit_axe": "data/wav/_hit_axe.wav", "hit_spear": "data/wav/_hit_spear.wav", "hit_rod": "data/wav/_hit_rod.wav",
	"hit_arrow": "data/wav/_hit_arrow.wav", "attack_novice": "data/wav/_novice_attack.wav", "hurt_novice": "data/wav/_novice_hit.wav",
}

var client_dir := ""
var _all_dirs: Array = []   ## every client folder found (music and loose sounds may live apart)
var _bgm_table: Dictionary = {}
var _cache: Dictionary = {}
var _bgm_a: AudioStreamPlayer
var _bgm_b: AudioStreamPlayer
var _bgm_current := ""
var _sfx_pool: Array[AudioStreamPlayer] = []
var _fanfares: Array[AudioStreamPlayer] = []     ## banner sounds (MVP, level up): never taken by combat sounds
var _fanfare_i := 0
var _sfx_i := 0


func _ready() -> void:
	_bgm_a = _player("BGM")
	_bgm_b = _player("BGM")
	for i in 12:
		_sfx_pool.append(_player("SFX"))
	for i in 2:
		_fanfares.append(_player("SFX"))
	refresh_folder()
	Settings.changed.connect(func(k): if k == "sound_folder": refresh_folder())
	get_tree().node_added.connect(_on_node_added)


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


# ------------------------------------------------------------------ client folder

func refresh_folder() -> void:
	client_dir = ""
	var wanted := String(Settings.get_value("sound_folder"))
	var dirs := [wanted] if wanted != "" else CANDIDATE_DIRS
	for d in dirs:
		var p := String(d).replace("~", OS.get_environment("HOME"))
		if DirAccess.dir_exists_absolute(p.path_join("BGM")) or DirAccess.dir_exists_absolute(p.path_join("data/wav")):
			client_dir = p
			break
	_all_dirs.clear()
	if client_dir != "":
		_all_dirs.append(client_dir)
	for d in CANDIDATE_DIRS:
		var p := String(d).replace("~", OS.get_environment("HOME"))
		if not _all_dirs.has(p) and DirAccess.dir_exists_absolute(p):
			_all_dirs.append(p)
	_bgm_table.clear()
	_cache.clear()
	for d in [client_dir] + CANDIDATE_DIRS.map(func(x): return String(x).replace("~", OS.get_environment("HOME"))):
		var t := String(d).path_join("data/mp3nametable.txt")
		if d != "" and FileAccess.file_exists(t):
			for line in FileAccess.get_file_as_bytes(t).get_string_from_ascii().split("\n"):
				line = line.strip_edges()
				if line.begins_with("//") or not line.contains("#"):
					continue
				var parts := line.split("#")
				if parts.size() >= 2 and not _bgm_table.has(parts[0]):
					_bgm_table[parts[0].to_lower()] = parts[1].replace("\\\\", "/").replace("\\", "/").get_file()
			break


func status_text() -> String:
	if client_dir == "":
		return "No client folder found — using built-in sounds only (no music)."
	var tracks := DirAccess.get_files_at(client_dir.path_join("BGM")).size() if DirAccess.dir_exists_absolute(client_dir.path_join("BGM")) else 0
	var wavs := 0
	for e in CLIENT_WAV.values():
		if _find_client_file(e) != "":
			wavs += 1
	return "Using %s — %d music tracks, %d effect sounds (others are built-in)." % [client_dir, tracks, wavs]


# ------------------------------------------------------------------ music

## Maps that play the title theme (owner 2026-10-26: "ragnarok online's main theme shall play
## whenever on login screen / character selection / cosmopolis").
const TITLE_MAPS := ["cosmopolis"]


func play_map_music(map_id: String) -> void:
	if map_id in TITLE_MAPS:
		play_music(TITLE_TRACK)
		return
	var track: String = _bgm_table.get(MAP_RSW.get(map_id, map_id + ".rsw"), "")
	if track == "":
		# the importer records each map's track from the client's own tables
		track = String(WorldMap.index().get(map_id, {}).get("bgm", ""))
	if track == "" and map_id.begins_with("job_"):
		# a job change's test map the client gives no music (the Swordman course: owner 2026-11-30, "play some music
		# inside job change maps"): the track most of RO's test halls play
		track = JOB_TEST_TRACK
	play_music(track)


func play_title_music() -> void:
	play_music(TITLE_TRACK)


func play_music(track: String) -> void:
	if track == _bgm_current:
		return
	_bgm_current = track
	var stream: AudioStream = null
	if track != "":
		var path := _find_bgm(track)
		if path != "":
			stream = _load_mp3(path)
	var old := _bgm_a if _bgm_a.playing else _bgm_b
	var new := _bgm_b if old == _bgm_a else _bgm_a
	var tw := create_tween()
	tw.set_parallel(true)
	if old.playing:
		tw.tween_property(old, "volume_db", -40.0, 1.2)
	if stream:
		new.stream = stream
		new.volume_db = -40.0
		new.play()
		tw.tween_property(new, "volume_db", 0.0, 1.2)
	tw.chain().tween_callback(func(): if old != new: old.stop())


func _find_bgm(track: String) -> String:
	var ro := ProjectSettings.globalize_path(RO_BGM).path_join(track.to_lower())
	if FileAccess.file_exists(ro):
		return ro
	for folder in ["BGM", "bgm"]:
		var p := client_dir.path_join(folder).path_join(track)
		if FileAccess.file_exists(p):
			return p
	return ""


func _load_mp3(path: String) -> AudioStream:
	var s := AudioStreamMP3.new()
	s.data = FileAccess.get_file_as_bytes(path)
	s.loop = true
	return s


# ------------------------------------------------------------------ effects

func play(event: String, pitch_jitter := 0.06, volume_db := 0.0, pitch := 1.0) -> void:
	var stream := _stream(event)
	if stream == null:
		return
	_emit(stream, pitch_jitter, volume_db, pitch)


## A banner sound shipped with the game (res://...), on the SFX bus from players of its own: it
## plays to its end whatever made it and however busy the fight is (the MVP fanfare is 4.2 s, its
## banner 1.8 s; owner 2026-10-24: "fix the mvp balloon sound").
func play_res(path: String, volume_db := 0.0) -> bool:
	if not ResourceLoader.exists(path) or volume_db <= -999.0:
		return false
	var p := _fanfares[_fanfare_i]
	_fanfare_i = (_fanfare_i + 1) % _fanfares.size()
	p.stream = load(path)
	p.volume_db = volume_db
	p.pitch_scale = 1.0
	p.play()
	return true


## A client wav by its data/wav path ("effect/ef_firehit.wav"; skill and monster sounds). False when
## the client doesn't have it.
func play_wav(rel: String, pitch_jitter := 0.03, volume_db := 0.0, pitch := 1.0) -> bool:
	if not _rel_paths.has(rel):
		_rel_paths[rel] = _find_client_file("data/wav/" + rel)
	var path: String = _rel_paths[rel]
	if path == "":
		return false
	var stream := _file_stream(path)
	if stream == null:
		return false
	_emit(stream, pitch_jitter, volume_db, pitch)
	return true


## A sound at a world spot: quieter the farther it is from the player; -1000 (not played) out of
## earshot (28 m) or off screen (owner 2026-11-09: "player hear bots or other players sounds only
## when on screen. if actions are happening off screen player can't hear them"); the player's own
## spot (and anything within arm's reach of it) is always heard.
func volume_at(at: Vector3) -> float:
	var p: Node3D = Game.main.player if Game.main else null
	if p == null or not is_instance_valid(p) or at == Vector3.INF:
		return 0.0
	var d := p.global_position.distance_to(at)
	if d > 28.0 or (d > 2.5 and not on_screen(at)):
		return -1000.0
	return -d * 0.45


## Whether a world spot (a character's feet) is in the picture: its feet or its head inside the
## camera's view, with a little margin round the edges.
func on_screen(at: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return true
	var rect := get_viewport().get_visible_rect()
	rect = rect.grow(rect.size.y * 0.08)
	for q in [at, at + Vector3(0, 1.2, 0)]:
		if not cam.is_position_behind(q) and rect.has_point(cam.unproject_position(q)):
			return true
	return false


var _rel_paths := {}
var _by_path := {}
var _last_play := {}


func _file_stream(path: String) -> AudioStream:
	if not _by_path.has(path):
		_by_path[path] = AudioStreamWAV.load_from_file(path)
	return _by_path[path]


## One sound into the pool. The same file twice within 90 ms is one sound (a skill's own sound and
## its buff's, or two hits landing together).
func _emit(stream: AudioStream, pitch_jitter: float, volume_db: float, pitch: float) -> void:
	if volume_db <= -999.0:          # out of earshot / off screen (volume_at)
		return
	var now := Time.get_ticks_msec()
	var id := stream.get_instance_id()
	if now - int(_last_play.get(id, -100000)) < 90:
		return
	_last_play[id] = now
	var p := _sfx_pool[_sfx_i]
	_sfx_i = (_sfx_i + 1) % _sfx_pool.size()
	p.stream = stream
	p.pitch_scale = pitch + randf_range(-pitch_jitter, pitch_jitter)
	p.volume_db = volume_db
	p.play()


## Positional ambience (imported map sound markers: birds, bells, brooks...).
func ambient(parent: Node3D, file: String, at: Vector3, range_m: float, volume: float, cycle: float) -> void:
	var path := _find_client_file("data/wav/" + file)
	if path == "":
		return
	var s := AudioStreamWAV.load_from_file(path)
	if s == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = "SFX"
	p.position = at
	p.max_distance = maxf(range_m, 6.0)
	p.unit_size = maxf(range_m * 0.25, 2.0)
	p.volume_db = linear_to_db(clampf(volume, 0.05, 1.0)) - 4.0
	parent.add_child(p)
	if cycle <= 0.0:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = int(s.data.size() / (2 * (2 if s.stereo else 1)))
		p.play()
	else:
		var t := Timer.new()
		t.wait_time = maxf(cycle, 1.0)
		t.autostart = true
		t.timeout.connect(func(): if not p.playing: p.play())
		p.add_child(t)
		p.play.call_deferred(randf() * 0.5)


func play_buff(sc: String) -> void:
	if BUFF_EVENTS.has(sc):
		play(BUFF_EVENTS[sc], 0.0)
	else:
		play("buff", 0.02)


func _stream(event: String) -> AudioStream:
	if _cache.has(event):
		return _cache[event]
	var s: AudioStream = null
	var rel: String = CLIENT_WAV.get(event, RO_EVENT_WAV.get(event, ""))
	var path := _find_client_file(rel) if rel != "" else ""
	if path == "" and event == "ui_click":
		path = _client_button_sound()
	if path != "":
		s = _file_stream(path)
	if s == null:
		s = _synth(event)
	_cache[event] = s
	return s


func _find_client_file(rel: String) -> String:
	if rel.begins_with("data/wav/"):
		var ro := ProjectSettings.globalize_path(RO_AUDIO).path_join(rel.substr(9).to_lower())
		if FileAccess.file_exists(ro):
			return ro
	for d in _all_dirs:
		var p := String(d).path_join(rel)
		if FileAccess.file_exists(p):
			return p
	return ""


## The client ships its UI click sound under a Korean (CP949) file name in data/wav.
func _client_button_sound() -> String:
	for root in _all_dirs:
		var d := String(root).path_join("data/wav")
		if not DirAccess.dir_exists_absolute(d):
			continue
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".wav") and f.to_utf8_buffer().size() != f.length():
				return d.path_join(f)
	return ""


func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta("silent"):
		node.pressed.connect(func(): play("ui_click", 0.0, -6.0))


# ------------------------------------------------------------------ original synthesized sounds

const RATE := 22050


func _synth(event: String) -> AudioStreamWAV:
	match event:
		"hit": return _make(0.12, func(t): return _noise() * _env(t, 0.12, 0.002) * 0.55 + sin(TAU * 90.0 * t) * _env(t, 0.12, 0.004) * 0.7)
		"crit": return _make(0.2, func(t): return _noise() * _env(t, 0.2, 0.002) * 0.4 + sin(TAU * (520.0 - 900.0 * t) * t) * _env(t, 0.2, 0.004) * 0.6)
		"miss": return _make(0.18, func(t): return _noise() * sin(PI * t / 0.18) * 0.25)
		"pickup": return _make(0.22, func(t): return sin(TAU * (880.0 if t < 0.09 else 1320.0) * t) * _env(t, 0.22, 0.004) * 0.45)
		"coin": return _make(0.3, func(t): return (sin(TAU * 1568.0 * t) + sin(TAU * 2093.0 * t) * 0.6) * _env(t, 0.3, 0.003) * 0.3)
		"levelup": return _make(0.9, func(t):
			var notes := [523.25, 659.25, 783.99, 1046.5]
			var i := mini(int(t / 0.16), 3)
			return sin(TAU * notes[i] * t) * _env(t - i * 0.16, 0.9 - i * 0.16, 0.005) * 0.4)
		"cast": return _make(0.45, func(t): return sin(TAU * (600.0 + 500.0 * t) * t) * sin(PI * t / 0.45) * 0.22 + sin(TAU * 1200.0 * t) * 0.05 * sin(PI * t / 0.45))
		"buff": return _make(0.5, func(t): return (sin(TAU * 784.0 * t) + sin(TAU * 1175.0 * t) * 0.5) * _env(t, 0.5, 0.02) * 0.3)
		"heal": return _make(0.6, func(t): return (sin(TAU * 659.0 * t) + sin(TAU * 988.0 * t) * 0.6) * _env(t, 0.6, 0.05) * 0.3)
		"die": return _make(0.35, func(t): return sin(TAU * (420.0 - 600.0 * t) * t) * _env(t, 0.35, 0.004) * 0.45)
		"jump": return _make(0.12, func(t): return sin(TAU * (300.0 + 900.0 * t) * t) * _env(t, 0.12, 0.003) * 0.35)
		"mount": return _make(0.5, func(t): return sin(TAU * (1400.0 + 300.0 * sin(TAU * 7.0 * t)) * t) * sin(PI * t / 0.5) * 0.25)
		"warp": return _make(0.8, func(t): return sin(TAU * (200.0 + 700.0 * t) * t) * sin(PI * t / 0.8) * 0.3)
		"error": return _make(0.2, func(t): return signf(sin(TAU * 140.0 * t)) * _env(t, 0.2, 0.004) * 0.18)
		"ui_click": return _make(0.05, func(t): return sin(TAU * 1800.0 * t) * _env(t, 0.05, 0.001) * 0.3)
		"resurrection", "suffragium", "blessing", "incagi", "angelus", "magnificat", "gloria", "kyrie", "impositio", "overthrust":
			return _synth("buff")
	return _synth("ui_click")


func _make(duration: float, fn: Callable) -> AudioStreamWAV:
	var n := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := clampf(float(fn.call(float(i) / RATE)), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


func _env(t: float, length: float, attack: float) -> float:
	if t < 0.0:
		return 0.0
	if t < attack:
		return t / attack
	return maxf(0.0, 1.0 - (t - attack) / maxf(0.001, length - attack))


func _noise() -> float:
	return randf_range(-1.0, 1.0)
