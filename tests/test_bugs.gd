extends SceneTree
# ─────────────────────────────────────────────────────────────
#  تست اختصاصی باگ‌های گزارش‌شدهٔ کاربر (headless):
#  ۱) جوی‌استیک چپ → شلغم واقعاً حرکت کند
#  ۲) دَش → dash_cd شارژ ۳۰ ثانیه‌ای + سرعت زیاد
#  ۳) دمیج → خون کم شود + invuln تمام شود (نامیرا نباشد)
#  اجرا: godot --headless -s tests/test_bugs.gd
# ─────────────────────────────────────────────────────────────

var main: Node = null
var stage := "boot"
var frames := 0
var pos_start := Vector2.ZERO
var pos_mid := Vector2.ZERO
var _hearts_before := 0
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
				_record("dash: cd=%.0f speed=%.0f" % [cd, spd], cd > 25.0 and spd > 800.0)
				stage = "test_dash_decay"
				frames = 0
		"test_dash_decay":
			if frames == 30:
				var player = arena.get("player")
				var cd: float = player.get("dash_cd")
				_record("dash decay: cd=%.2f (must be < 30 = timer ticking)" % cd, cd < 29.9 and cd > 0.0)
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
				# تست پاداش کامبو — رسیدن به مilestone 15 باید قلب بیندازد
				var game = root.get_node("/root/Game")
				_hearts_before = 0
				for c in (arena.get("pickups") as Node).get_children():
					if c.get("kind") == "heart":
						_hearts_before += 1
				game.add_combo(15)
				frames = 0
				stage = "test_combo_reward"
		"test_combo_reward":
			if frames == 5:
				var hearts := 0
				for c in (arena.get("pickups") as Node).get_children():
					if c.get("kind") == "heart":
						hearts += 1
				_record("combo reward: hearts %d -> %d (milestone 15 drops a heart)" % [_hearts_before, hearts],
						hearts > _hearts_before)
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
