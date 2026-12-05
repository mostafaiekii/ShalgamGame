extends Area2D
# ─────────────────────────────────────────────────────────────
#  گلوله — ۵ حالت: مستقیم/قوسی منفجره/بومرنگ/شعله/تار
#  انیمیشن: چرخش، پالس مقیاس، دنبالهٔ محو با گرادیان، درخشش کریتیکال
#  گلوله‌های دشمن: حلقهٔ هشدار قرمز قبل از اصابت + انفجار روی بازیکن
#  بهینه‌سازی: استخر گلوله — گلوله‌ها بعد از مرگ بازیافت می‌شوند
# ─────────────────────────────────────────────────────────────

const TearCloud := preload("res://scripts/tear_cloud.gd")

var mode := "straight"  # straight / lob / boomerang / flame / web
var dir := Vector2.RIGHT
var speed := 600.0
var dmg := 5.0
var crit := false
var max_dist := 400.0
var travelled := 0.0
var is_player_bullet := true
var alive := true
var arena: Node2D = null

# مشترک
var status := {}
var kb := Vector2.ZERO
var sprite: Sprite2D

# straight
var pierce := 0
var trail_color := Color(1, 1, 0.8)
var trail_t := 0.0
var spin_speed := 0.0   # سرعت چرخش گلوله

# lob
var lob_from := Vector2.ZERO
var lob_to := Vector2.ZERO
var lob_t := 0.0
var lob_T := 0.6
var lob_height := 90.0
var aoe := 100.0
var explode_color := Color(1.0, 0.6, 0.25)
var cloud := {}
var shake := 8.0

# boomerang
var b_phase := "out"
var b_owner: Node2D = null
var hit_set := {}

# flame
var flame_life := 0.32
var base_scale := Vector2.ONE
var pulse_t := 0.0
var _warned := false

func _ready() -> void:
        # سقف ایمنی گلوله — در موج‌های بالا انبوه گلوله فیزیکِ موبایل را می‌کشد
        if arena != null and is_instance_valid(arena) and arena.projectiles != null \
                        and arena.projectiles.get_child_count() > 240:
                queue_free()
                return
        collision_layer = 0
        collision_mask = 2 if is_player_bullet else 1
        var shape := CollisionShape2D.new()
        var c := CircleShape2D.new()
        c.radius = 8.0 if mode != "lob" else 12.0
        shape.shape = c
        add_child(shape)
        if sprite == null:
                sprite = Sprite2D.new()
                sprite.texture = load("res://assets/images/bullet_player.png" if is_player_bullet else "res://assets/images/bullet_enemy.png")
                add_child(sprite)
        body_entered.connect(_on_body)

# ───────── بازیافت (استخر گلوله) ─────────
func reset_for_reuse() -> void:
        # پاکسازی ویژوال‌های عمر قبلی
        for c in get_children():
                if c is Sprite2D or c is Line2D:
                        c.queue_free()
        sprite = null
        mode = "straight"
        dir = Vector2.RIGHT
        speed = 600.0
        dmg = 5.0
        crit = false
        max_dist = 400.0
        travelled = 0.0
        alive = true
        status = {}
        kb = Vector2.ZERO
        pierce = 0
        trail_color = Color(1, 1, 0.8)
        trail_t = 0.0
        spin_speed = 0.0
        b_phase = "out"
        b_owner = null
        hit_set = {}
        flame_life = 0.32
        base_scale = Vector2.ONE
        pulse_t = 0.0
        _warned = false
        lob_height = 90.0
        aoe = 100.0
        cloud = {}
        shake = 8.0
        visible = true
        set_physics_process(true)
        set_deferred("monitoring", true)

func _deactivate() -> void:
        alive = false
        visible = false
        set_physics_process(false)
        set_deferred("monitoring", false)
        if arena != null and is_instance_valid(arena) and arena.has_method("release_bullet"):
                arena.release_bullet(self)
        else:
                queue_free()

# ─────────────── سازنده‌ها ───────────────
func setup_straight(pos: Vector2, d: Vector2, dist: float, spd: float, damage: float, is_crit: bool,
                        tex_path: String, tcolor: Color, p_amount: int, knock: float, st: Dictionary) -> void:
        mode = "straight"
        position = pos
        dir = d.normalized()
        max_dist = dist
        speed = spd
        dmg = damage
        crit = is_crit
        pierce = p_amount
        kb = dir * maxf(20.0, knock)
        status = st
        trail_color = tcolor
        sprite = Sprite2D.new()
        sprite.texture = load(tex_path)
        add_child(sprite)
        sprite.rotation = dir.angle()
        spin_speed = 12.0
        if crit:
                sprite.scale = Vector2(1.3, 1.3)
                sprite.modulate = Color(1.2, 1.1, 0.7)
                # هالهٔ طلایی کریتیکال
                var glow := Sprite2D.new()
                glow.texture = load("res://assets/images/fx_ring.png")
                glow.scale = Vector2(0.16, 0.16)
                glow.modulate = Color(1.0, 0.85, 0.3, 0.55)
                sprite.add_child(glow)

func setup_lob(from: Vector2, to: Vector2, flight: float, damage: float, is_crit: bool,
                        aoe_r: float, knock: float, st: Dictionary, tex_path: String, ecolor: Color,
                        cloud_fx: Dictionary, shk: float) -> void:
        mode = "lob"
        position = from
        lob_from = from
        lob_to = to
        lob_T = flight
        lob_height = 70.0 + from.distance_to(to) * 0.10
        dmg = damage
        crit = is_crit
        aoe = aoe_r
        kb = Vector2.ZERO
        status = st
        explode_color = ecolor
        cloud = cloud_fx
        shake = shk
        sprite = Sprite2D.new()
        sprite.texture = load(tex_path)
        sprite.scale = Vector2(1.15, 1.15)
        add_child(sprite)

func setup_boomerang(pos: Vector2, d: Vector2, dist: float, spd: float, damage: float, is_crit: bool, tex_path: String) -> void:
        mode = "boomerang"
        position = pos
        dir = d.normalized()
        max_dist = dist
        speed = spd
        dmg = damage
        crit = is_crit
        sprite = Sprite2D.new()
        sprite.texture = load(tex_path)
        sprite.scale = Vector2(1.2, 1.2)
        add_child(sprite)

func setup_flame(pos: Vector2, d: Vector2, spd: float, damage: float, is_crit: bool, st: Dictionary, tex_path: String) -> void:
        mode = "flame"
        position = pos
        dir = d.normalized()
        speed = spd
        dmg = damage
        crit = is_crit
        status = st
        flame_life = randf_range(0.26, 0.38)
        sprite = Sprite2D.new()
        sprite.texture = load(tex_path)
        base_scale = Vector2(randf_range(0.8, 1.2), randf_range(0.8, 1.2))
        sprite.scale = base_scale
        sprite.rotation = dir.angle()
        add_child(sprite)

# تار عنکبوت — قوسی که بازیکن را کند می‌کند
func setup_web(from: Vector2, to: Vector2, damage: float) -> void:
        mode = "web"
        position = from
        lob_from = from
        lob_to = to
        lob_T = clampf(from.distance_to(to) / 420.0, 0.4, 1.0)
        lob_height = 40.0 + from.distance_to(to) * 0.05
        dmg = damage
        aoe = 0.0   # بدون انفجار — فقط کندی
        shake = 0.0
        sprite = Sprite2D.new()
        sprite.texture = load("res://assets/images/fx_web.png")
        sprite.scale = Vector2(1.4, 1.4)
        add_child(sprite)

func _physics_process(delta: float) -> void:
        if Game.state != "playing" or not alive:
                return
        match mode:
                "straight":
                        _tick_straight(delta)
                "lob":
                        _tick_lob(delta)
                "boomerang":
                        _tick_boomerang(delta)
                "flame":
                        _tick_flame(delta)
                "web":
                        _tick_lob(delta)
                _:
                        pass

func _tick_straight(delta: float) -> void:
        var step := dir * speed * delta
        position += step
        travelled += step.length()
        sprite.rotation += spin_speed * delta
        pulse_t += delta
        var pulse := 1.0 + sin(pulse_t * 30.0) * 0.08
        var base := Vector2(1.3, 1.3) if crit else Vector2.ONE
        sprite.scale = base * pulse
        # دنبالهٔ محو با گرادیان رنگی — هر ۰.۰۳ ثانیه یک شبح
        trail_t -= delta
        if trail_t <= 0.0:
                trail_t = 0.035
                var ghost_color: Color = trail_color
                if crit:
                        ghost_color = Color(1.2, 1.0, 0.5)
                FX.ghost(_fx_parent(), sprite.texture, position, sprite.rotation, sprite.scale * 0.9, ghost_color)
        if travelled > max_dist:
                FX.burst(_fx_parent(), position, trail_color, 3, 60.0, 0.2, 0.5, 20.0)
                _die_quiet()

func _tick_lob(delta: float) -> void:
        # گلولهٔ دشمن: حلقهٔ هشدار قرمز روی نقطهٔ فرود
        if not is_player_bullet and not _warned:
                _warned = true
                FX.warning_ring(_fx_parent(), lob_to, maxf(60.0, aoe * 0.8), lob_T,
                        Color(1.0, 0.3, 0.25, 0.8))
        lob_t += delta
        var k := clampf(lob_t / lob_T, 0.0, 1.0)
        position = lob_from.lerp(lob_to, k)
        sprite.position.y = -sin(PI * k) * lob_height
        sprite.rotation += 5.0 * delta
        sprite.modulate.a = 1.0
        if k >= 1.0:
                if mode == "web":
                        _web_land()
                else:
                        _explode()

func _tick_boomerang(delta: float) -> void:
        sprite.rotation += 16.0 * delta
        pulse_t += delta
        sprite.scale = Vector2(1.2, 1.2) * (1.0 + sin(pulse_t * 20.0) * 0.06)
        if b_phase == "out":
                var step := dir * speed * delta
                position += step
                travelled += step.length()
                FX.ghost(_fx_parent(), sprite.texture, position, sprite.rotation, sprite.scale * 0.85, Color(0.95, 0.85, 0.6))
                if travelled >= max_dist:
                        b_phase = "return"
                        hit_set.clear()
        else:
                var owner_node = _boomerang_owner()
                if owner_node == null:
                        _die_quiet()
                        return
                var to_owner: Vector2 = owner_node.global_position - global_position
                if to_owner.length() < 26.0:
                        _die_quiet()
                        return
                position += to_owner.normalized() * speed * 1.15 * delta
                FX.ghost(_fx_parent(), sprite.texture, position, sprite.rotation, sprite.scale * 0.85, Color(0.95, 0.85, 0.6))

func _boomerang_owner() -> Node2D:
        if b_owner == null or not is_instance_valid(b_owner):
                b_owner = get_tree().get_first_node_in_group("player")
        return b_owner

func _tick_flame(delta: float) -> void:
        flame_life -= delta
        pulse_t += delta
        speed = maxf(60.0, speed - 900.0 * delta)
        position += dir * speed * delta
        sprite.scale = base_scale * (1.0 + (0.38 - flame_life) * 1.6) * (1.0 + sin(pulse_t * 40.0) * 0.1)
        sprite.rotation = dir.angle() + sin(pulse_t * 25.0) * 0.3
        sprite.modulate.a = clampf(flame_life / 0.32, 0.0, 1.0)
        if randf() < 0.5:
                FX.ghost(_fx_parent(), sprite.texture, position, sprite.rotation, sprite.scale * 0.7,
                        Color(1.0, 0.6, 0.3, 0.5), 0.15)
        if flame_life <= 0.0:
                _die_quiet()

func _fx_parent() -> Node:
        if arena != null and is_instance_valid(arena):
                return arena.fx_layer
        return get_parent()

# ─────────────── برخورد ───────────────
func _on_body(body: Node2D) -> void:
        if not alive or Game.state != "playing":
                return
        if is_player_bullet:
                if not body.is_in_group("enemies"):
                        return
                match mode:
                        "straight":
                                _deactivate()
                                body.take_damage(dmg, crit, kb, status)
                                FX.spark_burst(_fx_parent(), global_position, trail_color, 5)
                        "boomerang":
                                var key: int = body.get_instance_id()
                                if hit_set.has(key):
                                        return
                                hit_set[key] = true
                                body.take_damage(dmg, crit, dir * 90.0, status)
                                FX.burst(_fx_parent(), global_position, trail_color, 4, 120.0, 0.25, 0.6)
                        "flame":
                                _deactivate()
                                body.take_damage(dmg, crit, dir * 30.0, status)
                        _:
                                pass
        else:
                if body.is_in_group("player"):
                        _deactivate()
                        if mode == "web":
                                body.apply_slow(0.5, 1.8)
                                FX.ghost(_fx_parent(), load("res://assets/images/fx_web.png"), body.global_position, 0.0, Vector2(1.6, 1.6), Color(1, 1, 1, 0.7), 0.6)
                                Sfx.play("web", -6.0)
                        body.take_hit(dmg)

# ─────────────── فرود تار ───────────────
func _web_land() -> void:
        _deactivate()
        # لکهٔ تار روی زمین — فقط افکت
        var web := Sprite2D.new()
        web.texture = load("res://assets/images/fx_web.png")
        web.position = lob_to
        web.scale = Vector2(1.8, 1.8)
        web.modulate = Color(1, 1, 1, 0.5)
        web.z_index = -5
        _fx_parent().add_child(web)
        var tw := web.create_tween()
        tw.tween_property(web, "modulate:a", 0.0, 1.4)
        tw.tween_callback(web.queue_free)
        FX.burst(_fx_parent(), lob_to, Color(0.92, 0.92, 1.0, 0.8), 6, 80.0, 0.3, 0.7)
        Sfx.play("web", -8.0)

# ─────────────── انفجار ───────────────
func _explode() -> void:
        var parent := _fx_parent()
        # گلولهٔ دشمن: هشدار حلقه + انفجار روی بازیکن
        if not is_player_bullet:
                Sfx.play("explosion", -3.0)
                FX.explosion(parent, lob_to, aoe, explode_color)
                if arena != null and is_instance_valid(arena) and shake > 0.0:
                        arena.shake(shake)
                var p = get_tree().get_first_node_in_group("player")
                if p != null:
                        var dist: float = p.global_position.distance_to(lob_to)
                        if dist < aoe * 0.75:
                                var falloff: float = clampf(1.0 - dist / (aoe * 0.9), 0.5, 1.0)
                                p.take_hit(dmg * falloff)
                _deactivate()
                return
        _deactivate()
        Sfx.play("explosion", -1.0)
        FX.explosion(parent, lob_to, aoe, explode_color)
        if arena != null and is_instance_valid(arena) and shake > 0.0:
                arena.shake(shake)
        if aoe > 130.0:
                FX.hit_stop(get_tree(), 0.06, 0.1)
        for e in get_tree().get_nodes_in_group("enemies"):
                if not e.alive or e.spawning:
                        continue
                var to_e: Vector2 = e.global_position - lob_to
                var dist: float = to_e.length()
                if dist > aoe + e.radius * 0.5:
                        continue
                var falloff: float = clampf(1.0 - dist / (aoe + e.radius), 0.45, 1.0)
                var push := to_e.normalized() * (kb.length() if kb.length() > 0.0 else 120.0) * falloff
                e.take_damage(dmg * falloff, crit, push, status)
        if not cloud.is_empty() and is_instance_valid(arena):
                var c = TearCloud.new()
                c.setup(aoe * 0.9, float(cloud.get("dps", 3.0)), float(cloud.get("dur", 3.0)), float(cloud.get("slow", 0.6)))
                c.position = lob_to
                arena.fx_layer.add_child(c)

func _die_quiet() -> void:
        _deactivate()
