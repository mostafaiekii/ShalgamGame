extends Node2D
# ابر اشک پیاز — ناحیه‌ای که دشمن‌ها را کند می‌کند و آسیب پیوسته می‌زند

const EnemyScript := preload("res://scripts/enemy.gd")

var radius := 105.0
var dps := 3.0
var dur := 3.0
var slow_factor := 0.6
var _tick := 0.0
var _life := 0.0

func setup(r: float, damage_per_sec: float, duration: float, slow: float) -> void:
	radius = r
	dps = damage_per_sec
	dur = duration
	slow_factor = slow

func _ready() -> void:
	# ابر محو
	var body := Sprite2D.new()
	body.texture = preload("res://assets/images/fx_flash.png")
	body.scale = Vector2(radius / 96.0, radius / 96.0 * 0.8)
	body.modulate = Color(0.55, 0.75, 1.0, 0.4)
	add_child(body)
	var tw := body.create_tween()
	tw.tween_property(body, "modulate:a", 0.12, dur * 0.8)
	# قطره‌های اشک پیوسته
	var p := CPUParticles2D.new()
	p.texture = preload("res://assets/images/fx_tear.png")
	p.amount = 14
	p.lifetime = 0.9
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = radius * 0.75
	p.direction = Vector2.UP
	p.spread = 40.0
	p.gravity = Vector2(0, 220)
	p.initial_velocity_min = -30.0
	p.initial_velocity_max = 30.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	p.color = Color(1, 1, 1, 0.85)
	add_child(p)
	p.emitting = true
	Sfx.play("tears", -4.0)
	# محو و حذف در پایان
	var tw2 := create_tween()
	tw2.tween_interval(dur - 0.5)
	tw2.tween_property(self, "modulate:a", 0.0, 0.5)
	tw2.tween_callback(queue_free)

func _physics_process(delta: float) -> void:
	if Game.state != "playing":
		return
	_life += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.5
		for e in get_tree().get_nodes_in_group("enemies"):
			if not e.alive or e.spawning:
				continue
			if e.global_position.distance_to(global_position) <= radius + e.radius * 0.4:
				e.take_damage(dps * 0.5, false, Vector2.ZERO)
				e.apply_status({"slow": {"dur": 1.2, "factor": slow_factor}})
