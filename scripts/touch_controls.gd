class_name TouchControls
extends CanvasLayer
# ─────────────────────────────────────────────────────────────
#  کنترل لمسی موبایل نسخهٔ ۳ — دو اهرمِ تک‌محوره (خواستهٔ کاربر):
#    • اهرم چپ = فقط بالا/پایین (محور Y)
#    • اهرم راست = فقط چپ/راست (محور X)
#  با دو انگشت، هر دو محور به‌طور همزمان کنترل می‌شوند.
#  ناحیهٔ لمس بخشُک است: هر جای گوشهٔ پایین همان سمت انگشت بزنی،
#  اهرم همان‌جا فعال می‌شود (مرکز = نقطهٔ اول لمس) — هیچ‌وقت «کار نمی‌کند» نیست.
#  دکمهٔ ⚡ قابلیت و دکمهٔ ⏸ مکث هم اینجاست.
#  ورودی: فقط رخدادهای لمسی چندنقطه‌ای (Multi-touch)
# ─────────────────────────────────────────────────────────────

# بردار حرکت مشترک دو اهرم — (x از اهرم راست، y از اهرم چپ)
static var move_vec := Vector2.ZERO
static var enabled := false

signal pause_requested
signal ability_requested

const BASE_RADIUS := 96.0
const KNOB_RADIUS := 42.0
const ABILITY_RADIUS := 58.0
const PAUSE_RADIUS := 40.0
const DEAD_ZONE := 8.0        # ناحیهٔ مرده — ضد لرزش
const CAPTURE_HALF_H := 0.42  # ارتفاع ناحیهٔ لمس از پایین صفحه (نسبت)

var base_left := Vector2.ZERO
var base_right := Vector2.ZERO
var pos_ability := Vector2.ZERO
var pos_pause := Vector2.ZERO

var knob_left := Vector2.ZERO   # آفست دسته از مرکز (فقط y)
var knob_right := Vector2.ZERO  # آفست دسته از مرکز (فقط x)
var left_finger := -1
var right_finger := -1
var left_origin := Vector2.ZERO
var right_origin := Vector2.ZERO
var left_value := 0.0           # -1..1 (بالا/پایین)
var right_value := 0.0          # -1..1 (چپ/راست)
var _left_active := false
var _right_active := false
var _fade := 0.55
var _canvas: Control = null

func _ready() -> void:
        layer = 25
        # حتی هنگام مکث/فروشگاه هم پردازش شود تا استیک‌ها پنهان شوند
        process_mode = Node.PROCESS_MODE_ALWAYS
        _layout()
        # بوم رسم — Control تمام‌صفحه داخل لایه
        _canvas = Control.new()
        _canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
        _canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
        _canvas.draw.connect(_draw_content)
        add_child(_canvas)

func _layout() -> void:
        var vp := get_viewport().get_visible_rect().size
        base_left = Vector2(190, vp.y - 170)
        base_right = Vector2(vp.x - 190, vp.y - 170)
        pos_ability = Vector2(vp.x - 240, vp.y - 350)
        pos_pause = Vector2(vp.x - 56, 170)

func _process(delta: float) -> void:
        # فقط هنگام بازی دیده شود
        var want := Game.state == "playing" and enabled
        visible = want
        if not visible:
                if move_vec != Vector2.ZERO:
                        move_vec = Vector2.ZERO
                _reset_sticks()
                return
        _fade = move_toward(_fade, 1.0 if (_left_active or _right_active) else 0.55, delta * 3.0)
        if _canvas != null and is_instance_valid(_canvas):
                _canvas.queue_redraw()

func _reset_sticks() -> void:
        knob_left = Vector2.ZERO
        knob_right = Vector2.ZERO
        _left_active = false
        _right_active = false
        left_finger = -1
        right_finger = -1
        left_value = 0.0
        right_value = 0.0

func _hit_circle(pos: Vector2, center: Vector2, r: float, slack := 1.6) -> bool:
        return pos.distance_to(center) <= r * slack

# ناحیهٔ لمس هر اهرم — مستطیل بزرگ پایین صفحه
func _in_left_zone(pos: Vector2, vp: Vector2) -> bool:
        return pos.x < vp.x * 0.5 and pos.y > vp.y * (1.0 - CAPTURE_HALF_H)

func _in_right_zone(pos: Vector2, vp: Vector2) -> bool:
        return pos.x >= vp.x * 0.5 and pos.y > vp.y * (1.0 - CAPTURE_HALF_H)

func _input(event: InputEvent) -> void:
        if not (visible and enabled):
                return
        if event is InputEventScreenTouch:
                var t := event as InputEventScreenTouch
                var vp := get_viewport().get_visible_rect().size
                if t.pressed:
                        if t.position.x < vp.x * 0.5 and left_finger == -1 and _in_left_zone(t.position, vp):
                                left_finger = t.index
                                _left_active = true
                                left_origin = t.position
                                _update_stick(true, t.position)
                        elif t.position.x >= vp.x * 0.5 and right_finger == -1:
                                if _hit_circle(t.position, pos_ability, ABILITY_RADIUS):
                                        ability_requested.emit()
                                elif _hit_circle(t.position, pos_pause, PAUSE_RADIUS):
                                        pause_requested.emit()
                                elif _in_right_zone(t.position, vp):
                                        right_finger = t.index
                                        _right_active = true
                                        right_origin = t.position
                                        _update_stick(false, t.position)
                else:
                        if t.index == left_finger:
                                left_finger = -1
                                _left_active = false
                                knob_left = Vector2.ZERO
                                left_value = 0.0
                        elif t.index == right_finger:
                                right_finger = -1
                                _right_active = false
                                knob_right = Vector2.ZERO
                                right_value = 0.0
                        _recompute_move()
        elif event is InputEventScreenDrag:
                var d := event as InputEventScreenDrag
                if d.index == left_finger:
                        _update_stick(true, d.position)
                elif d.index == right_finger:
                        _update_stick(false, d.position)

func _update_stick(is_left: bool, world_pos: Vector2) -> void:
        # مرکز اهرم = نقطهٔ اول لمس (اهرم نسبی — هر جای ناحیه لمس شود کار می‌کند)
        var origin := left_origin if is_left else right_origin
        var v := world_pos - origin
        if is_left:
                # اهرم چپ: فقط محور عمودی
                v = Vector2(0, clampf(v.y, -BASE_RADIUS, BASE_RADIUS))
                knob_left = v
                left_value = 0.0 if absf(v.y) < DEAD_ZONE else v.y / BASE_RADIUS
        else:
                # اهرم راست: فقط محور افقی
                v = Vector2(clampf(v.x, -BASE_RADIUS, BASE_RADIUS), 0)
                knob_right = v
                right_value = 0.0 if absf(v.x) < DEAD_ZONE else v.x / BASE_RADIUS
        _recompute_move()

func _recompute_move() -> void:
        # بردار نهایی: x از اهرم راست، y از اهرم چپ
        var v := Vector2(
                0.0 if not _right_active else right_value,
                0.0 if not _left_active else left_value)
        if v.length() > 1.0:
                v = v.normalized()
        move_vec = v

# ─────────────── رسم روی بوم داخلی ───────────────
func _draw_content() -> void:
        if not visible or _canvas == null:
                return
        # اهرم چپ — راهنمای عمودی (بالا/پایین)
        _draw_axis_stick(base_left, knob_left, _left_active, true, Color(0.25, 0.74, 0.70))
        # اهرم راست — راهنمای افقی (چپ/راست)
        _draw_axis_stick(base_right, knob_right, _right_active, false, Color(1.0, 0.84, 0.36))
        # دکمهٔ قابلیت ⚡
        var ready_ok := _ability_ready()
        var ab_col := Color(1.0, 0.84, 0.36, 0.9) if ready_ok else Color(0.5, 0.52, 0.58, 0.5)
        _canvas.draw_circle(pos_ability, ABILITY_RADIUS + 4, Color(0, 0, 0, 0.35))
        _canvas.draw_circle(pos_ability, ABILITY_RADIUS, Color(ab_col.r, ab_col.g, ab_col.b, 0.22))
        _canvas.draw_arc(pos_ability, ABILITY_RADIUS, 0, TAU, 48, ab_col, 3.0, true)
        if ready_ok:
                var pulse := 1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.006)
                _canvas.draw_arc(pos_ability, ABILITY_RADIUS * pulse, 0, TAU, 48, Color(1.0, 0.9, 0.5, 0.5), 2.0, true)
        _draw_char_center(pos_ability, "⚡", 46, ab_col)
        # دکمهٔ مکث ⏸
        _canvas.draw_circle(pos_pause, PAUSE_RADIUS + 4, Color(0, 0, 0, 0.35))
        _canvas.draw_circle(pos_pause, PAUSE_RADIUS, Color(0.1, 0.12, 0.16, 0.55))
        _canvas.draw_arc(pos_pause, PAUSE_RADIUS, 0, TAU, 40, Color(0.85, 0.88, 0.95, 0.7), 2.0, true)
        _canvas.draw_rect(Rect2(pos_pause + Vector2(-10, -9), Vector2(5, 18)), Color(0.92, 0.93, 0.96, 0.9))
        _canvas.draw_rect(Rect2(pos_pause + Vector2(5, -9), Vector2(5, 18)), Color(0.92, 0.93, 0.96, 0.9))

func _draw_axis_stick(center: Vector2, knob: Vector2, active: bool, vertical: bool, col: Color) -> void:
        var a := _fade
        _canvas.draw_circle(center, BASE_RADIUS + 6, Color(0, 0, 0, 0.28 * a))
        _canvas.draw_circle(center, BASE_RADIUS, Color(col.r, col.g, col.b, 0.10 * a))
        # خط راهنمای محور + فلش‌های دو سر — جهت مجاز را نشان می‌دهد
        var half := BASE_RADIUS - 10.0
        var tip_a := center + (Vector2(0, -half) if vertical else Vector2(-half, 0))
        var tip_b := center + (Vector2(0, half) if vertical else Vector2(half, 0))
        _canvas.draw_line(tip_a, tip_b, Color(col.r, col.g, col.b, 0.5 * a), 3.0, true)
        _draw_arrow_head(tip_a, (Vector2.UP if vertical else Vector2.LEFT), col, a)
        _draw_arrow_head(tip_b, (Vector2.DOWN if vertical else Vector2.RIGHT), col, a)
        if knob.length() > 4.0:
                _canvas.draw_line(center, center + knob, Color(col.r, col.g, col.b, 0.35 * a), 3.0, true)
        var kcol := Color(1.0, 0.9, 0.55, 0.85) if active else Color(col.r, col.g, col.b, 0.45 * a)
        _canvas.draw_circle(center + knob, KNOB_RADIUS + 5, Color(0, 0, 0, 0.3 * a))
        _canvas.draw_circle(center + knob, KNOB_RADIUS, kcol)
        _canvas.draw_arc(center + knob, KNOB_RADIUS, 0, TAU, 40, Color.WHITE if active else Color(col.r, col.g, col.b, 0.7), 2.0, true)

func _draw_arrow_head(tip: Vector2, dir: Vector2, col: Color, a: float) -> void:
        var perp := dir.orthogonal() * 9.0
        _canvas.draw_colored_polygon(
                PackedVector2Array([tip + dir * 12.0, tip + perp, tip - perp]),
                Color(col.r, col.g, col.b, 0.75 * a))

func _draw_char_center(center: Vector2, ch: String, size: int, col: Color) -> void:
        # متن نماد دکمه با فونت مشکی بازی
        var fl := UIKit.font_black()
        _canvas.draw_string(fl, center + Vector2(-size * 0.5, size * 0.36), ch, HORIZONTAL_ALIGNMENT_CENTER, size * 1.2, size, col)

func _ability_ready() -> bool:
        var players := get_tree().get_nodes_in_group("player")
        if players.size() == 0:
                return false
        var p = players[0]
        if p == null or not is_instance_valid(p):
                return false
        return p.ability_cd <= 0.0
