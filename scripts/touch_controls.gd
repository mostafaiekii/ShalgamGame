extends CanvasLayer
class_name TouchControls
# ─────────────────────────────────────────────────────────────
#  کنترل لمسی موبایل — جوی‌استیک مجازی + دکمهٔ قابلیت + دکمهٔ مکث
#  فقط روی دستگاه‌های لمسی ساخته می‌شود (اندروید / iOS / وب لمسی)
#  جوی‌استیک: پایین‌چپ — دکمهٔ ⚡ قابلیت: پایین‌راست — مکث: بالای راست
#  خروجی: move_vector برای player و ability_held برای قابلیت
# ─────────────────────────────────────────────────────────────

signal pause_requested

const JOY_BASE_SIZE := 168.0
const JOY_KNOB_SIZE := 70.0
const JOY_DEADZONE := 0.12

var move_vector := Vector2.ZERO
var ability_held := false

var _joy_base: Control = null
var _joy_knob: Control = null
var _ability_btn: Button = null
var _pause_btn: Button = null
var _joy_active := false
var _joy_center := Vector2.ZERO

func _ready() -> void:
        layer = 6
        process_mode = Node.PROCESS_MODE_ALWAYS
        add_to_group("touch_controls")
        _build_joystick()
        _build_ability_button()
        _build_pause_button()
        visible = false

# ─────────────── جوی‌استیک مجازی ───────────────
func _build_joystick() -> void:
        _joy_base = Control.new()
        _joy_base.position = Vector2(30, 720 - 30 - JOY_BASE_SIZE)
        _joy_base.size = Vector2(JOY_BASE_SIZE, JOY_BASE_SIZE)
        _joy_base.mouse_filter = Control.MOUSE_FILTER_STOP
        add_child(_joy_base)

        var base_bg := Panel.new()
        base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
        base_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var base_sb := StyleBoxFlat.new()
        base_sb.bg_color = Color(0.12, 0.2, 0.2, 0.28)
        base_sb.border_color = Color(0.4, 0.85, 0.8, 0.55)
        base_sb.set_border_width_all(3)
        base_sb.set_corner_radius_all(int(JOY_BASE_SIZE / 2.0))
        base_bg.add_theme_stylebox_override("panel", base_sb)
        _joy_base.add_child(base_bg)

        _joy_knob = Panel.new()
        _joy_knob.size = Vector2(JOY_KNOB_SIZE, JOY_KNOB_SIZE)
        _joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var knob_sb := StyleBoxFlat.new()
        knob_sb.bg_color = Color(0.5, 0.9, 0.85, 0.6)
        knob_sb.border_color = Color(0.75, 1.0, 0.95, 0.9)
        knob_sb.set_border_width_all(2)
        knob_sb.set_corner_radius_all(int(JOY_KNOB_SIZE / 2.0))
        knob_sb.shadow_color = Color(0.4, 0.9, 0.85, 0.4)
        knob_sb.shadow_size = 10
        _joy_knob.add_theme_stylebox_override("panel", knob_sb)
        _joy_base.add_child(_joy_knob)

        _joy_center = Vector2(JOY_BASE_SIZE, JOY_BASE_SIZE) / 2.0
        _joy_knob.position = _joy_center - Vector2(JOY_KNOB_SIZE, JOY_KNOB_SIZE) / 2.0
        _joy_base.gui_input.connect(_on_joy_input)

func _on_joy_input(ev: InputEvent) -> void:
        if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
                if ev.pressed:
                        _joy_active = true
                        _update_knob(ev.position)
                else:
                        _joy_release()
        elif ev is InputEventScreenTouch:
                if ev.pressed:
                        _joy_active = true
                        _update_knob(ev.position)
                else:
                        _joy_release()
        elif ev is InputEventMouseMotion and _joy_active:
                _update_knob(ev.position)
        elif ev is InputEventScreenDrag and _joy_active:
                _update_knob(ev.position)

func _update_knob(local_pos: Vector2) -> void:
        var offset := (local_pos - _joy_center).limit_length(JOY_KNOB_SIZE / 2.0)
        _joy_knob.position = _joy_center + offset - Vector2(JOY_KNOB_SIZE, JOY_KNOB_SIZE) / 2.0
        var ratio := offset / (JOY_KNOB_SIZE / 2.0)
        move_vector = ratio if ratio.length() > JOY_DEADZONE else Vector2.ZERO

func _joy_release() -> void:
        _joy_active = false
        move_vector = Vector2.ZERO
        _joy_knob.position = _joy_center - Vector2(JOY_KNOB_SIZE, JOY_KNOB_SIZE) / 2.0

# ─────────────── دکمهٔ قابلیت (⚡) ───────────────
func _build_ability_button() -> void:
        _ability_btn = Button.new()
        _ability_btn.size = Vector2(96, 96)
        _ability_btn.position = Vector2(1280 - 30 - 96, 720 - 34 - 96)
        _ability_btn.mouse_filter = Control.MOUSE_FILTER_STOP
        _ability_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
        var sb := _circle_sb(Color(0.55, 0.42, 0.12, 0.4), Color(1.0, 0.84, 0.36, 0.85), 4)
        var sb_down := _circle_sb(Color(0.85, 0.65, 0.2, 0.65), Color(1.0, 0.94, 0.6, 1.0), 5)
        _ability_btn.add_theme_stylebox_override("normal", sb)
        _ability_btn.add_theme_stylebox_override("hover", sb)
        _ability_btn.add_theme_stylebox_override("pressed", sb_down)
        _ability_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        _ability_btn.add_theme_stylebox_override("disabled", sb)
        add_child(_ability_btn)

        # آیکون آذرخش با Polygon2D (بدون نیاز به فونت/ایموجی)
        var bolt := Polygon2D.new()
        bolt.polygon = PackedVector2Array([
                Vector2(0.62, 0.02), Vector2(0.22, 0.55), Vector2(0.48, 0.55),
                Vector2(0.34, 0.98), Vector2(0.82, 0.42), Vector2(0.52, 0.42),
        ])
        for i in bolt.polygon.size():
                bolt.polygon[i] *= 52.0
        bolt.position = Vector2(22, 22)
        bolt.color = Color(1.0, 0.9, 0.45, 0.95)
        bolt.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _ability_btn.add_child(bolt)

        _ability_btn.button_down.connect(func(): ability_held = true)
        _ability_btn.button_up.connect(func(): ability_held = false)

# ─────────────── دکمهٔ مکث (⏸) ───────────────
func _build_pause_button() -> void:
        _pause_btn = Button.new()
        _pause_btn.size = Vector2(58, 58)
        _pause_btn.position = Vector2(1280 - 270, 16)
        _pause_btn.mouse_filter = Control.MOUSE_FILTER_STOP
        _pause_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
        var sb := _circle_sb(Color(0.1, 0.14, 0.2, 0.5), Color(0.75, 0.8, 0.88, 0.7), 3)
        var sb_down := _circle_sb(Color(0.2, 0.28, 0.38, 0.7), Color(0.9, 0.94, 1.0, 0.9), 3)
        _pause_btn.add_theme_stylebox_override("normal", sb)
        _pause_btn.add_theme_stylebox_override("hover", sb)
        _pause_btn.add_theme_stylebox_override("pressed", sb_down)
        _pause_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
        add_child(_pause_btn)

        var bars := Control.new()
        bars.set_anchors_preset(Control.PRESET_FULL_RECT)
        bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _pause_btn.add_child(bars)
        for bx in [-8.0, 2.0]:
                var bar := ColorRect.new()
                bar.color = Color(0.88, 0.9, 0.94, 0.9)
                bar.position = Vector2(29 + bx, 16)
                bar.size = Vector2(6, 26)
                bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
                bars.add_child(bar)

        _pause_btn.pressed.connect(func(): pause_requested.emit())

func _circle_sb(bg: Color, border: Color, border_w: int) -> StyleBoxFlat:
        var sb := StyleBoxFlat.new()
        sb.bg_color = bg
        sb.border_color = border
        sb.set_border_width_all(border_w)
        sb.set_corner_radius_all(96)
        sb.shadow_color = Color(border.r, border.g, border.b, 0.3)
        sb.shadow_size = 8
        return sb

# ─────────────── نمایش فقط هنگام بازی + کم‌رنگ شدن قابلیت در کول‌داون ───────────────
func _process(_delta: float) -> void:
        visible = Game.state == "playing"
        if not visible:
                return
        if _ability_btn != null:
                var player = get_tree().get_first_node_in_group("player")
                if player != null and is_instance_valid(player):
                        var ready: bool = player.ability_cd <= 0.0
                        _ability_btn.modulate.a = 1.0 if ready else 0.4
