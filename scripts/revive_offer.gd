extends CanvasLayer
class_name ReviveOffer
# ─────────────────────────────────────────────────────────────
#  پیشنهاد احیا بعد از مرگ — «تماشای تبلیغ ۱۰ ثانیه‌ای»
#  الان تبلیغ شبیه‌سازی‌شده است (نمایش شمارش معکوس با پنل جذاب)؛
#  بعداً SDK تبلیغ واقعی جایگزین همین فلو می‌شود — پل تمیز گذاشته شده:
#  نقطهٔ اتصال تکی: _run_ad() → در نسخهٔ واقعی فقط این تابع عوض می‌شود.
# ─────────────────────────────────────────────────────────────

signal revive_accepted
signal revive_declined

const AD_DURATION := 10.0   # ثانیه — بعداً از SDK واقعی خوانده می‌شود

var _time_left := AD_DURATION
var _ad_running := false
var _finished := false
var _panel: PanelContainer
var _count_text: Label
var _ring: ProgressBar
var _claim_btn: Button
var _ad_box: Control

func _ready() -> void:
        layer = 30
        process_mode = Node.PROCESS_MODE_ALWAYS   # حتی اگر درخت متوقف باشد کار می‌کند
        _build_ui()
        _start_ad()

func _build_ui() -> void:
        var root := Control.new()
        root.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.mouse_filter = Control.MOUSE_FILTER_STOP
        add_child(root)
        var dim := ColorRect.new()
        dim.color = Color(0, 0, 0, 0.82)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_STOP
        root.add_child(dim)

        var center := CenterContainer.new()
        center.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(center)
        _panel = UIKit.glass_panel(Color(0.10, 0.13, 0.20, 0.96), UIKit.COL_GOLD, 20, 3)
        center.add_child(_panel)
        var v := UIKit.vbox(14)
        v.alignment = BoxContainer.ALIGNMENT_CENTER
        _panel.add_child(v)

        var t := UIKit.title_label("شلغم به قابلمه رسید!", 44)
        v.add_child(t)
        var sub := UIKit.label("می‌خواهی ادامه بدهی؟ یک ویدیوی تبلیغی ۱۰ ثانیه‌ای تماشا کن", 19, UIKit.COL_TEXT)
        sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        sub.custom_minimum_size = Vector2(560, 0)
        v.add_child(sub)

        # قاب شبیه‌سازی ویدیوی تبلیغی — بعداً جای SDK واقعی
        _ad_box = PanelContainer.new()
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(0.05, 0.07, 0.11, 1.0)
        sb.set_corner_radius_all(14)
        sb.set_border_width_all(2)
        sb.border_color = Color(1.0, 0.82, 0.34, 0.7)
        _ad_box.add_theme_stylebox_override("panel", sb)
        _ad_box.custom_minimum_size = Vector2(560, 190)
        v.add_child(_ad_box)
        var av := UIKit.vbox(8)
        av.alignment = BoxContainer.ALIGNMENT_CENTER
        _ad_box.add_child(av)
        var ad_img := TextureRect.new()
        ad_img.texture = load("res://assets/images/player.png")
        ad_img.custom_minimum_size = Vector2(0, 92)
        ad_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        ad_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        av.add_child(ad_img)
        var ad_name := UIKit.label("تبلیغ آزمایشی — جوانهٔ شلغم", 16, UIKit.COL_ACCENT, true)
        ad_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        av.add_child(ad_name)
        _count_text = UIKit.label("۱۰", 34, UIKit.COL_GOLD, true)
        _count_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        av.add_child(_count_text)

        # حلقهٔ پیشرفت تبلیغ
        _ring = UIKit.bar(10, UIKit.COL_GOLD)
        _ring.custom_minimum_size = Vector2(560, 10)
        _ring.max_value = 1.0
        _ring.value = 0.0
        v.add_child(_ring)

        # دکمهٔ دریافت پاداش — بعد از پایان تبلیغ فعال می‌شود
        _claim_btn = UIKit.button("تماشا کن و ادامه بده", 22, UIKit.COL_GOLD)
        _claim_btn.custom_minimum_size = Vector2(360, 56)
        _claim_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        _claim_btn.disabled = true
        _claim_btn.pressed.connect(_on_claim)
        v.add_child(_claim_btn)

        var skip := UIKit.button("نه، ممنون — پایان بازی", 17, Color(0.75, 0.62, 0.6))
        skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        skip.pressed.connect(func(): Sfx.play("click", -6.0); revive_declined.emit())
        v.add_child(skip)

        _panel.pivot_offset = _panel.size / 2.0
        _panel.scale = Vector2(0.85, 0.85)
        var tw := _panel.create_tween().set_parallel(true)
        tw.tween_property(_panel, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ─────────────── پل تبلیغ — تنها نقطهٔ اتصال SDK واقعی در آینده ───────────────
func _start_ad() -> void:
        # نسخهٔ واقعی: AdMob/Unity Ads rewarded show() → on_rewarded
        _ad_running = true
        _time_left = AD_DURATION

func _process(delta: float) -> void:
        if not _ad_running or _finished:
                return
        _time_left -= delta
        var left := maxf(0.0, _time_left)
        _ring.value = 1.0 - left / AD_DURATION
        _count_text.text = Game.fa_num(int(ceil(left)))
        if left <= 0.0:
                _finished = true
                _ad_running = false
                _claim_btn.disabled = false
                _claim_btn.text = "ادامهٔ بازی"
                _count_text.text = "۰"
                Sfx.play("ready", -4.0)

func _on_claim() -> void:
        if not _finished:
                return
        Sfx.play("evolve", -2.0)
        revive_accepted.emit()
