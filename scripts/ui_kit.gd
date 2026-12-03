class_name UIKit
# ─────────────────────────────────────────────────────────────
#  کیت ابزار UI — فونت فارسی + استایل شیشه‌ای (Glassmorphism)
#  پنل‌های نیمه‌شفاف با درخشش لبه، دکمه‌های شیشه‌ای با هاور متحرک
# ─────────────────────────────────────────────────────────────

const COL_BG := Color(0.075, 0.085, 0.11)
const COL_PANEL := Color(0.115, 0.13, 0.175)
const COL_CARD := Color(0.14, 0.16, 0.215)
const COL_BORDER := Color(0.28, 0.33, 0.44)
const COL_ACCENT := Color(0.25, 0.74, 0.70)   # فیروزه‌ای
const COL_GOLD := Color(1.0, 0.84, 0.36)
const COL_RED := Color(0.91, 0.33, 0.36)
const COL_TEXT := Color(0.93, 0.94, 0.96)

# رنگ‌های شیشه‌ای — کمی روشن‌تر و با درخشش
const COL_GLASS := Color(0.16, 0.20, 0.28, 0.62)
const COL_GLASS_LIGHT := Color(0.22, 0.27, 0.36, 0.55)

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
		# اگر فایل نبود، صدا نمی‌زنیم — فقط استایل فلتی می‌دهیم
		var t = load("res://assets/images/glass_noise.png")
		if t != null:
			_glass_noise = t
	return _glass_noise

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
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

# ─────────────── دکمهٔ شیشه‌ای با هاور متحرک ───────────────
static func button(text: String, size := 22, accent := COL_ACCENT) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_override("font", font_bold())
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", COL_TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", COL_GOLD)
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.6, 0.62))
	var sb := _glass_sb(accent.darkened(0.35), accent, 2, 12)
	var sb_hover := _glass_sb(accent.darkened(0.15), accent.lightened(0.25), 2, 12)
	var sb_press := _glass_sb(accent.darkened(0.55), accent, 3, 12)
	var sb_dis := _glass_sb(Color(0.14, 0.15, 0.18, 0.5), Color(0.3, 0.3, 0.34), 2, 12)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_hover)
	b.add_theme_stylebox_override("pressed", sb_press)
	b.add_theme_stylebox_override("disabled", sb_dis)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	# هاور متحرک: مقیاس + درخشش
	b.mouse_entered.connect(func():
		if b.disabled: return
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.035, 1.035), 0.12).set_ease(Tween.EASE_OUT)
		b.pivot_offset = b.size / 2.0)
	b.mouse_exited.connect(func():
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT))
	return b

# ─────────────── StyleBox شیشه‌ای ───────────────
static func _glass_sb(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 22; sb.content_margin_right = 22
	sb.content_margin_top = 10; sb.content_margin_bottom = 10
	# سایه نرم دور لبه (تقلید درخشش شیشه)
	sb.shadow_color = Color(border.r, border.g, border.b, 0.35)
	sb.shadow_size = 8
	sb.shadow_offset = Vector2.ZERO
	# گوشهٔ داخلی روشن‌تر (highlight بالا) — با anti_aliasing
	sb.anti_aliasing = true
	return sb

# ─────────────── پنل شیشه‌ای با نویز و درخشش ───────────────
# برمی‌گرداند PanelContainer که نویز شیشه و های‌لایت را به‌عنوان فرزند دارد
static func glass_panel(bg := COL_GLASS, border := COL_ACCENT, radius := 16, border_w := 2) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18; sb.content_margin_right = 18
	sb.content_margin_top = 14; sb.content_margin_bottom = 14
	sb.shadow_color = Color(border.r, border.g, border.b, 0.45)
	sb.shadow_size = 14
	sb.shadow_offset = Vector2.ZERO
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)

	# اورلِی نویز شیشه (فقط اگر تکسچر لود شده باشد) — اولین فرزند، زیر محتوا
	var noise := glass_noise()
	if noise != null:
		var overlay := TextureRect.new()
		overlay.texture = noise
		overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		overlay.stretch_mode = TextureRect.STRETCH_TILE
		overlay.modulate = Color(1, 1, 1, 0.06)
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(overlay)
	return p

# پنل سادهٔ فلت (نگه‌داشتن برای قدیمی‌ها)
static func panel_box(bg := COL_PANEL, border := COL_BORDER, radius := 14, border_w := 2) -> PanelContainer:
	return glass_panel(Color(bg.r, bg.g, bg.b, 0.72), border, radius, border_w)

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

# ─────────────── نوار پیشرفت شیشه‌ای ───────────────
static func bar(height := 18, fill := COL_RED) -> ProgressBar:
	var b := ProgressBar.new()
	b.custom_minimum_size = Vector2(200, height)
	b.show_percentage = false
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color(0, 0, 0, 0.55)
	sb_bg.set_corner_radius_all(height / 2)
	sb_bg.border_color = Color(1, 1, 1, 0.12)
	sb_bg.set_border_width_all(1)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = fill
	sb_fill.set_corner_radius_all(height / 2)
	sb_fill.shadow_color = Color(fill.r, fill.g, fill.b, 0.6)
	sb_fill.shadow_size = 6
	b.add_theme_stylebox_override("background", sb_bg)
	b.add_theme_stylebox_override("fill", sb_fill)
	return b

# ─────────────── کارت شیشه‌ای (برای فروشگاه/لول‌آپ) ───────────────
# با border رنگی و درخشش نرم
static func glass_card(accent: Color, min_size := Vector2(250, 240)) -> PanelContainer:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.14, 0.18, 0.24, 0.78)
	sb.border_color = accent
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 16; sb.content_margin_right = 16
	sb.content_margin_top = 14; sb.content_margin_bottom = 14
	sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.4)
	sb.shadow_size = 12
	sb.anti_aliasing = true
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = min_size
	return card
