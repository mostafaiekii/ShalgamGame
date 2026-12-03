extends Label
# ─────────────────────────────────────────────────────────────
#  عدد شناور آسیب — کاملاً انیمیشنی:
#  پاپ با فنری + قوس فیزیکی + چرخش کریتیکال + رنگ‌بندی نوع
#  انواع: normal / crit / burn / slow / heal / player / shield / dodge
#  برای حفظ فریم‌ریت سقف تعداد هم‌زمان دارد.
# ─────────────────────────────────────────────────────────────

const MAX_LIVE := 34
static var _live := 0

var kind := "normal"
var _vel := Vector2.ZERO
var _gravity := 0.0
var _crit := false
var _t := 0.0
var _life := 0.7

func setup(text: String, color: Color, big := false, p_kind := "normal") -> void:
        self.text = text
        kind = p_kind
        _crit = big or kind == "crit"
        add_theme_font_override("font", UIKit.font_bold() if not _crit else UIKit.font_black())
        add_theme_font_size_override("font_size", 34 if _crit else (26 if kind == "player" else 21))
        add_theme_color_override("font_color", color)
        add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.92))
        add_theme_constant_override("outline_size", 7 if _crit else 5)

func _ready() -> void:
        if _live >= MAX_LIVE:
                queue_free()
                return
        _live += 1
        pivot_offset = size / 2.0
        var drift := randf_range(-26.0, 26.0)
        match kind:
                "player":
                        # آسیب بازیکن: بالا می‌پرد و با گرانش برمی‌گردد — سنگین
                        _vel = Vector2(drift * 0.6, -230.0)
                        _gravity = 640.0
                        _life = 0.9
                        scale = Vector2(1.8, 1.8)
                "crit":
                        _vel = Vector2(drift, -230.0)
                        _gravity = 260.0
                        _life = 0.95
                        scale = Vector2(2.0, 2.0)
                        rotation_degrees = randf_range(-8.0, 8.0)
                "heal":
                        _vel = Vector2(drift * 0.4, -90.0)
                        _gravity = 0.0
                        _life = 0.8
                        scale = Vector2(1.5, 1.5)
                "dodge":
                        _vel = Vector2(drift, -130.0)
                        _gravity = 40.0
                        _life = 0.8
                        scale = Vector2(1.4, 1.4)
                "burn", "slow":
                        _vel = Vector2(drift * 0.5, -80.0)
                        _gravity = 40.0
                        _life = 0.55
                        scale = Vector2(1.15, 1.15)
                _:
                        _vel = Vector2(drift, -150.0)
                        _gravity = 180.0
                        _life = 0.7
                        scale = Vector2(1.5, 1.5) if text.length() <= 4 else Vector2(1.25, 1.25)

        # پاپ ورود با فنر
        var tw := create_tween()
        tw.tween_property(self, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        if kind == "crit":
                var tw2 := create_tween()
                tw2.tween_property(self, "rotation_degrees", -rotation_degrees * 1.2, _life * 0.5).set_trans(Tween.TRANS_SINE)

func _process(delta: float) -> void:
        _t += delta
        _vel.y += _gravity * delta
        position += _vel * delta
        if _t >= _life - 0.25:
                modulate.a = maxf(0.0, (_life - _t) / 0.25)
        if _t >= _life:
                _live = maxi(0, _live - 1)
                queue_free()

func _exit_tree() -> void:
        # اگر از طریق queue_free خارجی حذف شد، شمارنده آزاد شود
        if _t < _life:
                _live = maxi(0, _live - 1)
