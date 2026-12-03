extends CharacterBody2D
# ─────────────────────────────────────────────────────────────
#  دستیار (Companion) — یک متحد کوچک که کنار شلغم می‌جنگه
#  انواع: تکه‌شلغم (شلیک مستقیم)، سیر کوچک (شعله)، هویج‌کوچک (تیر)
#  خودکار نزدیک‌ترین دشمن رو نشانه می‌گیره
# ─────────────────────────────────────────────────────────────

const Bullet := preload("res://scripts/bullet.gd")

var ctype := "sprout"   # sprout / garlic / carrot_mini
var cdef: Dictionary
var player: CharacterBody2D
var arena: Node2D
var sprite: Sprite2D
var shadow: Sprite2D
var cd := 0.0
var orbit_t := 0.0
var alive := true

const TYPES := {
	"sprout": {
		"name": "جوانهٔ شلغم", "desc": "دستیار کوچک که گلولهٔ مستقیم شلیک می‌کنه.",
		"mode": "straight", "dmg": 4.0, "cd": 1.0, "range_px": 360.0,
		"sprite": "res://assets/images/player.png", "tint": Color(0.6, 1.0, 0.5),
		"bullet_sprite": "res://assets/images/b_pepper.png",
		"bullet_speed": 580.0, "sound": "shoot_pepper",
		"trail_color": Color(0.6, 1.0, 0.5), "orbit_radius": 70.0, "scale": 0.22,
	},
	"garlic_mini": {
		"name": "سیر کوچک", "desc": "دستیار که شعلهٔ کوتاه‌برد می‌پاشه.",
		"mode": "flame", "dmg": 1.2, "cd": 0.1, "range_px": 180.0,
		"sprite": "res://assets/images/w_garlic.png", "tint": Color(1.0, 0.95, 0.7),
		"bullet_sprite": "res://assets/images/b_flame.png",
		"bullet_speed": 420.0, "sound": "flame",
		"trail_color": Color(1.0, 0.7, 0.3), "orbit_radius": 55.0, "scale": 0.18,
		"status": {"burn": {"dur": 1.0, "dps": 1.5}}, "status_chance": 0.4,
	},
	"carrot_mini": {
		"name": "هویج‌کوچک", "desc": "دستیار که تیر پرتاب می‌کنه و از دشمن‌ها عبور می‌کنه.",
		"mode": "straight", "dmg": 7.0, "cd": 1.5, "range_px": 460.0,
		"sprite": "res://assets/images/enemy_carrot.png", "tint": Color(1.0, 0.85, 0.5),
		"bullet_sprite": "res://assets/images/b_arrow.png",
		"bullet_speed": 700.0, "sound": "arrow", "pierce": 1,
		"trail_color": Color(1.0, 0.7, 0.3), "orbit_radius": 80.0, "scale": 0.2,
	},
}

func setup(type: String, p: CharacterBody2D) -> void:
	ctype = type
	cdef = TYPES[type]
	player = p

func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	add_to_group("companions")
	arena = player.arena

	shadow = Sprite2D.new()
	shadow.texture = load("res://assets/images/shadow.png")
	shadow.position = Vector2(0, 18)
	shadow.scale = Vector2(0.4, 0.3)
	shadow.modulate = Color(1, 1, 1, 0.5)
	add_child(shadow)

	sprite = Sprite2D.new()
	sprite.texture = load(cdef["sprite"])
	sprite.scale = Vector2(cdef["scale"], cdef["scale"])
	sprite.modulate = cdef["tint"]
	sprite.position = Vector2(0, -4)
	add_child(sprite)

	# ظاهرشدن با پاف کوچک
	modulate.a = 0.0
	scale = Vector2(0.5, 0.5)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.3)
	tw.tween_property(self, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _physics_process(delta: float) -> void:
	if not alive or Game.state != "playing":
		return
	if player == null or not is_instance_valid(player):
		queue_free()
		return
	# حرکت مداری دور بازیکن
	orbit_t += delta * 1.5
	var orbit_r: float = cdef["orbit_radius"]
	var orbit_pos := player.global_position + Vector2(cos(orbit_t), sin(orbit_t * 0.8)) * orbit_r
	global_position = global_position.move_toward(orbit_pos, 180.0 * delta)
	# باب کوچک
	sprite.position.y = -4 + sin(orbit_t * 4.0) * 2.0

	cd -= delta
	if cd > 0.0:
		return
	var target := _nearest_enemy()
	if target == null:
		return
	var w_range: float = cdef["range_px"]
	if global_position.distance_to(target.global_position) > w_range + target.radius:
		return
	_fire(target)

func _nearest_enemy() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.alive or e.spawning:
			continue
		var d: float = global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best

func _fire(target: Node2D) -> void:
	cd = Game.cooldown_scaled(cdef["cd"])
	var dir: Vector2 = (target.global_position - global_position).normalized()
	var dmg_info: Array = Game.weapon_damage(cdef["dmg"], 1)
	Sfx.play(cdef.get("sound", "shoot"), -6.0)   # کم‌صدا
	match cdef["mode"]:
		"straight":
			var pierce: int = int(cdef.get("pierce", 0))
			var status := _roll_status()
			var b = Bullet.new()
			b.setup_straight(global_position + dir * 16.0, dir,
				Game.range_scaled(cdef["range_px"]), cdef["bullet_speed"],
				dmg_info[0], dmg_info[1], cdef["bullet_sprite"],
				cdef.get("trail_color", Color(1,1,0.8)), pierce, 50.0, status)
			b.is_player_bullet = true
			b.arena = arena
			arena.projectiles.add_child(b)
		"flame":
			var cone: float = 0.2
			var status := _roll_status()
			for i in 1:
				var ang := dir.angle() + randf_range(-cone, cone)
				var b = Bullet.new()
				b.setup_flame(global_position + dir * 14.0,
					Vector2.from_angle(ang), cdef["bullet_speed"] * randf_range(0.8, 1.0),
					dmg_info[0], dmg_info[1], status, cdef["bullet_sprite"])
				b.is_player_bullet = true
				b.arena = arena
				arena.projectiles.add_child(b)
	# جرقهٔ کوچک دهانه
	if arena != null and is_instance_valid(arena):
		FX.spark_burst(arena.fx_layer, global_position + dir * 18.0,
			cdef.get("trail_color", Color(1,1,0.7)), 3)

func _roll_status() -> Dictionary:
	var st: Dictionary = cdef.get("status", {})
	if st.is_empty():
		return {}
	if randf() > float(cdef.get("status_chance", 1.0)):
		return {}
	return st

func die() -> void:
	alive = false
	if arena != null and is_instance_valid(arena):
		FX.burst(arena.fx_layer, global_position, cdef["tint"], 8, 120.0, 0.4, 0.7, 60.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(0.1, 0.1), 0.25)
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(queue_free)
