extends CharacterBody2D
# ─────────────────────────────────────────────────────────────
#  دشمن — تعقیب بازیکن، آسیب تماسی، سیستم وضعیت (سوختگی/کندی/گیجی)
#  انواع جدید: موش دزد (فیروزه می‌دزدد)، ملخ، حلزون زره‌پوش، عنکبوت تارباف
#  باس‌ها: هر ۱۰ موج یک باس با الگوهای متفاوت
#  (کوبش / شارژ / شعاعی / احضار / لیزر / شهاب / تلپورت) + خشم
#  نوار خون دشمن زیر ضربه — کاملاً انیمیشنی
# ─────────────────────────────────────────────────────────────

const Bullet := preload("res://scripts/bullet.gd")
const DamageNumber := preload("res://scripts/damage_number.gd")

const SPLAT_COLOR := {
        "worm": Color(0.95, 0.85, 0.4),
        "mushroom": Color(0.88, 0.32, 0.34),
        "carrot": Color(1.0, 0.6, 0.2),
        "fly": Color(0.6, 0.95, 0.4),
        "beetle": Color(0.65, 0.45, 0.3),
        "bean": Color(0.55, 0.85, 0.35),
        "charger": Color(1.0, 0.45, 0.3),
        "bomber": Color(0.6, 0.6, 0.65),
        "sniper": Color(0.75, 0.45, 0.95),
        "summoner": Color(0.7, 0.4, 1.0),
        "rat": Color(0.8, 0.78, 0.8),
        "locust": Color(0.65, 0.85, 0.4),
        "snail": Color(0.85, 0.6, 0.4),
        "spider": Color(0.45, 0.35, 0.6),
}

var etype := "worm"
var edef: Dictionary
var is_boss := false
# بند لش باس — دشمنِ باید-کشته‌شون هرگز از دید بازیکن گم نمی‌شود (باگ موج ۱۰)
const BOSS_LEASH := 620.0    # در زوم ۰.۵ همیشه داخل کادر دید است
const BOSS_RECALL := 950.0   # farther than this → فراخوان فوری کنار بازیکن
var max_hp := 10.0
var hp := 10.0
var dmg := 3.0
var speed := 150.0
var radius := 22.0
var alive := true
var spawning := true
var elite := false
var affix := ""   # افزودن نخبه: swift/bulky/burning/shielded/vampiric
var _is_split_child := false   # فرزند split — دیگه split نمی‌کنه
var _bomber_exploded := false

# وضعیت‌های هوش مصنوعی مخصوص (شارژر/تک‌تیرانداز/احضارگر/سارق/تارباف)
var _ai_state := "chase"
var _state_t := 0.0
var _dash_dir := Vector2.ZERO
var _dash_cd := 1.5
var _aim_t := 0.0
var _aim_cd := 1.5
var _laser: Line2D = null
var _summon_cd := 3.0
var _cast_t := 0.0
var _web_cd := 2.0

# موش دزد
var _stolen_pickup: Node2D = null
var _fleeing := false
var _rat_life := 0.0

# وضعیت‌ها
var burn_t := 0.0
var burn_dps := 0.0
var burn_tick_t := 0.0
var slow_t := 0.0
var slow_f := 1.0
var stun_t := 0.0

var _contact_cd := 0.0
var _fire_cd := 2.0
var _flash_t := 0.0
var _kb := Vector2.ZERO
var _sprite: Sprite2D
var _shadow: Sprite2D
var _base_sprite_scale := Vector2.ONE
var _walk_t := 0.0
var _elite_ring: Node2D = null
var arena: Node2D

# نوار خون دشمن
var _hp_bg: Line2D = null
var _hp_fg: Line2D = null
var _hp_show_t := 0.0

# باس — سیستم الگو
var _boss_timer := 3.0
var _minion_timer := 6.0
var _charging := false
var _charge_t := 0.0
var _charge_dir := Vector2.ZERO
var _enraged := false
var _last_stomp_pos := Vector2.ZERO
var _patterns: Array = []
var _pat_i := 0
var _pat_state := "idle"
var _laser_sweep: Line2D = null
var _laser_glow: Line2D = null
var _laser_ang := 0.0
var _laser_t := 0.0
var _slam_target := Vector2.ZERO
var _slam_start := Vector2.ZERO
var _boss_name := "باس"

func setup(type: String, wave: int, is_elite := false) -> void:
        etype = type
        edef = Game.BOSSES[type] if Game.BOSSES.has(type) else Game.ENEMIES[type]
        is_boss = edef.has("boss")
        elite = is_elite and not is_boss
        if is_boss:
                _setup_boss(wave)
                return
        # اصلاح‌گر موج + ضریب سختی بازی — دشمنان قوی‌تر (۳.۰ رشد جون در هر موج)
        var mod_def: Dictionary = WaveMod.get_def(WaveMod.for_wave(wave))
        var hp_mul := (1.0 + 0.30 * (wave - 1)) * float(mod_def["hp_mul"]) * Game.difficulty
        var dmg_mul := (1.0 + 0.13 * (wave - 1)) * Game.difficulty
        max_hp = edef["hp"] * hp_mul * (2.1 if elite else 1.0)
        hp = max_hp
        dmg = edef["dmg"] * dmg_mul * (1.7 if elite else 1.0)
        speed = edef["speed"] * (1.0 + 0.009 * wave) * float(mod_def.get("speed_mul", 1.0))
        radius = edef["radius"]
        # افزودن نخبه — هر نخبه یک ویژگی تصادفی می‌گیره
        if elite:
                var pool := ["swift", "bulky", "burning", "shielded", "vampiric"]
                affix = pool[randi() % pool.size()]
                match affix:
                        "swift": speed *= 1.45
                        "bulky": max_hp *= 1.7
                        "vampiric": max_hp *= 1.15
                        "burning": pass
                        "shielded": pass
                hp = max_hp

func _setup_boss(wave: int) -> void:
        var decade := maxf(1.0, wave / 10.0)
        # جان باس: رشد خطی با دهه — موج ۱۰۰ سخت‌تر از یک باس معمولی
        var final_mul := 1.2 if wave == 100 else 1.0
        max_hp = 2400.0 * decade * final_mul * Game.difficulty
        hp = max_hp
        dmg = (edef["dmg"] + wave * 0.25) * Game.difficulty
        speed = edef["speed"] * (1.0 + 0.002 * wave)
        radius = edef["radius"]
        _patterns = edef.get("patterns", ["radial"])
        _boss_name = edef.get("name", "باس")

func _ready() -> void:
        collision_layer = 2
        collision_mask = 8
        add_to_group("enemies")
        var shape := CollisionShape2D.new()
        var c := CircleShape2D.new()
        c.radius = radius
        shape.shape = c
        add_child(shape)

        _shadow = Sprite2D.new()
        _shadow.texture = load("res://assets/images/shadow.png")
        _shadow.position = Vector2(0, radius * 0.85)
        _shadow.scale = Vector2(radius / 55.0, radius / 90.0)
        add_child(_shadow)

        _sprite = Sprite2D.new()
        _sprite.texture = load(edef["sprite"])
        _base_sprite_scale = Vector2(edef["sprite_scale"], edef["sprite_scale"])
        _sprite.scale = _base_sprite_scale
        _sprite.position = Vector2(0, -radius * 0.35)
        if edef.has("tint"):
                _sprite.modulate = edef["tint"]
        add_child(_sprite)

        if elite:
                radius *= 1.25
                var aura_col := Color(1.0, 0.4, 0.3)
                match affix:
                        "swift": aura_col = Color(0.4, 1.0, 0.6)
                        "bulky": aura_col = Color(1.0, 0.8, 0.3)
                        "burning": aura_col = Color(1.0, 0.45, 0.2)
                        "shielded": aura_col = Color(0.5, 0.8, 1.0)
                        "vampiric": aura_col = Color(0.85, 0.3, 0.5)
                _elite_ring = Anim.elite_aura(self, radius * 1.4, aura_col)

        if is_boss:
                _make_hp_bar()
                var cb := func(): spawning = false
                get_tree().create_timer(0.5).timeout.connect(cb)
        else:
                # ظاهر شدن با پاف گرد و غبار
                Anim.spawn_pop(self, _sprite, _base_sprite_scale)
                var cb := func(): spawning = false
                get_tree().create_timer(0.36).timeout.connect(cb)
                if arena != null and is_instance_valid(arena):
                        FX.puff(arena.fx_layer, global_position, Color(0.8, 0.75, 0.65, 0.7), 6)

# ───────── نوار خون کوچک بالای دشمن ─────────
func _make_hp_bar() -> void:
        _hp_bg = Line2D.new()
        _hp_bg.width = 7.0
        _hp_bg.default_color = Color(0.08, 0.08, 0.1, 0.85)
        _hp_bg.points = PackedVector2Array([Vector2(-radius, -radius - 16), Vector2(radius, -radius - 16)])
        _hp_bg.visible = false
        add_child(_hp_bg)
        _hp_fg = Line2D.new()
        _hp_fg.width = 4.0
        _hp_fg.default_color = Color(0.4, 1.0, 0.45)
        _hp_fg.points = PackedVector2Array([Vector2(-radius, -radius - 16), Vector2(radius, -radius - 16)])
        _hp_fg.visible = false
        add_child(_hp_fg)

func _update_hp_bar() -> void:
        if _hp_fg == null:
                return
        var ratio := clampf(hp / max_hp, 0.0, 1.0)
        _hp_fg.default_color = Color(0.4, 1.0, 0.45).lerp(Color(1.0, 0.3, 0.25), 1.0 - ratio)
        var half := radius * ratio
        _hp_fg.points = PackedVector2Array([Vector2(-radius, -radius - 16), Vector2(-radius + half * 2.0, -radius - 16)])
        _hp_bg.visible = true
        _hp_fg.visible = true
        _hp_show_t = 1.6

func _fade_hp_bar(delta: float) -> void:
        if _hp_show_t > 0.0 and not is_boss:
                _hp_show_t -= delta
                if _hp_show_t <= 0.0:
                        if is_instance_valid(_hp_bg): _hp_bg.visible = false
                        if is_instance_valid(_hp_fg): _hp_fg.visible = false

func apply_status(st: Dictionary) -> void:
        if not alive:
                return
        var boss_mul := 0.3 if is_boss else 1.0
        if st.has("burn"):
                var b: Dictionary = st["burn"]
                burn_t = maxf(burn_t, float(b.get("dur", 1.5)) * boss_mul)
                burn_dps = maxf(burn_dps, float(b.get("dps", 2.0)))
                burn_tick_t = 0.0
        if st.has("slow"):
                var s: Dictionary = st["slow"]
                slow_t = maxf(slow_t, float(s.get("dur", 1.5)) * boss_mul)
                slow_f = float(s.get("factor", 0.6))
        if st.has("stun"):
                var u: Dictionary = st["stun"]
                stun_t = maxf(stun_t, float(u.get("dur", 0.7)) * boss_mul)
                Sfx.play("stun", -4.0)
                FX.stars(_fx_parent(), global_position + Vector2(0, -radius - 10))

func _fx_parent() -> Node:
        if arena != null and is_instance_valid(arena):
                return arena.fx_layer
        return get_parent()

func _physics_process(delta: float) -> void:
        if Game.state != "playing" or not alive:
                return
        if spawning:
                return
        var player = get_tree().get_first_node_in_group("player")
        if player == null:
                return

        _tick_statuses(delta)
        _fade_hp_bar(delta)
        _contact_cd -= delta
        _flash_t -= delta
        _walk_t += delta

        var to_player: Vector2 = player.global_position - global_position
        var dist := to_player.length()
        var move := Vector2.ZERO

        if stun_t > 0.0:
                velocity = Vector2.ZERO
                _kb = _kb.move_toward(Vector2.ZERO, 900.0 * delta)
                velocity += _kb
                move_and_slide()
                _update_look()
                return

        if is_boss:
                _boss_ai(delta, player, to_player, dist)
                move = velocity
        elif edef.get("thief", false):
                _rat_ai(delta, player, to_player, dist)
                move = velocity
        elif edef.get("weaver", false):
                _spider_ai(delta, player, to_player, dist)
                move = velocity
        elif edef.get("ranged", false) and not edef.get("sniper", false):
                var stop: float = edef["stop_dist"]
                if dist > stop + 40:
                        move = to_player.normalized() * speed * slow_f
                elif dist < stop - 60:
                        move = -to_player.normalized() * speed * slow_f * 0.8
                else:
                        move = to_player.normalized().orthogonal() * speed * slow_f * 0.4
                _fire_cd -= delta
                if _fire_cd <= 0.0 and dist < edef["fire_range"]:
                        _fire_cd = edef["fire_cd"]
                        _shoot_player(player)
        elif edef.get("sniper", false):
                _sniper_ai(delta, player, to_player, dist)
                move = velocity
        elif edef.get("charger", false):
                _charger_ai(delta, player, to_player, dist)
                move = velocity
        elif edef.get("bomber", false):
                _bomber_ai(delta, player, to_player, dist)
                move = velocity
        elif edef.get("summoner", false):
                _summoner_ai(delta, player, to_player, dist)
                move = velocity
        elif edef.get("erratic", false):
                # مگس/ملخ: حرکت زیگزاگ سریع به سمت بازیکن
                var base_dir := to_player.normalized()
                var perp := base_dir.orthogonal()
                var wobble := sin(_walk_t * 8.0 + get_instance_id()) * 0.8
                move = (base_dir + perp * wobble).normalized() * speed * slow_f
        else:
                move = to_player.normalized() * speed * slow_f

        if _charging:
                _charge_t -= delta
                velocity = _charge_dir * 520.0
                if global_position.distance_to(_last_stomp_pos) > 60.0:
                        _last_stomp_pos = global_position
                        if arena != null and is_instance_valid(arena):
                                Anim.footstep_dust(arena.fx_layer, global_position + Vector2(0, radius * 0.7),
                                        Color(0.6, 0.5, 0.4, 0.8))
                                arena.shake(3.0)
                if _charge_t <= 0.0:
                        _charging = false
                        # پایان شارژ = پایان الگو — وگرنه باس در charge_go با سرعت کهنه گیر می‌کند
                        if _pat_state == "charge_go":
                                _end_pattern()
        else:
                velocity = move + _kb
        _kb = _kb.move_toward(Vector2.ZERO, 900.0 * delta)
        move_and_slide()   # نقشهٔ بی‌نهایت — بدون محدوده

        # فراخوان باس — اگر به هر دلیل (شارژ/پرانش/عقب‌ماندگی) خیلی دور شد، کنار بازیکن برمی‌گردد
        if is_boss and player != null and is_instance_valid(player):
                var pd: Vector2 = global_position - player.global_position
                if pd.length() > BOSS_RECALL:
                        global_position = player.global_position + pd.normalized() * BOSS_LEASH
                        FX.teleport_poof(_fx_parent(), global_position, Color(0.6, 0.45, 1.0, 0.8))
                        Sfx.play("zap", -6.0)

        # آسیب تماسی — با فاصلهٔ پس از حرکت (فاصلهٔ کهنهٔ قبل از حرکت ضربه‌ها را جا می‌گذاشت)
        var contact: float = radius + 34.0
        var post_dist: float = global_position.distance_to(player.global_position) \
                if player != null and is_instance_valid(player) else INF
        if alive and post_dist < contact and _contact_cd <= 0.0 and not _charging \
                        and not edef.get("bomber", false) and not edef.get("thief", false):
                _contact_cd = 0.8
                player.take_hit(dmg)
                if edef.get("weaver", false):
                        player.apply_slow(0.55, 1.5)
                if elite and affix == "vampiric":
                        hp = minf(max_hp, hp + 2.0)
                        _update_hp_bar()
                var tw := create_tween()
                tw.tween_property(_sprite, "scale", _base_sprite_scale * 1.18, 0.08)
                tw.tween_property(_sprite, "scale", _base_sprite_scale, 0.16)

        _update_look()

func _tick_statuses(delta: float) -> void:
        # سوختگی — تیک هر ۰.۴ ثانیه با عدد نارنجی
        if burn_t > 0.0:
                burn_t -= delta
                burn_tick_t -= delta
                if burn_tick_t <= 0.0:
                        burn_tick_t = 0.4
                        var amount := burn_dps * 0.4
                        hp -= amount
                        _spawn_number(Game.fa_num(int(ceil(amount))), Color(1.0, 0.55, 0.25), false, "burn")
                        _update_hp_bar()
                        FX.burst(_fx_parent(), global_position + Vector2(randf_range(-10, 10), -radius * 0.4),
                                Color(1.0, 0.5, 0.2), 3, 90.0, 0.35, 0.6, -140.0)
                        if hp <= 0.0:
                                _die()
                                return
        else:
                burn_dps = 0.0
        if slow_t > 0.0:
                slow_t -= delta
                if slow_t <= 0.0:
                        slow_f = 1.0
        if stun_t > 0.0:
                stun_t -= delta

# ─────────────── موش دزد: فیروزه می‌دزدد و فرار می‌کند! ───────────────
func _rat_ai(delta: float, player: Node2D, to_player: Vector2, dist: float) -> void:
        _rat_life += delta
        # عمر موش: بعد از ۱۲ ثانیه خودش فرار می‌کند
        if not _fleeing and _rat_life > 12.0:
                _start_flee()
        if _fleeing:
                # فرار از بازیکن — دورتر از ۱۴۰۰ پیکسل محو می‌شود
                velocity = -to_player.normalized() * speed * 1.2
                if dist > 1400.0:
                        _rat_escape()
                return
        # دنبال نزدیک‌ترین فیروزهٔ آزاد
        var target_pickup: Node2D = null
        if _stolen_pickup == null:
                var best_d := 420.0
                for p in get_tree().get_nodes_in_group("pickups"):
                        if is_instance_valid(p) and not p.stolen and p.kind == "material":
                                var d: float = global_position.distance_to(p.global_position)
                                if d < best_d:
                                        best_d = d
                                        target_pickup = p
                if target_pickup != null:
                        target_pickup.stolen = true
                        _stolen_pickup = target_pickup
                        Sfx.play("squeak", -6.0)
        if _stolen_pickup != null and is_instance_valid(_stolen_pickup):
                # فیروزه با موش حرکت می‌کند
                _stolen_pickup.global_position = global_position + Vector2(0, -6)
                velocity = -to_player.normalized() * speed   # دور از بازیکن
        else:
                _stolen_pickup = null
                velocity = to_player.normalized() * speed * 0.9

func _start_flee() -> void:
        _fleeing = true
        Sfx.play("squeak", -4.0)
        if _stolen_pickup != null and is_instance_valid(_stolen_pickup):
                _stolen_pickup.stolen = true   # با خودش می‌برد

func _rat_escape() -> void:
        # موش با غنیمت فرار کرد — فیروزه‌ها از بین می‌روند
        if _stolen_pickup != null and is_instance_valid(_stolen_pickup):
                _stolen_pickup.queue_free()
        alive = false
        FX.puff(_fx_parent(), global_position, Color(0.8, 0.78, 0.8, 0.6), 5)
        remove_from_group("enemies")
        queue_free()

# ─────────────── عنکبوت: تعقیب + پرتاب تار کندکننده ───────────────
func _spider_ai(delta: float, player: Node2D, to_player: Vector2, dist: float) -> void:
        _web_cd -= delta
        if dist < 330.0 and _web_cd <= 0.0:
                _web_cd = 3.2
                var b = Bullet.new()
                b.setup_web(global_position, player.global_position, dmg * 0.6)
                b.is_player_bullet = false
                b.arena = arena
                arena.projectiles.add_child(b)
                Sfx.play("web", -4.0)
        if dist > 260.0:
                velocity = to_player.normalized() * speed * slow_f
        else:
                velocity = to_player.normalized().orthogonal() * speed * slow_f * 0.5

# ─────────────── شارژر: تعقیب → ویندآپ (هشدار) → شارژ → ریکاوری ───────────────
func _charger_ai(delta: float, player: Node2D, to_player: Vector2, dist: float) -> void:
        _dash_cd -= delta
        match _ai_state:
                "chase":
                        velocity = to_player.normalized() * speed * slow_f
                        if dist < 320.0 and _dash_cd <= 0.0:
                                _ai_state = "windup"
                                _state_t = 0.5
                "windup":
                        velocity = Vector2.ZERO
                        _state_t -= delta
                        if _state_t <= 0.0:
                                _ai_state = "dashing"
                                _state_t = 0.42
                                _dash_dir = to_player.normalized()
                                Sfx.play("roar", -12.0)
                "dashing":
                        _state_t -= delta
                        velocity = _dash_dir * 560.0
                        if randf() < 0.4 and arena != null and is_instance_valid(arena):
                                Anim.footstep_dust(arena.fx_layer, global_position + Vector2(0, radius * 0.6), Color(0.7, 0.45, 0.4, 0.6))
                        if _state_t <= 0.0:
                                _ai_state = "recover"
                                _state_t = 0.6
                                _dash_cd = randf_range(2.2, 3.2)
                "recover":
                        _state_t -= delta
                        velocity = velocity.move_toward(Vector2.ZERO, 600.0 * delta)
                        if _state_t <= 0.0:
                                _ai_state = "chase"

# ─────────────── بمب‌گذار: هجوم سریع و انفجار کنار بازیکن ───────────────
func _bomber_ai(delta: float, player: Node2D, to_player: Vector2, dist: float) -> void:
        velocity = to_player.normalized() * speed * 1.15 * slow_f
        if dist < radius + 42.0:
                _bomber_trigger()
                _die()

# انفجار بمب‌گذار — فقط افکت + آسیب بازیکن
func _bomber_trigger() -> void:
        if _bomber_exploded:
                return
        _bomber_exploded = true
        Sfx.play("explosion", -2.0)
        FX.explosion(_fx_parent(), global_position, 130.0, Color(1.0, 0.55, 0.2))
        if arena != null and is_instance_valid(arena):
                arena.shake(9.0)
        var p = get_tree().get_first_node_in_group("player")
        if p != null and global_position.distance_to(p.global_position) < 160.0:
                p.take_hit(dmg)

# ─────────────── تک‌تیرانداز: فاصله نگه‌داشتن + لیزر نشانه + تیر دقیق ───────────────
func _sniper_ai(delta: float, player: Node2D, to_player: Vector2, dist: float) -> void:
        _aim_cd -= delta
        var min_d := 400.0
        var max_d := 560.0
        if _ai_state == "aiming":
                _aim_t -= delta
                velocity = Vector2.ZERO
                _update_laser(player)
                if _aim_t <= 0.0:
                        _fire_sniper(player)
                        _clear_laser()
                        _ai_state = "chase"
                        _aim_cd = randf_range(2.6, 3.8)
                return
        if dist < min_d - 40.0:
                velocity = -to_player.normalized() * speed * slow_f
        elif dist > max_d + 40.0:
                velocity = to_player.normalized() * speed * slow_f * 0.7
        else:
                velocity = to_player.normalized().orthogonal() * speed * slow_f * 0.4 * signf(sin(_walk_t * 1.2))
        if _aim_cd <= 0.0 and dist < 640.0 and dist > 220.0:
                _ai_state = "aiming"
                _aim_t = 1.1
                _make_laser()

func _make_laser() -> void:
        if _laser != null and is_instance_valid(_laser):
                return
        _laser = Line2D.new()
        _laser.width = 2.5
        _laser.default_color = Color(1.0, 0.3, 0.3, 0.55)
        _laser.joint_mode = Line2D.LINE_JOINT_ROUND
        _fx_parent().add_child(_laser)

func _update_laser(player: Node2D) -> void:
        if _laser == null or not is_instance_valid(_laser):
                return
        var blink := 0.5 + 0.35 * sin(Time.get_ticks_msec() * 0.02)
        _laser.default_color = Color(1.0, 0.25, 0.2, blink)
        _laser.points = PackedVector2Array([global_position, player.global_position])

func _clear_laser() -> void:
        if _laser != null and is_instance_valid(_laser):
                _laser.queue_free()
        _laser = null

func _fire_sniper(player: Node2D) -> void:
        var dir: Vector2 = (player.global_position - global_position).normalized()
        var b = Bullet.new()
        b.setup_straight(global_position + dir * (radius + 10.0), dir, 900.0, 640.0,
                dmg, false, "res://assets/images/bullet_enemy.png", Color(0.8, 0.5, 1.0), 0, 60.0, {})
        b.is_player_bullet = false
        b.arena = arena
        arena.projectiles.add_child(b)
        FX.spark_burst(_fx_parent(), global_position + dir * (radius + 14.0), Color(0.9, 0.5, 1.0), 6)

# شلیک هویج کمان‌دار — به سمت بازیکن
func _shoot_player(player: Node2D) -> void:
        var dir: Vector2 = (player.global_position - global_position).normalized()
        var b = Bullet.new()
        b.setup_straight(global_position + dir * (radius + 10.0), dir, 800.0, edef["bullet_speed"],
                dmg, false, "res://assets/images/bullet_enemy.png", Color(0, 0, 0, 0), 0, 0.0, {})
        b.is_player_bullet = false
        b.arena = arena
        arena.projectiles.add_child(b)
        FX.spark_burst(_fx_parent(), global_position + dir * (radius + 14.0), Color(1.0, 0.7, 0.3), 4)

# ─────────────── احضارگر: دوره‌ای دشمن کوچک احضار می‌کند ───────────────
func _summoner_ai(delta: float, player: Node2D, to_player: Vector2, dist: float) -> void:
        _summon_cd -= delta
        if _cast_t > 0.0:
                _cast_t -= delta
                velocity = Vector2.ZERO
                if randf() < 0.35:
                        FX.burst(_fx_parent(), global_position + Vector2(randf_range(-20, 20), -radius * 0.5),
                                Color(0.75, 0.4, 1.0), 2, 70.0, 0.45, 0.6, -80.0)
                if _cast_t <= 0.0:
                        _do_summon()
                return
        if _summon_cd <= 0.0 and dist < 640.0:
                if arena != null and is_instance_valid(arena) and arena.alive_enemies() < 50:
                        _cast_t = 0.8
                        _summon_cd = randf_range(6.5, 8.5)
                        Sfx.play("stun", -10.0)
                        FX.shockwave(_fx_parent(), global_position, 70.0, Color(0.75, 0.4, 1.0, 0.7), 0.5)
                else:
                        _summon_cd = 2.0
                return
        if dist < 260.0:
                velocity = -to_player.normalized() * speed * slow_f
        else:
                velocity = to_player.normalized() * speed * slow_f * 0.6

func _do_summon() -> void:
        if arena == null or not is_instance_valid(arena):
                return
        var t := "fly" if Game.wave >= 8 else "worm"
        for i in 2:
                var pos := global_position + Vector2(randf_range(-70, 70), randf_range(-70, 70))
                arena.spawn_enemy(t, pos)
        FX.shockwave(_fx_parent(), global_position, 110.0, Color(0.75, 0.4, 1.0, 0.85), 0.45)

# ═══════════════════════ باس — سیستم الگوها ═══════════════════════
func _boss_ai(delta: float, player: Node2D, to_player: Vector2, dist: float) -> void:
        # خشم زیر ۳۵٪ جان — الگوها تندتر و سرعت بیشتر
        if not _enraged and hp < max_hp * 0.35:
                _enraged = true
                speed *= 1.3
                Sfx.play("roar", 0.0)
                if arena != null:
                        arena.shake(14.0)
                        FX.burst(arena.fx_layer, global_position, Color(1.0, 0.3, 0.2), 20, 260.0, 0.6, 1.2)
                        FX.shockwave(arena.fx_layer, global_position, 200.0, Color(1.0, 0.4, 0.2, 0.8), 0.5)
        # احضار دوره‌ای مستقل از الگو
        _minion_timer -= delta
        if _minion_timer <= 0.0:
                _minion_timer = randf_range(6.5, 8.5) if not _enraged else randf_range(4.5, 6.0)
                var m: String = edef.get("minion", "worm")
                for i in 2:
                        arena.spawn_enemy(m, global_position + Vector2(randf_range(-90, 90), randf_range(-90, 90)))

        match _pat_state:
                "idle":
                        # تعقیب همیشه‌فعال — سرعت معقول: نه خزیدن، نه پرش ناگهانی
                        # (فراخوان >۹۵۰ فقط ضمانت است؛ باس باید دنبال شلغم بیاید و بزند)
                        if dist > BOSS_LEASH:
                                velocity = to_player.normalized() * clampf(dist * 1.2, maxf(speed, 160.0), 420.0)
                        else:
                                velocity = to_player.normalized() * maxf(speed, 150.0)
                        _boss_timer -= delta
                        if _boss_timer <= 0.0 and not _charging:
                                _start_next_pattern(player, to_player, dist)
                "radial":
                        velocity = Vector2.ZERO
                        _state_t -= delta
                        if _state_t <= 0.0:
                                _do_radial(player)
                                _end_pattern()
                "summon":
                        velocity = Vector2.ZERO
                        _state_t -= delta
                        if randf() < 0.4:
                                FX.burst(_fx_parent(), global_position + Vector2(randf_range(-30, 30), -radius * 0.6),
                                        Color(0.75, 0.4, 1.0), 2, 90.0, 0.4, 0.7, -90.0)
                        if _state_t <= 0.0:
                                _do_summon_boss()
                                _end_pattern()
                "charge_windup":
                        velocity = Vector2.ZERO
                        _state_t -= delta
                        if _state_t <= 0.0:
                                _pat_state = "charge_go"
                                _charging = true
                                _charge_t = 0.55
                                _charge_dir = to_player.normalized()
                                _last_stomp_pos = global_position
                                Sfx.play("roar", -4.0)
                "charge_go":
                        # مدیریت در _charging پایین
                        pass
                "slam_telegraph":
                        velocity = Vector2.ZERO
                        _state_t -= delta
                        # قوس پرش با اسپرایت
                        var k := 1.0 - _state_t / 0.75
                        _sprite.position.y = -radius * 0.35 - sin(PI * k) * 130.0
                        if _state_t <= 0.0:
                                _do_slam(player)
                                _end_pattern()
                "laser":
                        velocity = Vector2.ZERO
                        _state_t -= delta
                        _do_laser_sweep(delta, player)
                        if _state_t <= 0.0:
                                _clear_laser_sweep()
                                _end_pattern()
                "meteor":
                        velocity = Vector2.ZERO
                        _state_t -= delta
                        if _state_t <= 0.0:
                                _do_meteor(player)
                                _end_pattern()
                "teleport_out":
                        velocity = Vector2.ZERO
                        _state_t -= delta
                        modulate.a = maxf(0.15, 1.0 - _state_t / 0.35)
                        if _state_t <= 0.0:
                                _do_teleport(player)
                                _pat_state = "teleport_in"
                                _state_t = 0.3
                "teleport_in":
                        _state_t -= delta
                        modulate.a = minf(1.0, 1.0 - _state_t / 0.3)
                        if _state_t <= 0.0:
                                modulate.a = 1.0
                                _do_radial(player, 8, 380.0)
                                _end_pattern()

        # نگهبان گیرکردن — باگ باس موج ۱۰: اگر charge_go بدون شارژ فعال ماند
        # (شارژ در بلوک فیزیک تمام می‌شود اما الگو باز نمی‌شد → پرواز بی‌نهایت + فراخوان مکرر)، الگو بسته شود
        if _pat_state == "charge_go" and not _charging:
                _end_pattern()

func _start_next_pattern(player: Node2D, to_player: Vector2, dist: float) -> void:
        if _patterns.is_empty():
                _boss_timer = 3.5
                return
        var pat: String = _patterns[_pat_i % _patterns.size()]
        _pat_i += 1
        var spd := 0.72 if _enraged else 1.0
        match pat:
                "radial":
                        _pat_state = "radial"
                        _state_t = 0.4 * spd
                "charge":
                        _pat_state = "charge_windup"
                        _state_t = 0.6 * spd
                        FX.shockwave(_fx_parent(), global_position, 90.0, Color(1.0, 0.4, 0.25, 0.7), 0.35)
                "summon":
                        if arena != null and arena.alive_enemies() < 52:
                                _pat_state = "summon"
                                _state_t = 0.8 * spd
                                Sfx.play("stun", -6.0)
                                FX.shockwave(_fx_parent(), global_position, 90.0, Color(0.75, 0.4, 1.0, 0.7), 0.45)
                        else:
                                _end_pattern()
                "slam":
                        _pat_state = "slam_telegraph"
                        _state_t = 0.75 * spd
                        _slam_target = player.global_position
                        _slam_start = global_position
                        FX.warning_ring(_fx_parent(), _slam_target, radius + 60.0, 0.75 * spd)
                        Sfx.play("meteor", -4.0)
                "laser":
                        _pat_state = "laser"
                        _state_t = 1.7 * spd
                        _make_laser_sweep(player)
                "meteor":
                        _pat_state = "meteor"
                        _state_t = 0.3 * spd
                        Sfx.play("meteor", -2.0)
                "teleport":
                        _pat_state = "teleport_out"
                        _state_t = 0.35
                        FX.teleport_poof(_fx_parent(), global_position, Color(0.6, 0.45, 1.0, 0.8))
                        Sfx.play("zap", -8.0)
                _:
                        _end_pattern()

func _end_pattern() -> void:
        _pat_state = "idle"
        _boss_timer = randf_range(3.0, 4.5) if not _enraged else randf_range(1.8, 2.8)

func _do_radial(player: Node2D, n_override := -1, spd_override := -1.0) -> void:
        var n := n_override if n_override > 0 else (12 if not _enraged else 16)
        var bspd := spd_override if spd_override > 0 else 320.0
        Sfx.play("shotgun", -3.0)
        for i in n:
                var ang := TAU * i / n + randf_range(-0.08, 0.08)
                var b = Bullet.new()
                b.setup_straight(global_position, Vector2.from_angle(ang), 900.0, bspd,
                        dmg * 0.5, false, "res://assets/images/bullet_enemy.png", Color(1.0, 0.4, 0.2), 0, 0.0, {})
                b.is_player_bullet = false
                b.arena = arena
                arena.projectiles.add_child(b)
        FX.shockwave(_fx_parent(), global_position, 120.0, Color(1.0, 0.5, 0.25, 0.7), 0.35)

func _do_summon_boss() -> void:
        var m: String = edef.get("minion", "worm")
        for i in 3:
                var pos := global_position + Vector2(randf_range(-110, 110), randf_range(-110, 110))
                arena.spawn_enemy(m, pos)
        FX.shockwave(_fx_parent(), global_position, 140.0, Color(0.75, 0.4, 1.0, 0.85), 0.5)

func _do_slam(player: Node2D) -> void:
        # فرود در نقطهٔ هدف — حداکثر ۴۶۰ پیکسل دورتر از شروع پرش
        # (دَش ۱۵۰۰ پیکسلی بازیکن باس را به اعماق نقشه نمی‌برد)
        var land: Vector2 = _slam_start + (_slam_target - _slam_start).limit_length(460.0)
        global_position = land
        _slam_target = land
        Sfx.play("stomp", 0.0)
        FX.shockwave(_fx_parent(), _slam_target, radius + 90.0, Color(1.0, 0.55, 0.3, 0.9), 0.45)
        FX.burst(_fx_parent(), _slam_target, Color(0.7, 0.55, 0.4, 0.9), 16, 240.0, 0.5, 1.0)
        if arena != null and is_instance_valid(arena):
                arena.shake(14.0)
        var p = get_tree().get_first_node_in_group("player")
        if p != null and _slam_target.distance_to(p.global_position) < radius + 70.0:
                p.take_hit(dmg * 1.2)
        _sprite.position.y = -radius * 0.35

func _make_laser_sweep(player: Node2D) -> void:
        _laser_ang = (player.global_position - global_position).angle() - PI * 0.6
        _laser_sweep = Line2D.new()
        _laser_sweep.width = 6.0
        _laser_sweep.default_color = Color(0.85, 0.5, 1.0, 0.9)
        _fx_parent().add_child(_laser_sweep)
        _laser_glow = Line2D.new()
        _laser_glow.width = 14.0
        _laser_glow.default_color = Color(1.0, 0.8, 1.0, 0.3)
        _fx_parent().add_child(_laser_glow)
        Sfx.play("zap", -2.0)

func _do_laser_sweep(delta: float, player: Node2D) -> void:
        if _laser_sweep == null or not is_instance_valid(_laser_sweep):
                return
        # چرخش ~۲۱۶ درجه در طول الگو
        _laser_ang += delta * (PI * 1.2 / maxf(0.1, _state_t + delta))
        var dir := Vector2.from_angle(_laser_ang)
        var end := global_position + dir * 900.0
        _laser_sweep.points = PackedVector2Array([global_position, end])
        _laser_glow.points = PackedVector2Array([global_position, end])
        # آسیب تماس با خط — فاصلهٔ نقطه تا پاره‌خط
        var p = get_tree().get_first_node_in_group("player")
        if p != null and _contact_cd <= 0.0:
                var ap: Vector2 = p.global_position - global_position
                var along: float = clampf(ap.dot(dir), 0.0, 900.0)
                var closest: Vector2 = global_position + dir * along
                if p.global_position.distance_to(closest) < 34.0:
                        _contact_cd = 0.45
                        p.take_hit(dmg * 0.7)
        if randf() < 0.3:
                FX.spark_burst(_fx_parent(), global_position + dir * randf_range(120.0, 500.0), Color(0.9, 0.6, 1.0), 3)

func _clear_laser_sweep() -> void:
        if _laser_sweep != null and is_instance_valid(_laser_sweep):
                _laser_sweep.queue_free()
        _laser_sweep = null
        if _laser_glow != null and is_instance_valid(_laser_glow):
                _laser_glow.queue_free()
        _laser_glow = null

func _do_meteor(player: Node2D) -> void:
        # باران شهاب — پرتاب‌های قوسی به نقاط اطراف بازیکن
        var n := 5 if not _enraged else 8
        for i in n:
                var target: Vector2 = player.global_position + Vector2(randf_range(-170, 170), randf_range(-170, 170))
                var b = Bullet.new()
                b.setup_lob(global_position, target, 0.75 + 0.1 * i, dmg * 0.7, false,
                        100.0, 0.0, {}, "res://assets/images/bullet_enemy.png",
                        Color(1.0, 0.45, 0.2), {}, 8.0)
                b.is_player_bullet = false
                b.arena = arena
                arena.projectiles.add_child(b)
                Sfx.play("meteor", -8.0)

func _do_teleport(player: Node2D) -> void:
        var ang := randf_range(0.0, TAU)
        var pos: Vector2 = player.global_position + Vector2.from_angle(ang) * 260.0
        global_position = pos
        FX.teleport_poof(_fx_parent(), pos, Color(0.6, 0.45, 1.0, 0.8))
        Sfx.play("zap", -6.0)

# ─────────────── ظاهر + انیمیشن مختص نوع ───────────────
func _update_look() -> void:
        # فلاش ضربه اولویت دارد؛ بعد رنگ وضعیت‌ها
        if _flash_t > 0.0:
                _sprite.self_modulate = Color(2.5, 2.5, 2.5) if _crit_flash else Color(1.6, 0.5, 0.5)
                _sprite.scale = _base_sprite_scale * (1.15 if _crit_flash else 1.08)
                return
        var col := Color(1.0, 0.62, 0.62) if elite else Color.WHITE
        if arena != null and is_instance_valid(arena) and arena.get("biome_id") != null:
                var bdef: Dictionary = Biome.get_def(arena.biome_id)
                col = col * bdef["enemy_tint"]
        var t := Time.get_ticks_msec() * 0.001
        if burn_t > 0.0:
                col = col.lerp(Color(1.0, 0.45, 0.2), 0.55 + 0.2 * sin(t * 20.0))
        if slow_t > 0.0:
                col = col.lerp(Color(0.5, 0.7, 1.15), 0.45)
        if stun_t > 0.0:
                col = col.lerp(Color(1.15, 1.05, 0.55), 0.5)
        if _enraged:
                col = col.lerp(Color(1.0, 0.3, 0.25), 0.4)
        if affix == "burning":
                col = col.lerp(Color(1.1, 0.5, 0.2), 0.4)
        if affix == "shielded":
                col = col.lerp(Color(0.6, 0.85, 1.2), 0.35)
        _sprite.self_modulate = col

        # تلگراف‌های مخصوص استراتژی‌ها
        if edef.get("charger", false) and _ai_state == "windup":
                _sprite.self_modulate = Color(1.8, 0.4, 0.3) if fmod(_state_t, 0.16) < 0.08 else Color(1.15, 0.28, 0.2)
                _sprite.scale = _base_sprite_scale * (1.0 + 0.1 * sin(Time.get_ticks_msec() * 0.025))
                return
        if edef.get("sniper", false) and _ai_state == "aiming":
                _sprite.self_modulate = col.lerp(Color(1.5, 0.6, 1.4), 0.6)

        _animate_walk(t)
        if stun_t > 0.0:
                _sprite.rotation = sin(Time.get_ticks_msec() * 0.02) * 0.14

func _animate_walk(t: float) -> void:
        var moving := velocity.length() > 5.0
        var s := _base_sprite_scale
        match etype:
                "worm":
                        var w := sin(_walk_t * 10.0)
                        _sprite.rotation = w * 0.22
                        _sprite.scale = Vector2(s.x * (1.0 + w * 0.08), s.y * (1.0 - w * 0.05))
                        _sprite.position.y = -radius * 0.35 + absf(sin(_walk_t * 10.0)) * 3.0 if moving else -radius * 0.35
                "mushroom":
                        var b := sin(_walk_t * 4.5)
                        _sprite.scale = Vector2(s.x * (1.0 - b * 0.06), s.y * (1.0 + b * 0.08))
                        _sprite.rotation = sin(_walk_t * 2.0) * 0.05
                        _sprite.position.y = -radius * 0.35 + b * 4.0
                "carrot":
                        var b := sin(_walk_t * 7.0)
                        _sprite.rotation = b * 0.12
                        _sprite.scale = Vector2(s.x * (1.0 + absf(b) * 0.04), s.y * (1.0 + b * 0.04))
                        _sprite.position.y = -radius * 0.35 + absf(sin(_walk_t * 7.0)) * 2.5
                "fly":
                        var f := sin(_walk_t * 22.0)
                        _sprite.scale = Vector2(s.x * (1.0 + f * 0.12), s.y * (1.0 - f * 0.08))
                        _sprite.rotation = sin(_walk_t * 8.0) * 0.18
                        _sprite.position.y = -radius * 0.35 + sin(_walk_t * 22.0) * 4.0
                "beetle":
                        var b := sin(_walk_t * 5.0)
                        _sprite.scale = Vector2(s.x * (1.0 - b * 0.05), s.y * (1.0 + b * 0.07))
                        _sprite.rotation = sin(_walk_t * 3.0) * 0.06
                        _sprite.position.y = -radius * 0.35 + absf(b) * 3.0
                "bean":
                        var b := sin(_walk_t * 9.0)
                        _sprite.rotation = b * 0.15
                        _sprite.scale = Vector2(s.x * (1.0 + b * 0.06), s.y * (1.0 - b * 0.06))
                        _sprite.position.y = -radius * 0.35 + absf(sin(_walk_t * 9.0)) * 2.5
                "charger":
                        if _ai_state == "dashing":
                                _sprite.rotation = 0.25 * signf(_dash_dir.x if absf(_dash_dir.x) > 0.1 else 1.0)
                                _sprite.scale = Vector2(s.x * 1.1, s.y * 0.92)
                        else:
                                var b := sin(_walk_t * 8.0)
                                _sprite.rotation = b * 0.1
                                _sprite.scale = Vector2(s.x * (1.0 + b * 0.04), s.y * (1.0 - b * 0.04))
                        _sprite.position.y = -radius * 0.35 + absf(sin(_walk_t * 8.0)) * 2.5
                "bomber":
                        var pulse_speed := 14.0
                        var b := sin(Time.get_ticks_msec() * 0.001 * pulse_speed)
                        _sprite.scale = Vector2(s.x * (1.0 + b * 0.14), s.y * (1.0 - b * 0.1))
                        _sprite.rotation = b * 0.08
                        _sprite.position.y = -radius * 0.35 + b * 2.0
                "sniper":
                        if _ai_state == "aiming":
                                _sprite.rotation = sin(Time.get_ticks_msec() * 0.03) * 0.04
                                _sprite.scale = s
                        else:
                                var b := sin(_walk_t * 5.0)
                                _sprite.rotation = b * 0.08
                                _sprite.scale = Vector2(s.x * (1.0 + b * 0.03), s.y * (1.0 - b * 0.03))
                        _sprite.position.y = -radius * 0.35
                "summoner":
                        var b := sin(_walk_t * 3.0)
                        _sprite.scale = Vector2(s.x * (1.0 - b * 0.05), s.y * (1.0 + b * 0.06))
                        _sprite.rotation = sin(_walk_t * 2.0) * 0.04
                        var lift := 6.0 if _cast_t > 0.0 else 0.0
                        _sprite.position.y = -radius * 0.35 + b * 5.0 - lift
                "rat":
                        # موش: دواندن سریع + تلوتلو دم
                        var b := sin(_walk_t * 13.0)
                        _sprite.rotation = b * 0.1
                        _sprite.scale = Vector2(s.x * (1.0 + absf(b) * 0.05), s.y * (1.0 - absf(b) * 0.04))
                        _sprite.position.y = -radius * 0.35 + absf(b) * 2.0
                        _sprite.flip_h = velocity.x < -5.0
                "locust":
                        # ملخ: بال زدن تند + پرش‌های کوچک
                        var f := sin(_walk_t * 26.0)
                        _sprite.scale = Vector2(s.x * (1.0 + f * 0.1), s.y * (1.0 - f * 0.07))
                        _sprite.rotation = sin(_walk_t * 10.0) * 0.15
                        _sprite.position.y = -radius * 0.35 + absf(sin(_walk_t * 5.0)) * 5.0
                "snail":
                        # حلزون: کش و قوس آرام بدن + لرزش زره هنگام ضربه
                        var b := sin(_walk_t * 3.2)
                        _sprite.scale = Vector2(s.x * (1.0 + b * 0.05), s.y * (1.0 - b * 0.04))
                        _sprite.position.y = -radius * 0.35 + sin(_walk_t * 3.2) * 1.5
                "spider":
                        # عنکبوت: پایکوبی لرزان
                        var b := sin(_walk_t * 12.0)
                        _sprite.rotation = b * 0.08
                        _sprite.scale = Vector2(s.x * (1.0 + b * 0.04), s.y * (1.0 - b * 0.04))
                        _sprite.position.y = -radius * 0.35 + absf(sin(_walk_t * 6.0)) * 2.0
                _:
                        if is_boss:
                                # باس: باب سنگین + لرزش هنگام شارژ
                                var b := sin(_walk_t * 3.5)
                                _sprite.scale = Vector2(s.x * (1.0 - b * 0.04), s.y * (1.0 + b * 0.05))
                                _sprite.position.y = -radius * 0.35 + b * 6.0
                                if _charging:
                                        _sprite.rotation = sin(_walk_t * 20.0) * 0.08
                                elif _pat_state == "slam_telegraph":
                                        _sprite.rotation = sin(_walk_t * 18.0) * 0.1
                                else:
                                        _sprite.rotation = sin(_walk_t * 1.5) * 0.03
                        else:
                                _sprite.rotation = sin(t * 6.0 + get_instance_id()) * 0.05

var _crit_flash := false

func take_damage(amount: float, crit := false, kb := Vector2.ZERO, status := {}) -> void:
        if not alive:
                return
        # نخبهٔ سپردار و حلزون زره‌پوش: کاهش آسیب
        if affix == "shielded":
                amount *= 0.7
        if edef.get("armored", false):
                amount *= 0.6
                kb *= 0.35
                if randf() < 0.25:
                        Sfx.play("clang", -8.0)
        hp -= amount
        _kb += kb
        _flash_t = 0.09
        _crit_flash = crit
        _sprite.self_modulate = Color(2.5, 2.5, 2.5) if crit else Color(1.6, 0.5, 0.5)
        var num_kind := "crit" if crit else "normal"
        _spawn_number(Game.fa_num(int(round(amount))), Color(1.0, 0.95, 0.75) if crit else Color.WHITE, crit, num_kind)
        _update_hp_bar()
        if crit:
                Sfx.play("crit", -6.0)
        else:
                Sfx.play("hit", -7.0, 0.15)
        FX.burst(_fx_parent(), global_position + Vector2(randf_range(-8, 8), -radius * 0.5),
                Color(1.0, 0.9, 0.6) if crit else Color(1, 1, 1), 4, 130.0, 0.3, 0.55)
        # جرقه + هیت‌استاپ برای کریتیکال — وزن ضربه
        if crit:
                FX.spark_burst(_fx_parent(), global_position + Vector2(0, -radius * 0.4), Color(1.0, 0.95, 0.6), 6)
                FX.hit_stop(get_tree(), 0.05, 0.1)
        if not status.is_empty():
                apply_status(status)
        if hp <= 0.0:
                _die()
        else:
                Game.add_combo(1)

func _spawn_number(text: String, color: Color, big := false, num_kind := "normal") -> void:
        if arena == null or not is_instance_valid(arena):
                return
        var dn = DamageNumber.new()
        dn.setup(text, color, big, num_kind)
        dn.position = global_position + Vector2(randf_range(-16, 16), -radius - 14)
        arena.fx_layer.add_child(dn)

func _die() -> void:
        if not alive:
                return
        alive = false
        if edef.get("bomber", false):
                _bomber_trigger()
        if _laser != null and is_instance_valid(_laser):
                _laser.queue_free()
        _laser = null
        _clear_laser_sweep()
        Game.kills += 1
        Game.add_combo(1)
        # امتیاز — کشتن دشمن (نخبه و باس بیشتر)
        Game.add_score(40 if is_boss else (6 if elite else 1))
        var combo_bonus := Game.combo_bonus()
        if combo_bonus > 0:
                Game.add_materials(combo_bonus)
        Sfx.play("die", -4.0)
        var splat: Color = SPLAT_COLOR.get(etype, Color(0.9, 0.9, 0.9))
        var n := 26 if is_boss else 12
        FX.burst(_fx_parent(), global_position, splat, n, 300.0 if not is_boss else 420.0, 0.6, 1.0, 500.0)
        FX.puff(_fx_parent(), global_position, Color(0.85, 0.85, 0.85, 0.5), 4)
        if is_boss:
                FX.shockwave(_fx_parent(), global_position, 320.0, Color(1.0, 0.5, 0.2, 0.9), 0.7)
                FX.screen_flash(arena, Color(1.0, 0.6, 0.2, 0.3), 0.3)
                FX.hit_stop(get_tree(), 0.12, 0.05)
        elif elite:
                FX.shockwave(_fx_parent(), global_position, 90.0, Color(1.0, 0.4, 0.3, 0.7), 0.35)
        # split: لوبیا دو لوبیای کوچک می‌سازد
        if edef.get("split", false) and not _is_split_child and arena != null and is_instance_valid(arena):
                for i in 2:
                        var child = arena.spawn_enemy("bean", global_position + Vector2(randf_range(-30, 30), randf_range(-30, 30)))
                        if child != null and is_instance_valid(child):
                                child._is_split_child = true
                                child.max_hp = max_hp * 0.4
                                child.hp = child.max_hp
                                child.radius = radius * 0.7
                                child.speed = speed * 1.15
                                child.dmg = dmg * 0.6
        # دراپ‌ها — باس‌ها بخشنده‌تر
        # فیروزه فقط با شانس ~۶۲٪ — هر دشمن لزوماً فیروزه نمی‌اندازد
        var drops := 0
        if elite:
                drops = 2
        else:
                if randf() < 0.62:
                        drops = 1
                if randf() < Game.stat("luck") * 0.01:
                        drops += 1
        if is_boss:
                drops = 10 + int(Game.wave / 10.0) * 8
        for i in drops:
                var p = arena.pickup_script.new()
                p.setup("material")
                p.position = global_position + Vector2(randf_range(-24, 24), randf_range(-24, 24))
                arena.pickups.add_child(p)
        # موش: فیروزهٔ دزدیده پس گرفته می‌شود + جایزه
        if _stolen_pickup != null and is_instance_valid(_stolen_pickup):
                _stolen_pickup.stolen = false
                _stolen_pickup.global_position = global_position
                for i in 2:
                        var rp = arena.pickup_script.new()
                        rp.setup("material")
                        rp.position = global_position + Vector2(randf_range(-20, 20), randf_range(-20, 20))
                        arena.pickups.add_child(rp)
        # قلب
        var heart_chance := 0.06 + Game.stat("luck") * 0.002
        if randf() < heart_chance:
                var h = arena.pickup_script.new()
                h.setup("heart")
                h.position = global_position
                arena.pickups.add_child(h)
        # صندوقچه از نخبه‌ها — پاداش لحظه‌ای
        if elite and randf() < 0.3:
                var ch = arena.pickup_script.new()
                ch.setup("chest")
                ch.position = global_position
                arena.pickups.add_child(ch)
        # حذف هالهٔ نخبه
        if _elite_ring != null and is_instance_valid(_elite_ring):
                _elite_ring.queue_free()
        # انیمیشن مرگ
        set_physics_process(false)
        collision_layer = 0
        collision_mask = 0
        remove_from_group("enemies")
        var tw := create_tween()
        tw.set_parallel(true)
        tw.tween_property(self, "scale", Vector2(0.1, 0.1), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
        tw.tween_property(self, "modulate:a", 0.0, 0.25)
        tw.chain().tween_callback(queue_free)
        if is_boss and arena.has_method("on_boss_died"):
                arena.on_boss_died()
