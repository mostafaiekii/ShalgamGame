extends SceneTree
# ─────────────────────────────────────────────────────────────
#  تست هدلس باس موج ۱۰ — رفع باگ «شارژ قفل‌شده + پرواز به بی‌نهایت + حمله‌نکردن»:
#  ۱) باس هرگز در charge_go گیر نمی‌کند (الگوها می‌چرخند)
#  ۲) باس همیشه در برد فراخوان می‌ماند (بدون پرواز به بی‌نهایت)
#  ۳) باس واقعاً به شلغم ضربه می‌زند (شلغم باید بتواند بمیرد)
#  ۴) احیا در سیو ران باقی می‌ماند — یک احیا در کل ران، حتی بعد از ادامه
#  اجرا: godot --headless -s tests/test_boss.gd
# ─────────────────────────────────────────────────────────────

var main: Node = null
var frames := 0
var total := 0
var results: Array[String] = []
var fails := 0
var max_dist_seen := 0.0
var boss_engaged := false
var charge_stuck_frames := 0
var player_was_hit := false

func _initialize() -> void:
	var ms: PackedScene = load("res://scenes/main.tscn")
	main = ms.instantiate()
	root.add_child(main)

func _record(label: String, ok: bool) -> void:
	results.append("%s %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		fails += 1

func _finish() -> void:
	print("[BOSS] ───── results ─────")
	for r in results:
		print("[BOSS] ", r)
	print("[BOSS] ", "ALL_OK" if fails == 0 else "FAILED=%d" % fails)

func _process(_delta: float) -> bool:
	frames += 1
	total += 1
	if total > 3600:
		_record("test TIMEOUT", false)
		_finish()
		return true
	var arena = main.get("arena")
	var game = root.get_node("/root/Game")
	if frames == 30 and arena == null:
		main.call("_start_game")
		return false
	if arena == null:
		return false
	if frames == 90:
		arena.call("start_wave", 10)
		return false
	if frames < 120:
		return false
	# الگوهای باس را فشرده کن تا همهٔ مسیرها سریع اجرا شوند
	var boss = null
	for e in get_nodes_in_group("enemies"):
		if e.get("is_boss"):
			boss = e
			break
	var player = arena.get("player")
	if boss == null or not is_instance_valid(boss) or player == null or not is_instance_valid(player):
		return false
	boss.set("_boss_timer", 0.3)   # فشرده‌سازی زمان‌بندی الگوها
	var pat: String = str(boss.get("_pat_state"))
	var dist: float = (boss.global_position - player.global_position).length()
	# بعد از اولین نزدیکی (درگیری) — فاصلهٔ اسپاون لبهٔ صفحه را نمی‌سنجیم
	if dist < 620.0:
		boss_engaged = true
	if boss_engaged:
		max_dist_seen = maxf(max_dist_seen, dist)
	if pat == "charge_go" and not bool(boss.get("_charging")):
		charge_stuck_frames += 1
	if float(game.hp) < float(game.stat("max_hp")) - 0.5:
		player_was_hit = true
	if game.state == "over":
		# ران تمام شد (باس شلغم را کشت) — همین کافی است؛ بقیهٔ چک‌ها سیو-محور
		_record("boss attacks: player hp dropped (turnip CAN die)", player_was_hit)
		_record("boss never exceeds recall distance: max=%.0f (want <= 960)" % max_dist_seen, max_dist_seen <= 960.0)
		_record("boss never stuck in charge_go: %d frames (want 0)" % charge_stuck_frames, charge_stuck_frames == 0)
		# ۴) احیا در سیو ران — یک بار برای کل ران
		game.meta["coins"] = 300
		game.revive_used = true
		game.save_run()
		game.load_run()
		_record("revive_used persists in run save (no free revive after continue)", bool(game.revive_used))
		game.revive_used = false
		game.save_run()
		game.load_run()
		_record("fresh revive flag also persists when unused", not bool(game.revive_used))
		_finish()
		return true
	if frames > 1500:
		# ران تمام نشد ولی ۲۵ ثانیه فشرده گذشت — چک‌های بدون مرگ
		_record("boss attacks: player hp dropped (turnip CAN die)", player_was_hit)
		_record("boss never exceeds recall distance: max=%.0f (want <= 960)" % max_dist_seen, max_dist_seen <= 960.0)
		_record("boss never stuck in charge_go: %d frames (want 0)" % charge_stuck_frames, charge_stuck_frames == 0)
		_finish()
		return true
	return false
