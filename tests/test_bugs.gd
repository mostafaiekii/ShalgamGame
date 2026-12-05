extends SceneTree
# ─────────────────────────────────────────────────────────────
#  تست اختصاصی باگ‌های گزارش‌شدهٔ کاربر (headless):
#  ۱) جوی‌استیک چپ → شلغم واقعاً حرکت کند
#  ۲) دَش → dash_cd شارژ ۲۰ ثانیه‌ای + سرعت زیاد + دامنهٔ قفل‌سرعت ۵ برابری
#  ۳) دمیج → خون کم شود + invuln تمام شود (نامیرا نباشد)
#  اجرا: godot --headless -s tests/test_bugs.gd
# ─────────────────────────────────────────────────────────────

var main: Node = null
var stage := "boot"
var frames := 0
var pos_start := Vector2.ZERO
var pos_mid := Vector2.ZERO
var pos_dash := Vector2.ZERO
var _hearts_before := 0
var _combo_rewards_seen := 0
var _boss: Node2D = null
var results: Array[String] = []
var fails := 0

func _initialize() -> void:
	var ms: PackedScene = load("res://scenes/main.tscn")
	main = ms.instantiate()
	root.add_child(main)

func _process(_delta: float) -> bool:
	frames += 1
	var arena = main.get("arena") if main != null else null
	match stage:
		"boot":
			if frames > 30:
				main.call("_start_game")
				frames = 0
				stage = "wait_arena"
		"wait_arena":
			if arena != null and frames > 20:
				var player = arena.get("player")
				if player != null:
					pos_start = player.global_position
					TouchControls.move_vec = Vector2(1.0, 0.0)   # لمس چپ → راست
					stage = "test_move"
					frames = 0
		"test_move":
			if frames == 60:
				pos_mid = (arena.get("player") as Node2D).global_position
				var moved: float = (pos_mid - pos_start).length()
				_record("move: moved=%.0f px" % moved, moved > 60.0)
				var player = arena.get("player")
				player.call("dash")
				var cd: float = player.get("dash_cd")
				var spd: float = (player as CharacterBody2D).velocity.length()
				_record("dash: cd=%.0f speed=%.0f" % [cd, spd], cd > 15.0 and cd <= 20.0 and spd > 800.0)
				pos_dash = (player as Node2D).global_position
				stage = "test_dash_decay"
				frames = 0
		"test_dash_decay":
			if frames == 30:
				var player = arena.get("player")
				var cd: float = player.get("dash_cd")
				_record("dash decay: cd=%.2f (must be < 20 = timer ticking)" % cd, cd < 19.9 and cd > 0.0)
				# دامنهٔ ۵ برابر = قفل‌سرعت: در میانهٔ دَش سرعت هنوز ~۱۱۵۰ است (کد قدیمی: ~۳۳۰)
				# بازهٔ کل: 1150px/s × 1.3s ≈ ۱۵۰۰ پیکسل ≈ ۵ برابر دَش قدیمی
				var spd_mid: float = (player as CharacterBody2D).velocity.length()
				_record("dash locked-speed: %.0f px/s mid-dash (old code decayed to ~330)" % spd_mid,
						spd_mid > 1100.0)
				# تست دمیج — مصونیت را صفر کن و ضربه بزن
				player.set("invuln", 0.0)
				var game = root.get_node("/root/Game")
				var hp_before: float = 20.0
				game.hp = 20.0
				player.call("take_hit", 6.0)
				var hp_after: float = game.hp
				_record("damage: hp %.0f -> %.0f" % [hp_before, hp_after], hp_after < hp_before)
				# invuln را دستی بالا ببر و بگذار خودش کم شود
				player.set("invuln", 0.5)
				stage = "test_invuln_decay"
				frames = 0
		"test_invuln_decay":
			if frames == 40:
				var player = arena.get("player")
				var inv: float = player.get("invuln")
				_record("invuln decay: %.2f (must be < 0.4 = not stuck)" % inv, inv < 0.4)
				# تست پاداش کامبو — رسیدن به مilestone 15 باید سیگنال پاداش بدهد (قلب کنار شلغم می‌افتد؛
				# اگر خیلی نزدیک بیفتد همان لحظه جمع می‌شود — برای قطعیت، انتشار سیگنال را می‌شماریم)
				var game = root.get_node("/root/Game")
				_combo_rewards_seen = 0
				game.combo_reward.connect(func(_m: int) -> void: _combo_rewards_seen += 1)
				game.add_combo(15)
				frames = 0
				stage = "test_combo_reward"
		"test_combo_reward":
			if frames == 5:
				_record("combo reward: milestone 15 emitted reward signal ×%d" % _combo_rewards_seen,
						_combo_rewards_seen >= 1)
				# تست بند لش باس — باسِ پرتاب‌شده به ۳۰۰۰ پیکسلی باید فوراً کنار بازیکن برگردد
				# (۰.۵s وضعیت spawning بدون فیزیک است؛ بعدش فراخوان فوری)
				var pl = arena.get("player")
				_boss = arena.call("spawn_enemy", "boss_melon",
						(pl as Node2D).global_position + Vector2(3000, 0))
				frames = 0
				stage = "test_boss_leash"
		"test_boss_leash":
			if frames == 100:
				var pl = arena.get("player")
				var dist: float = _boss.global_position.distance_to((pl as Node2D).global_position)
				_record("boss leash: boss repositioned from 3000px, dist=%.0f (must be < 950)" % dist,
						dist < 950.0)
				_finish()
				return true
	return false

func _record(label: String, ok: bool) -> void:
	results.append("%s %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		fails += 1

func _finish() -> void:
	print("[TEST] ───── results ─────")
	for r in results:
		print("[TEST] ", r)
	print("[TEST] ", "ALL_OK" if fails == 0 else "FAILED=%d" % fails)
