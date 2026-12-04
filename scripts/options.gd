extends Node
# ─────────────────────────────────────────────────────────────
#  سیستم آپشن‌ها — تنظیمات قابل ذخیره بازی
#  سختی، صدا، لرزش صفحه، نمایش اعداد
# ─────────────────────────────────────────────────────────────

const OPTIONS_PATH := "user://shalgam_options.json"

var difficulty := 1.0   # 0.7=آسان، 1.0=عادی، 1.3=سخت
var master_volume := 1.0   # 0.0-1.0
var music_volume := 0.7   # صدای موسیقی
var screen_shake := true
var vibration := true   # ویبرهٔ واقعی گوشی هنگام ضربه خوردن
var show_damage_numbers := true
var particles_quality := 1.0   # 0.5=پایین، 1.0=عادی، 1.5=بالا

const DIFFICULTY_LABELS := {
        0.7: "آسان", 1.0: "عادی", 1.3: "سخت",
}

func difficulty_label() -> String:
        # نزدیک‌ترین کلید
        var best := 1.0
        var best_d := 999.0
        for k in DIFFICULTY_LABELS:
                var d := absf(k - difficulty)
                if d < best_d:
                        best_d = d
                        best = k
        return DIFFICULTY_LABELS[best]

func load_options() -> void:
        if not FileAccess.file_exists(OPTIONS_PATH):
                return
        var f := FileAccess.open(OPTIONS_PATH, FileAccess.READ)
        if f == null:
                return
        var text := f.get_as_text()
        f.close()
        var parsed = JSON.parse_string(text)
        if typeof(parsed) == TYPE_DICTIONARY:
                difficulty = float(parsed.get("difficulty", 1.0))
                master_volume = float(parsed.get("master_volume", 1.0))
                music_volume = float(parsed.get("music_volume", 0.7))
                screen_shake = bool(parsed.get("screen_shake", true))
                vibration = bool(parsed.get("vibration", true))
                show_damage_numbers = bool(parsed.get("show_damage_numbers", true))
                particles_quality = float(parsed.get("particles_quality", 1.0))
        apply_to_audio()
        Music.set_volume(music_volume)

func save_options() -> void:
        var f := FileAccess.open(OPTIONS_PATH, FileAccess.WRITE)
        if f == null:
                return
        var data := {
                "difficulty": difficulty,
                "master_volume": master_volume,
                "music_volume": music_volume,
                "screen_shake": screen_shake,
                "vibration": vibration,
                "show_damage_numbers": show_damage_numbers,
                "particles_quality": particles_quality,
        }
        f.store_string(JSON.stringify(data, "  "))
        f.close()

# اعمال صدا روی AudioServer
func apply_to_audio() -> void:
        var idx := AudioServer.get_bus_index("Master")
        if idx >= 0:
                AudioServer.set_bus_volume_db(idx, linear_to_db(master_volume))
                AudioServer.set_bus_mute(idx, master_volume <= 0.01)

# اعمال سختی روی Game
func apply_difficulty() -> void:
        Game.difficulty = difficulty

# ویبرهٔ واقعی گوشی (فقط اندروید/iOS) — در دسکتاپ بی‌اثر است
func vibrate(ms := 70) -> void:
        if not vibration:
                return
        if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
                Input.vibrate_handheld(ms)
