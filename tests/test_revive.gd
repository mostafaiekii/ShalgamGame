extends SceneTree
# ─────────────────────────────────────────────────────────────
#  تست هدلس جریان مرگ → پنجرهٔ سؤال → احیا با تبلیغ ۱۰ ثانیه‌ای
#  دکمه‌ها با «کلیک واقعی» (push_input) فشار داده می‌شوند تا
#  gating پردازش لایه‌ها هم واقعاً آزموده شود، نه فقط سیگنال.
#  ۱) بعد از مرگ، پنجرهٔ پایان بیاید و دکمهٔ تبلیغ با کلیک واقعی کار کند
#  ۲) لغو تبلیغ → برگشت به پنجرهٔ پایان (نه صفحهٔ خالی)
#  ۳) پایان تبلیغ → شلغم واقعاً احیا شود (جان/شیلد/مصونیت/دشمن‌ها)
#  ۴) مرگ دوباره → دکمهٔ تبلیغ نباشد (یک بار در هر ران)
#  ۵) «دوباره تلاش کن» → آرنا/HUD/کنترل لمسی تک‌نسخه باشند (انباشت ممنوع)
#  ۶) زمین تکرارشونده: UV چسبیده به جهان — با حرکت، region_rect جابه‌جا شود
#  اجرا: godot --headless -s tests/test_revive.gd
# ─────────────────────────────────────────────────────────────

var main: Node = null
var stage := "boot"
var frames := 0
var total := 0
var results: Array[String] = []
var fails := 0

func _initialize() -> void:
	# این تست جریان «احیا با تبلیغ» را می‌سنجد — مسیر آنلاین را قطعی کن
	Net.force_online = true
	var ms: PackedScene = load("res://scenes/main.tscn")
	main = ms.instantiate()
	root.add_child(main)

func _process(_delta: float) -> bool:
	frames += 1
	total += 1
	if total > 5000:
		_record("test TIMEOUT at stage=%s (a real click did nothing = dead buttons)" % stage, false)
		_finish()
		return true
	var arena = main.get("arena") if main != null else null
	var game = root.get_node("/root/Game")
	match stage:
		"boot":
			if frames > 30:
				main.call("_start_game")
				frames = 0
				stage = "wait_arena"
		"wait_arena":
			if arena != null and frames > 20:
				var player = arena.get("player")
				player.set("invuln", 0.0)
				game.hp = 3.0
				player.call("take_hit", 99.0)
				frames = 0
				stage = "wait_panel"
		"wait_panel":
			# پنل بعد از تأخیر ۱ ثانیه‌ای مرگ می‌آید — تا لحظهٔ ظهور صبر کن
			if main.get("overlay_root") != null and frames > 20:
				var ok: bool = game.state == "over"
				_record("death panel: state=%s overlay=%s" % [game.state, main.get("overlay_root") != null], ok)
				var btn := _find_button(main.get("overlay_root"), "تبلیغ")
				_record("revive button exists", btn != null)
				if btn != null:
					_click(btn)
				frames = 0
				stage = "check_ad_opened"
			elif frames > 600:
				_record("death panel never appeared", false)
				_finish()
				return true
		"check_ad_opened":
			if frames == 20:
				var opened: bool = main.get("_revive_running") == true
				_record("REAL click on revive button opens ad (no dead buttons)", opened)
				if opened:
					var cancel_btn := _find_button(main.get("overlay_root"), "لغو")
					_record("cancel button exists in ad", cancel_btn != null)
					if cancel_btn != null:
						_click(cancel_btn)
				frames = 0
				stage = "check_cancel"
		"check_cancel":
			if frames == 20:
				var running: bool = main.get("_revive_running") == true
				var panel_back := _find_button(main.get("overlay_root"), "تبلیغ") != null
				_record("cancel stops ad and restores death panel (no stuck screen)", (not running) and panel_back)
				var btn := _find_button(main.get("overlay_root"), "تبلیغ")
				if btn != null:
					_click(btn)
					frames = 0
					stage = "speed_ad"
				else:
					frames = 0
					stage = "check_revive"
		"speed_ad":
			if frames == 10:
				main.set("_revive_t", 0.03)   # تبلیغ را سریع تمام کن
				frames = 0
				stage = "check_revive"
		"check_revive":
			if frames > 40:
				var player = arena.get("player")
				var mx: float = game.stat("max_hp")
				var ok: bool = player != null and player.get("dead") == false \
						and game.state == "playing" and game.revive_used == true \
						and player.get("invuln") > 0.0 and game.hp <= mx * 0.55
				_record("revived: dead=%s state=%s used=%s invuln=%.1f hp=%.0f/%.0f" % [
						player.get("dead"), game.state, game.revive_used,
						player.get("invuln"), game.hp, mx], ok)
				player.set("invuln", 0.0)
				game.hp = 3.0
				player.call("take_hit", 99.0)
				frames = 0
				stage = "no_revive_second_death"
		"no_revive_second_death":
			if main.get("overlay_root") != null and frames > 20:
				var btn := _find_button(main.get("overlay_root"), "تبلیغ")
				_record("second death: NO revive button (once per run)", btn == null)
				var retry := _find_button(main.get("overlay_root"), "تلاش")
				_record("retry button exists", retry != null)
				if retry != null:
					_click(retry)
				frames = 0
				stage = "restart_check"
			elif frames > 600:
				_record("second death panel never appeared", false)
				_finish()
				return true
		"restart_check":
			if frames > 60 and game.state == "playing":
				var arenas := _count_by_script(main, "res://scripts/arena.gd")
				var huds := _count_by_script(main, "res://scripts/hud.gd")
				var tcs := _count_by_script(main, "res://scripts/touch_controls.gd")
				# در هدلس لمس نیست → touch_controls ساخته نمی‌شود؛ روی گوشی باید ۱ باشد
				var want_tc: int = 1 if TouchControls.enabled else 0
				_record("no stacking: arena=%d hud=%d touch=%d (want 1/1/%d)" % [arenas, huds, tcs, want_tc],
						arenas == 1 and huds == 1 and tcs == want_tc)
				TouchControls.move_vec = Vector2(1.0, 0.0)
				frames = 0
				stage = "ground_check"
			elif frames > 600:
				_record("retry click did not restart the game (state=%s)" % game.state, false)
				if arena == null:
					_finish()
					return true
				TouchControls.move_vec = Vector2(1.0, 0.0)
				_record("no stacking: skipped — game not restarted", false)
				frames = 0
				stage = "ground_check"
		"ground_check":
			if frames == 70:
				var player = arena.get("player")
				var gs = arena.get("ground_sprite")
				var moved: float = player.global_position.x
				var rr: Rect2 = gs.get("region_rect")
				# UV چسبیده به جهان: region.position.x باید == player.x - نصف quad باشد
				var aligned: bool = absf(rr.position.x - (player.global_position.x - 3840.0)) < 8.0
				_record("ground UV world-locked: player.x=%.0f region.x=%.0f (want %.0f)" %
						[player.global_position.x, rr.position.x, player.global_position.x - 3840.0], aligned)
				_record("player travelled %.0f px with touch vector" % moved, moved > 60.0)
				_finish()
				return true
	return false

func _find_button(node: Node, needle: String) -> Button:
	if node == null or not is_instance_valid(node):
		return null
	if node is Button:
		if needle in (node as Button).text:
			return node
	for c in node.get_children():
		var b := _find_button(c, needle)
		if b != null:
			return b
	return null

func _click(btn: Control) -> void:
	# نکتهٔ هدلس: پنجره ۶۴×۶۴ با transform کش‌دادگی است —
	# باید مختصات محلی (بوم) داده شود: push_input(ev, true)
	var vp := main.get_viewport()
	var pos: Vector2 = btn.get_global_rect().get_center()
	var mv := InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	vp.push_input(mv, true)
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	ev.pressed = true
	ev.position = pos
	ev.global_position = pos
	vp.push_input(ev, true)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.pressed = false
	up.position = pos
	up.global_position = pos
	vp.push_input(up, true)

func _count_by_script(node: Node, script_path: String) -> int:
	var n := 0
	var s = node.get_script()
	if s != null and (s as Script).resource_path == script_path:
		n += 1
	for c in node.get_children():
		n += _count_by_script(c, script_path)
	return n

func _record(label: String, ok: bool) -> void:
	results.append("%s %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		fails += 1

func _finish() -> void:
	print("[REVIVE] ───── results ─────")
	for r in results:
		print("[REVIVE] ", r)
	print("[REVIVE] ", "ALL_OK" if fails == 0 else "FAILED=%d" % fails)
	quit(0 if fails == 0 else 1)
