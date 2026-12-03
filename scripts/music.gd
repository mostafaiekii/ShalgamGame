extends Node
# ─────────────────────────────────────────────────────────────
#  اتولود Music — موسیقی پس‌زمینه با کراس‌فید
#  menu / battle / boss / victory / gameover
#  لوپ را در زمان اجرا فعال می‌کند (بدون وابستگی به تنظیمات ایمپورت)
# ─────────────────────────────────────────────────────────────

const TRACKS := {
        "menu": preload("res://assets/music/music_menu.ogg"),
        "battle": preload("res://assets/music/music_battle.ogg"),
        "boss": preload("res://assets/music/music_boss.ogg"),
        "victory": preload("res://assets/music/music_victory.ogg"),
        "gameover": preload("res://assets/music/music_gameover.ogg"),
}

const LOOPING := {"menu": true, "battle": true, "boss": true, "victory": false, "gameover": false}

var current := ""
var volume := 0.7

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _active_is_a := true
var _tweens: Array = []

func _ready() -> void:
        process_mode = Node.PROCESS_MODE_ALWAYS
        _a = AudioStreamPlayer.new()
        _b = AudioStreamPlayer.new()
        for p in [_a, _b]:
                p.bus = "Master"
                add_child(p)

func play_music(name: String, fade := 1.2, vol_db := 0.0) -> void:
        if not TRACKS.has(name):
                return
        if current == name:
                return
        current = name
        var stream: AudioStream = TRACKS[name]
        # فعال‌سازی لوپ در زمان اجرا
        if stream is AudioStreamOggVorbis:
                stream.loop = bool(LOOPING.get(name, true))
        var incoming := _b if _active_is_a else _a
        var outgoing := _a if _active_is_a else _b
        _active_is_a = not _active_is_a
        incoming.stream = stream
        incoming.volume_db = -32.0
        incoming.play()
        # کراس‌فید
        for tw in _tweens:
                if tw != null and tw.is_valid():
                        tw.kill()
        _tweens.clear()
        var tw_in := create_tween()
        tw_in.tween_property(incoming, "volume_db", vol_db, fade)
        _tweens.append(tw_in)
        if outgoing.playing:
                var tw_out := create_tween()
                tw_out.tween_property(outgoing, "volume_db", -38.0, fade)
                tw_out.tween_callback(outgoing.stop)
                _tweens.append(tw_out)

func stop_music(fade := 0.8) -> void:
        current = ""
        for p in [_a, _b]:
                if p.playing:
                        var tw := create_tween()
                        tw.tween_property(p, "volume_db", -38.0, fade)
                        tw.tween_callback(p.stop)
                        _tweens.append(tw)

func set_volume(v: float) -> void:
        volume = clampf(v, 0.0, 1.0)
        var target_db := linear_to_db(maxf(0.0001, volume))
        for p in [_a, _b]:
                if p.playing and volume > 0.01:
                        p.volume_db = target_db
