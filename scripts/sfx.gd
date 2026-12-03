extends Node
# اتولود Sfx — پخش افکت‌های صوتی با استخر پخش‌کننده

const SOUNDS := {
        "shoot": preload("res://assets/sfx/shoot.wav"),
        "smg": preload("res://assets/sfx/smg.wav"),
        "shotgun": preload("res://assets/sfx/shotgun.wav"),
        "swing": preload("res://assets/sfx/swing.wav"),
        "hit": preload("res://assets/sfx/hit.wav"),
        "die": preload("res://assets/sfx/die.wav"),
        "hurt": preload("res://assets/sfx/hurt.wav"),
        "pickup": preload("res://assets/sfx/pickup.wav"),
        "levelup": preload("res://assets/sfx/levelup.wav"),
        "buy": preload("res://assets/sfx/buy.wav"),
        "waveend": preload("res://assets/sfx/waveend.wav"),
        "roar": preload("res://assets/sfx/roar.wav"),
        "click": preload("res://assets/sfx/click.wav"),
        "shoot_pepper": preload("res://assets/sfx/shoot_pepper.wav"),
        "shoot_corn": preload("res://assets/sfx/shoot_corn.wav"),
        "arrow": preload("res://assets/sfx/arrow.wav"),
        "sword": preload("res://assets/sfx/sword.wav"),
        "thrust": preload("res://assets/sfx/thrust.wav"),
        "throw": preload("res://assets/sfx/throw.wav"),
        "explosion": preload("res://assets/sfx/explosion.wav"),
        "flame": preload("res://assets/sfx/flame.wav"),
        "boomerang": preload("res://assets/sfx/boomerang.wav"),
        "tears": preload("res://assets/sfx/tears.wav"),
        "stun": preload("res://assets/sfx/stun.wav"),
        # --- صداهای جدید ---
        "zap": preload("res://assets/sfx/zap.wav"),
        "whoosh": preload("res://assets/sfx/whoosh.wav"),
        "aura": preload("res://assets/sfx/aura.wav"),
        "spiral": preload("res://assets/sfx/spiral.wav"),
        "dash": preload("res://assets/sfx/dash.wav"),
        "slam": preload("res://assets/sfx/slam.wav"),
        "heal": preload("res://assets/sfx/heal.wav"),
        "chest": preload("res://assets/sfx/chest.wav"),
        "evolve": preload("res://assets/sfx/evolve.wav"),
        "siren": preload("res://assets/sfx/siren.wav"),
        "meteor": preload("res://assets/sfx/meteor.wav"),
        "web": preload("res://assets/sfx/web.wav"),
        "poison": preload("res://assets/sfx/poison.wav"),
        "squeak": preload("res://assets/sfx/squeak.wav"),
        "clang": preload("res://assets/sfx/clang.wav"),
        "buzz": preload("res://assets/sfx/buzz.wav"),
        "stomp": preload("res://assets/sfx/stomp.wav"),
        "crit": preload("res://assets/sfx/crit.wav"),
        "gold": preload("res://assets/sfx/gold.wav"),
        "horn": preload("res://assets/sfx/horn.wav"),
        "dirge": preload("res://assets/sfx/dirge.wav"),
        "ready": preload("res://assets/sfx/ready.wav"),
}

var _players: Array = []
var _idx := 0

func _ready() -> void:
        for i in 14:
                var p := AudioStreamPlayer.new()
                p.bus = "Master"
                add_child(p)
                _players.append(p)

func play(name: String, vol_db := 0.0, pitch_jitter := 0.08) -> void:
        if not SOUNDS.has(name):
                return
        var p: AudioStreamPlayer = _players[_idx]
        _idx = (_idx + 1) % _players.size()
        p.stream = SOUNDS[name]
        p.volume_db = vol_db
        p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
        p.play()
