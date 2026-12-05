class_name UIKit
# ─────────────────────────────────────────────────────────────
#  کیت ابزار UI نسخهٔ ۳ — پنجره‌های حرفه‌ای و رنگارنگ
#  پنل چندلایه: درخشش بیرونی + پس‌زمینهٔ گرادیانی + های‌لایت
#  شیشه‌ای + خط درخشان داخلی — با انیمیشن ورود نرم (Pop-in)
#  دکمه‌های برجستهٔ سه‌بعدی با لبهٔ روشن و سایهٔ رنگی
# ─────────────────────────────────────────────────────────────

const COL_BG := Color(0.055, 0.065, 0.09)
const COL_PANEL := Color(0.105, 0.12, 0.165)
const COL_CARD := Color(0.13, 0.15, 0.21)
const COL_BORDER := Color(0.30, 0.36, 0.48)
const COL_ACCENT := Color(0.22, 0.82, 0.74)      # فیروزه‌ای شفّاف
const COL_ACCENT2 := Color(0.55, 0.45, 1.0)      # بنفش یاسی — رنگ دوم گرادیان
const COL_GOLD := Color(1.0, 0.82, 0.34)
const COL_RED := Color(0.95, 0.36, 0.40)
const COL_TEXT := Color(0.94, 0.95, 0.97)

const COL_GLASS := Color(0.13, 0.16, 0.25, 0.88)
const COL_GLASS_LIGHT := Color(0.20, 0.25, 0.36, 0.80)

static var _font_regular: Font = null
static var _font_bold: Font = null
static var _font_black: Font = null
static var _glass_noise: Texture2D = null

static func font_regular() -> Font:
        if _font_regular == null:
                _font_regular = load("res://assets/fonts/Vazirmatn-Regular.ttf")
        return _font_regular

static func font_bold() -> Font:
        if _font_bold == null:
                _font_bold = load("res://assets/fonts/Vazirmatn-Bold.ttf")
        return _font_bold

static func font_black() -> Font:
        if _font_black == null:
                _font_black = load("res://assets/fonts/Vazirmatn-Black.ttf")
        return _font_black

static func glass_noise() -> Texture2D:
        if _glass_noise == null:
                var t = load("res://assets/images/glass_noise.png")
                if t != null:
                        _glass_noise = t
        return _glass_noise

# ─────────────── متن ───────────────
static func label(text: String, size := 20, color := COL_TEXT, bold := false) -> Label:
        var l := Label.new()
        l.text = text
        l.add_theme_font_override("font", font_bold() if bold else font_regular())
        l.add_theme_font_size_override("font_size", size)
        l.add_theme_color_override("font_color", color)
        return l

static func title_label(text: String, size := 64) -> Label:
        var l := label(text, size, COL_GOLD)
        l.add_theme_font_override("font", font_black())
        l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        l.add_theme_constant_override("outline_size", 12)
        l.add_theme_color_override("font_shadow_color", Color(COL_ACCENT2.r, COL_ACCENT2.g, COL_ACCENT2.b, 0.45))
        l.add_theme_constant_override("shadow_offset_x", 0)
        l.add_theme_constant_override("shadow_offset_y", 4)
        l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        return l

# سربرگ بخش — خط رنگی کوچک + متن
static func section_header(text: String, color := COL_ACCENT, size := 22) -> Control:
        var h := HBoxContainer.new()
        h.add_theme_constant_override("separation", 10)
        var bar := ColorRect.new()
        bar.color = color
        bar.custom_minimum_size = Vector2(4, size + 6)
        bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        h.add_child(bar)
        var l := label(text, size, color, true)
        l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        h.add_child(l)
        return h

# ─────────────── دکمهٔ برجستهٔ حرفه‌ای ───────────────
static func button(text: String, size := 22, accent := COL_ACCENT, icon_path := "") -> Button:
        var b := Button.new()
        b.text = text
        if icon_path != "" and ResourceLoader.exists(icon_path):
                b.icon = load(icon_path)
                b.add_theme_constant_override("icon_max_width", maxi(30, size + 10))
                b.add_theme_constant_override("h_separation", 10)
                b.expand_icon = false
        b.add_theme_font_override("font", font_bold())
        b.add_theme_font_size_override("font_size", size)
        b.add_theme_color_override("font_color", COL_TEXT)
        b.add_theme_color_override("font_hover_color", Color.WHITE)
        b.add_theme_color_override("font_pressed_color", COL_GOLD)
        b.add_theme_color_override("font_disabled_color", Color(0.6, 0.6, 0.62))
        var sb := _bevel_sb(accent.darkened(0.42), accent, 2, 13)
        var sb_hover := _bevel_sb(accent.darkened(0.22), accent.lightened(0.3), 2, 13)
        var sb_press := _bevel_sb(accent.darkened(0.6), accent.darkened(0.2), 2, 13)
        var sb_dis := _bevel_sb(Color(0.13, 0.14, 0.17, 0.6), Color(0.3, 0.3, 0.34), 2, 13)
        b.add_theme_stylebox_override("normal", sb)
        b.add_theme_stylebox_override("hover", sb_hover)
        b.add_theme_stylebox_override("pressed", sb_press)
        b.add_theme_stylebox_override("disabled", sb_dis)
        b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
        b.pivot_offset = b.size / 2.0
        # هاور متحرک: مقیاس + درخشش
        b.mouse_entered.connect(func():
                if b.disabled: return
                b.pivot_offset = b.size / 2.0
                var tw := b.create_tween()
                tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.12).set_ease(Tween.EASE_OUT))
        b.mouse_exited.connect(func():
                var tw := b.create_tween()
                tw.tween_property(b, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT))
        return b

# StyleBox سه‌بعدی: لبهٔ بالا روشن، لبهٔ پایین تیره — حس برجسته
static func _bevel_sb(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
        var sb := StyleBoxFlat.new()
        sb.bg_color = bg
        sb.border_color = border
        sb.set_border_width_all(border_w)
        sb.border_width_top = border_w + 1
        sb.border_width_bottom = border_w + 2
        sb.set_corner_radius_all(radius)
        sb.content_margin_left = 24; sb.content_margin_right = 24
        sb.content_margin_top = 11; sb.content_margin_bottom = 11
        sb.shadow_color = Color(border.r, border.g, border.b, 0.45)
        sb.shadow_size = 10
        sb.shadow_offset = Vector2(0, 3)
        sb.anti_aliasing = true
        return sb

# ─────────────── پنل حرفه‌ای چندلایه با گرادیان ───────────────
# لایه‌ها: درخشش بیرونی → گرادیان رنگی → نویز شیشه → های‌لایت بالا → خط درخشان
static func glass_panel(bg := COL_GLASS, border := COL_ACCENT, radius := 18, border_w := 2) -> PanelContainer:
        var p := PanelContainer.new()
        var sb := StyleBoxFlat.new()
        sb.bg_color = bg
        sb.border_color = border
        sb.set_border_width_all(border_w)
        sb.set_corner_radius_all(radius)
        sb.content_margin_left = 20; sb.content_margin_right = 20
        sb.content_margin_top = 16; sb.content_margin_bottom = 16
        sb.shadow_color = Color(border.r, border.g, border.b, 0.5)
        sb.shadow_size = 18
        sb.shadow_offset = Vector2(0, 6)
        sb.anti_aliasing = true
        p.add_theme_stylebox_override("panel", sb)
        _add_panel_layers(p, border, radius)
        _hook_pop_in(p)
        return p

# اورلای‌های گرادیان + نویز + های‌لایت + خط درخشان داخل پنل
static func _add_panel_layers(p: PanelContainer, border: Color, radius: int) -> void:
        # گرادیان مورب رنگی
        var grad := Gradient.new()
        grad.colors = PackedColorArray([
                Color(1, 1, 1, 0.10), Color(1, 1, 1, 0.02), Color(0, 0, 0, 0.14),
        ])
        grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
        var gt := GradientTexture2D.new()
        gt.gradient = grad
        gt.fill = GradientTexture2D.FILL_LINEAR
        gt.fill_from = Vector2(0, 0)
        gt.fill_to = Vector2(1, 1)
        var g := TextureRect.new()
        g.texture = gt
        g.modulate = Color(border.lightened(0.4).r, border.lightened(0.4).g, border.lightened(0.4).b, 0.5)
        g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        g.set_anchors_preset(Control.PRESET_FULL_RECT)
        g.mouse_filter = Control.MOUSE_FILTER_IGNORE
        p.add_child(g)
        # نویز شیشه
        var noise := glass_noise()
        if noise != null:
                var overlay := TextureRect.new()
                overlay.texture = noise
                overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
                overlay.stretch_mode = TextureRect.STRETCH_TILE
                overlay.modulate = Color(1, 1, 1, 0.07)
                overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
                overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
                p.add_child(overlay)
        # خط درخشان بالا (حس شیشهٔ براق)
        var line := ColorRect.new()
        line.color = Color(1, 1, 1, 0.14)
        line.custom_minimum_size = Vector2(0, 2)
        line.set_anchors_preset(Control.PRESET_TOP_WIDE)
        line.offset_left = radius
        line.offset_right = -radius
        line.offset_top = 6
        line.mouse_filter = Control.MOUSE_FILTER_IGNORE
        p.add_child(line)

# انیمیشن ورود نرم هر پنل — بار اول که دیده می‌شود
static func _hook_pop_in(p: PanelContainer) -> void:
        var done := {"v": false}
        p.visibility_changed.connect(func():
                if p.visible and not done["v"]:
                        done["v"] = true
                        p.pivot_offset = p.size / 2.0
                        p.scale = Vector2(0.88, 0.88)
                        p.modulate = Color(1, 1, 1, 0.0)
                        var tw := p.create_tween().set_parallel(true)
                        tw.tween_property(p, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
                        tw.tween_property(p, "modulate", Color(1, 1, 1, 1), 0.22))

# پنل سادهٔ فلت (نگه‌داشتن برای قدیمی‌ها)
static func panel_box(bg := COL_PANEL, border := COL_BORDER, radius := 14, border_w := 2) -> PanelContainer:
        return glass_panel(Color(bg.r, bg.g, bg.b, 0.80), border, radius, border_w)

# ─────────────── کانتینرهای کمکی ───────────────
static func hbox(sep := 10) -> HBoxContainer:
        var h := HBoxContainer.new()
        h.add_theme_constant_override("separation", sep)
        return h

static func vbox(sep := 10) -> VBoxContainer:
        var v := VBoxContainer.new()
        v.add_theme_constant_override("separation", sep)
        return v

static func spacer(horizontal := true) -> Control:
        var c := Control.new()
        if horizontal:
                c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        else:
                c.size_flags_vertical = Control.SIZE_EXPAND_FILL
        return c

static func full_rect(c: Control) -> void:
        c.set_anchors_preset(Control.PRESET_FULL_RECT)

# ─────────────── نوار پیشرفت گرادیانی ───────────────
static func bar(height := 18, fill := COL_RED) -> ProgressBar:
        var b := ProgressBar.new()
        b.custom_minimum_size = Vector2(200, height)
        b.show_percentage = false
        var sb_bg := StyleBoxFlat.new()
        sb_bg.bg_color = Color(0, 0, 0, 0.55)
        sb_bg.set_corner_radius_all(height / 2)
        sb_bg.border_color = Color(1, 1, 1, 0.14)
        sb_bg.set_border_width_all(1)
        var sb_fill := StyleBoxFlat.new()
        sb_fill.bg_color = fill
        sb_fill.set_corner_radius_all(height / 2)
        sb_fill.border_width_top = 2
        sb_fill.border_color = Color(1, 1, 1, 0.35)
        sb_fill.shadow_color = Color(fill.r, fill.g, fill.b, 0.7)
        sb_fill.shadow_size = 8
        b.add_theme_stylebox_override("background", sb_bg)
        b.add_theme_stylebox_override("fill", sb_fill)
        return b

# ─────────────── کارت شیشه‌ای با گرادیان و قاب رنگی ───────────────
static func glass_card(accent: Color, min_size := Vector2(250, 240)) -> PanelContainer:
        var card := PanelContainer.new()
        var sb := StyleBoxFlat.new()
        sb.bg_color = Color(0.13, 0.17, 0.25, 0.90)
        sb.border_color = accent
        sb.set_border_width_all(2)
        sb.border_width_top = 3
        sb.set_corner_radius_all(16)
        sb.content_margin_left = 16; sb.content_margin_right = 16
        sb.content_margin_top = 14; sb.content_margin_bottom = 14
        sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.5)
        sb.shadow_size = 16
        sb.shadow_offset = Vector2(0, 4)
        sb.anti_aliasing = true
        card.add_theme_stylebox_override("panel", sb)
        card.custom_minimum_size = min_size
        _add_panel_layers(card, accent, 16)
        _hook_pop_in(card)
        return card
