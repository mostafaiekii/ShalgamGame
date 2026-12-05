class_name TouchControls
extends CanvasLayer
# ─────────────────────────────────────────────────────────────
#  کنترل لمسی موبایل — نسخهٔ ۳
#  • یک جوی‌استیک فقط سمت چپ — حرکت در هر چهار جهت (آنالوگ)
#  • یک دکمهٔ «دَش» فقط سمت راست — حرکت سریع با شارژ ۳۰ ثانیه‌ای
#  • دکمهٔ ⏸ مکث بالا-راست
#  ورودی: فقط رخدادهای لمسی چندنقطه‌ای (Multi-touch)
# ─────────────────────────────────────────────────────────────

# بردار حرکت جوی‌استیک — بازیکن این را می‌خواند
static var move_vec := Vector2.ZERO
static var enabled := false

signal pause_requested
signal dash_requested

const BASE_RADIUS := 110.0
const KNOB_RADIUS := 48.0
const DASH_RADIUS := 62.0
const PAUSE_RADIUS := 40.0
const DASH_CD := 20.0

var base_left := Vector2.ZERO
var pos_dash := Vector2.ZERO
var pos_pause := Vector2.ZERO

var knob_left := Vector2.ZERO   # آفست دسته از مرکز
var move_finger := -1
var _left_active := false
var _fade := 0.55
var _canvas: Control = null

func _ready() -> void:
	layer = 25
	# حتی هنگام مکث/فروشگاه هم پردازش شود تا استیک پنهان شود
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
	base_left = Vector2(190, vp.y - 190)
	pos_dash = Vector2(vp.x - 175, vp.y - 205)
	pos_pause = Vector2(vp.x - 56, 170)

func _process(delta: float) -> void:
	# فقط هنگام بازی دیده شود
	var want := Game.state == "playing" and enabled
	visible = want
	if not visible:
		if move_vec != Vector2.ZERO:
			move_vec = Vector2.ZERO
		_reset_stick()
		return
	_fade = move_toward(_fade, 1.0 if _left_active else 0.55, delta * 3.0)
	if _canvas != null and is_instance_valid(_canvas):
		_canvas.queue_redraw()

func _reset_stick() -> void:
	knob_left = Vector2.ZERO
	_left_active = false
	move_finger = -1

func _hit_circle(pos: Vector2, center: Vector2, r: float, slack := 1.6) -> bool:
	return pos.distance_to(center) <= r * slack

func _input(event: InputEvent) -> void:
	if not (visible and enabled):
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var vp := get_viewport().get_visible_rect().size
		if t.pressed:
			if t.position.x < vp.x * 0.42:
				# ناحیهٔ چپ — جوی‌استیک حرکت
				if move_finger == -1:
					move_finger = t.index
					_left_active = true
					_update_stick(t.position)
			else:
				# ناحیهٔ راست — فقط دکمهٔ دَش و مکث
				if _hit_circle(t.position, pos_dash, DASH_RADIUS):
					dash_requested.emit()
				elif _hit_circle(t.position, pos_pause, PAUSE_RADIUS):
					pause_requested.emit()
		else:
			if t.index == move_finger:
				move_finger = -1
				_left_active = false
				knob_left = Vector2.ZERO
				_recompute_move()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == move_finger:
			_update_stick(d.position)

func _update_stick(world_pos: Vector2) -> void:
	var v := world_pos - base_left
	if v.length() > BASE_RADIUS:
		v = v.normalized() * BASE_RADIUS
	knob_left = v
	_recompute_move()

func _recompute_move() -> void:
	var v := Vector2.ZERO
	if _left_active and knob_left.length() > 12.0:
		v = knob_left / BASE_RADIUS
	move_vec = v

# ─────────────── وضعیت دَش ───────────────
func dash_cd_ratio() -> float:
	var players := get_tree().get_nodes_in_group("player")
	if players.size() == 0:
		return 1.0
	var p = players[0]
	if p == null or not is_instance_valid(p):
		return 1.0
	return clampf(p.dash_cd / p.dash_cd_max, 0.0, 1.0)

# ─────────────── رسم روی بوم داخلی ───────────────
func _draw_content() -> void:
	if not visible or _canvas == null:
		return
	# جوی‌استیک چپ
	_draw_stick(base_left, knob_left, _left_active, Color(0.25, 0.74, 0.70))
	# دکمهٔ دَش — با قوس شارژ
	_draw_dash_button()
	# دکمهٔ مکث ⏸
	_canvas.draw_circle(pos_pause, PAUSE_RADIUS + 4, Color(0, 0, 0, 0.35))
	_canvas.draw_circle(pos_pause, PAUSE_RADIUS, Color(0.1, 0.12, 0.16, 0.55))
	_canvas.draw_arc(pos_pause, PAUSE_RADIUS, 0, TAU, 40, Color(0.85, 0.88, 0.95, 0.7), 2.0, true)
	_canvas.draw_rect(Rect2(pos_pause + Vector2(-10, -9), Vector2(5, 18)), Color(0.92, 0.93, 0.96, 0.9))
	_canvas.draw_rect(Rect2(pos_pause + Vector2(5, -9), Vector2(5, 18)), Color(0.92, 0.93, 0.96, 0.9))

func _draw_stick(center: Vector2, knob: Vector2, active: bool, col: Color) -> void:
	var a := _fade
	_canvas.draw_circle(center, BASE_RADIUS + 6, Color(0, 0, 0, 0.28 * a))
	_canvas.draw_circle(center, BASE_RADIUS, Color(col.r, col.g, col.b, 0.10 * a))
	_canvas.draw_arc(center, BASE_RADIUS, 0, TAU, 64, Color(col.r, col.g, col.b, 0.55 * a), 3.0, true)
	# نشانگر چهار جهت روی حلقه
	for i in 4:
		var ang := PI / 2.0 * i
		var tip := center + Vector2.from_angle(ang) * (BASE_RADIUS - 14)
		_canvas.draw_circle(tip, 4.0, Color(col.r, col.g, col.b, 0.4 * a))
	_canvas.draw_arc(center, BASE_RADIUS * 0.55, 0, TAU, 48, Color(col.r, col.g, col.b, 0.18 * a), 2.0, true)
	if knob.length() > 4.0:
		_canvas.draw_line(center, center + knob, Color(col.r, col.g, col.b, 0.35 * a), 3.0, true)
	var kcol := Color(1.0, 0.9, 0.55, 0.85) if active else Color(col.r, col.g, col.b, 0.45 * a)
	_canvas.draw_circle(center + knob, KNOB_RADIUS + 5, Color(0, 0, 0, 0.3 * a))
	_canvas.draw_circle(center + knob, KNOB_RADIUS, kcol)
	_canvas.draw_arc(center + knob, KNOB_RADIUS, 0, TAU, 40, Color.WHITE if active else Color(col.r, col.g, col.b, 0.7), 2.0, true)

func _draw_dash_button() -> void:
	var ratio := dash_cd_ratio()
	var ready_ok := ratio <= 0.0
	var col := Color(1.0, 0.84, 0.36, 0.9) if ready_ok else Color(0.55, 0.58, 0.66, 0.75)
	_canvas.draw_circle(pos_dash, DASH_RADIUS + 5, Color(0, 0, 0, 0.35))
	_canvas.draw_circle(pos_dash, DASH_RADIUS, Color(col.r, col.g, col.b, 0.18))
	# قوس شارژ — از بالا ساعتگرد؛ وقتی آماده است دایرهٔ کامل طلایی
	var arc_col := Color(1.0, 0.84, 0.36, 0.95) if ready_ok else Color(0.45, 0.75, 0.9, 0.8)
	var from := -PI / 2.0
	var to := from + TAU * (1.0 - ratio)
	if ready_ok:
		to = from + TAU
	_canvas.draw_arc(pos_dash, DASH_RADIUS - 4, from, to, 56, arc_col, 4.0, true)
	# نماد فلش دوتایی «≫» — حرکت سریع
	var arrow_col := Color(1.0, 0.95, 0.65, 0.95) if ready_ok else Color(0.7, 0.72, 0.78, 0.5)
	for k in 2:
		var ox := pos_dash + Vector2(-12.0 + k * 16.0, 0)
		_canvas.draw_polygon(
			PackedVector2Array([ox + Vector2(-8, -14), ox + Vector2(6, -14), ox + Vector2(20, 0), ox + Vector2(6, 14), ox + Vector2(-8, 14), ox + Vector2(6, 0)]),
			PackedColorArray([arrow_col]))
	# پالس هنگام آماده بودن
	if ready_ok:
		var pulse := 1.0 + 0.05 * sin(Time.get_ticks_msec() * 0.006)
		_canvas.draw_arc(pos_dash, DASH_RADIUS * pulse, 0, TAU, 48, Color(1.0, 0.9, 0.5, 0.5), 2.0, true)
	else:
		# شمارش معکوس زیر دکمه
		var secs := int(ceil(ratio * DASH_CD))
		var fl := UIKit.font_black()
		_canvas.draw_string(fl, pos_dash + Vector2(-60, DASH_RADIUS + 26), Game.fa_num(secs),
				HORIZONTAL_ALIGNMENT_CENTER, 120, 22, Color(0.8, 0.85, 0.95, 0.75))
