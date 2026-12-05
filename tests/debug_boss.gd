extends SceneTree
# دیباگ باس موج ۱۰ — رفتار واقعی را ۲۵ ثانیه لاگ می‌کند
var main: Node = null
var frames := 0
var last_log := -99

func _initialize() -> void:
	var ms: PackedScene = load("res://scenes/main.tscn")
	main = ms.instantiate()
	root.add_child(main)

func _process(_delta: float) -> bool:
	frames += 1
	var arena = main.get("arena")
	if frames == 30 and arena == null:
		main.call("_start_game")
		return false
	if arena == null:
		return false
	if frames == 90:
		arena.call("start_wave", 10)
		print("[BOSSDBG] wave 10 started")
	if frames < 120:
		return false
	# از اینجا هر ۳۰ فریم (~۰.۵s) وضعیت
	var t := (frames - 120) * 0.018
	var game = root.get_node("/root/Game")
	var boss = null
	for e in get_nodes_in_group("enemies"):
		if e.get("is_boss"):
			boss = e
			break
	var player = arena.get("player")
	if boss != null and player != null and is_instance_valid(boss) and is_instance_valid(player):
		var d: float = (boss.global_position - player.global_position).length()
		var pat: String = str(boss.get("_pat_state"))
		var spd: float = (boss.get("velocity") as Vector2).length()
		if frames - last_log >= 60:
			last_log = frames
			print("[BOSSDBG] t=%.1fs dist=%.0f pat=%s spd=%.0f player_hp=%.1f state=%s" % [
				t, d, pat, spd, game.hp, game.state])
			# تهاجم: آیا باس به بازیکن نزدیک می‌شود؟
			boss.set("_boss_timer", 0.3)   # الگوها را فشرده کن تا همهٔ مسیرها اجرا شوند
	return frames > 1560   # ~۲۵ ثانیه
