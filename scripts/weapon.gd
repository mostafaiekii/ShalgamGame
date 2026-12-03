extends Node2D
# ─────────────────────────────────────────────────────────────
#  سلاح — ۱۰ رفتار: مستقیم/پرتاب قوسی/برش قوس‌دار/ساق خطی/شعلهٔ
#  پیوسته/بومرنگ + جدیدها: مدار سبزی/صاعقهٔ زنجیره/هالهٔ زعفران/مارپیچ
#  انیمیشن: ویندآپ → شلیک → بازگشت، جرقهٔ دهانهٔ متحرک، قوس برش،
#  چرخش بومرنگ، لرزش بازیکن
# ─────────────────────────────────────────────────────────────

const Bullet := preload("res://scripts/bullet.gd")

var weapon_data: Dictionary   # {"id", "level"}
var slot_index := 0
var player: CharacterBody2D
var sprite: Sprite2D
var flash: Sprite2D
var cd := 0.0
var aim_dir := Vector2.RIGHT
var anim_lock := 0.0
var flame_snd_t := 0.0
var recoil_off := Vector2.ZERO
var _windup_t := 0.0   # ویندآپ قبل از شلیک سلاح سرد

# orbit
var _orbit_angle := 0.0
var _blades: Array = []
var _hit_cds := {}   # instance_id → زمان باقی‌ماندهٔ ضربهٔ مجدد

# aura
var _aura_ring: Sprite2D = null
var _aura_t := 0.0

# spiral
var _spiral_angle := 0.0

func _ready() -> void:
        var wdef: Dictionary = Game.WEAPONS[weapon_data["id"]]
        sprite = Sprite2D.new()
        var tex: Texture2D = load(wdef["sprite"])
        sprite.texture = tex
        # اتواسکیل: هدف ~50px عرض نمایش
        var target_w := 50.0
        var img_w := float(tex.get_width()) if tex != null else 80.0
        var s := clampf(target_w / img_w, 0.05, 0.8)
        sprite.scale = Vector2(s, s)
        if wdef.has("tint"):
                sprite.modulate = wdef["tint"]
        add_child(sprite)

        flash = Sprite2D.new()
        flash.texture = load("res://assets/images/muzzle.png")
        flash.visible = false
        flash.scale = Vector2(0.8, 0.8)
        add_child(flash)

        # ساخت ویژوال‌های سلاح‌های خاص
        match wdef.get("mode", "straight"):
                "orbit":
                        _build_orbit(wdef)
                "aura":
                        _build_aura(wdef)

func _build_orbit(wdef: Dictionary) -> void:
        # تیغه‌های مداری — بچهٔ این نود، دور بازیکن می‌چرخند
        var blades: int = int(wdef.get("blades", 3))
        var tex: Texture2D = load(wdef["sprite"])
        for i in blades:
                var b := Sprite2D.new()
                b.texture = tex
                b.scale = Vector2(0.55, 0.55)
                if wdef.has("tint"):
                        b.modulate = wdef["tint"]
                add_child(b)
                _blades.append(b)
        # خود اسپرایت اسلحه مخفی — تیغه‌ها جای آن را می‌گیرند
        sprite.visible = false

func _build_aura(wdef: Dictionary) -> void:
        # حلقهٔ هاله — نمای دور بازیکن
        _aura_ring = Sprite2D.new()
        _aura_ring.texture = load("res://assets/images/fx_ring.png")
        _aura_ring.modulate = Color(1.0, 0.75, 0.3, 0.35)
        _aura_ring.z_index = -2
        add_child(_aura_ring)
        sprite.visible = false

func _physics_process(delta: float) -> void:
        if Game.state != "playing" or player == null or player.dead:
                return
        var wdef: Dictionary = Game.WEAPONS[weapon_data["id"]]
        cd -= delta
        anim_lock -= delta
        flame_snd_t -= delta
        recoil_off = recoil_off.move_toward(Vector2.ZERO, 260.0 * delta)

        var mode: String = wdef.get("mode", "straight")
        if mode == "orbit":
                _tick_orbit(delta, wdef)
                return
        if mode == "aura":
                _tick_aura(delta, wdef)
                return

        var target := _nearest_enemy()
        var origin := player.global_position
        var w_range: float = Game.range_scaled(wdef["range_px"])
        if target != null:
                aim_dir = (target.global_position - origin).normalized()
        else:
                var v: Vector2 = player.velocity
                if v.length() > 10.0:
                        aim_dir = v.normalized()

        if anim_lock <= 0.0:
                rotation = aim_dir.angle()

        var dist := w_range
        if target != null:
                dist = clampf(origin.distance_to(target.global_position) - 40.0, 30.0, w_range)
        var hold := Vector2(clampf(dist * 0.22, 16.0, 60.0), 0).rotated(aim_dir.angle()) + _slot_offset() + recoil_off
        if anim_lock <= 0.0:
                position = position.lerp(hold, 0.25)
                sprite.position.y = sin(Time.get_ticks_msec() * 0.004 + slot_index) * 1.2
        else:
                sprite.position.y = 0.0

        if target == null or cd > 0.0:
                return
        if origin.distance_to(target.global_position) > w_range + target.radius:
                return
        _fire(wdef, target)

func _slot_offset() -> Vector2:
        var slots := [Vector2(20, -26), Vector2(-20, -26), Vector2(0, -40), Vector2(30, 10), Vector2(-30, 10), Vector2(0, 26), Vector2(36, -8)]
        return slots[slot_index % slots.size()] * 0.4

func _nearest_enemy() -> Node2D:
        var best: Node2D = null
        var best_d := INF
        for e in get_tree().get_nodes_in_group("enemies"):
                if not e.alive or e.spawning:
                        continue
                var d: float = player.global_position.distance_to(e.global_position)
                if d < best_d:
                        best_d = d
                        best = e
        return best

# ─────────────── سلاح مدار سبزی ───────────────
func _tick_orbit(delta: float, wdef: Dictionary) -> void:
        # چرخش حول بازیکن (نود محلی روی بازیکن است)
        var lvl: int = weapon_data["level"]
        _orbit_angle += delta * (2.2 + 0.25 * lvl)
        var r: float = Game.range_scaled(wdef["orbit_radius"])
        position = Vector2.ZERO
        for i in _blades.size():
                var ang := _orbit_angle + TAU * i / _blades.size()
                var pos := Vector2(cos(ang), sin(ang)) * r
                var b: Sprite2D = _blades[i]
                b.position = pos
                b.rotation = ang + PI * 0.5
        # آسیب تماس با هر تیغه
        if cd > 0.0:
                return
        var hit_any := false
        var dmg_info: Array = Game.weapon_damage(wdef["dmg"], weapon_data["level"])
        for i in _blades.size():
                var ang := _orbit_angle + TAU * i / _blades.size()
                var blade_pos: Vector2 = player.global_position + Vector2(cos(ang), sin(ang)) * r
                for e in get_tree().get_nodes_in_group("enemies"):
                        if not e.alive or e.spawning:
                                continue
                        var key: int = e.get_instance_id()
                        if _hit_cds.get(key, 0.0) > 0.0:
                                continue
                        if e.global_position.distance_to(blade_pos) < 26.0 + e.radius * 0.5:
                                var push: Vector2 = (e.global_position - player.global_position).normalized() * 130.0
                                e.take_damage(dmg_info[0], dmg_info[1], push, {})
                                _hit_cds[key] = 0.38
                                hit_any = true
                                FX.spark_burst(_fx_parent(), blade_pos, Color(0.7, 1.0, 0.5), 4)
        if hit_any:
                Sfx.play("whoosh", -10.0, 0.15)
                cd = Game.cooldown_scaled(0.14)
        # کاهش کول‌داون‌های تماس
        for k in _hit_cds.keys():
                _hit_cds[k] -= delta
                if _hit_cds[k] <= 0.0:
                        _hit_cds.erase(k)

# ─────────────── سلاح هالهٔ زعفران ───────────────
func _tick_aura(delta: float, wdef: Dictionary) -> void:
        var r: float = Game.range_scaled(wdef["range_px"])
        position = Vector2.ZERO
        # پالس حلقه
        _aura_t += delta
        var pulse := 1.0 + sin(_aura_t * 4.0) * 0.05
        var ring_scale := r * 2.0 / 160.0 * pulse
        if _aura_ring != null:
                _aura_ring.scale = Vector2(ring_scale, ring_scale)
                _aura_ring.rotation = _aura_t * 0.7
        # تیک آسیب دوره‌ای
        if cd > 0.0:
                return
        cd = Game.cooldown_scaled(wdef["cd"])
        var dmg_info: Array = Game.weapon_damage(wdef["dmg"], weapon_data["level"])
        var status := _roll_status(wdef)
        var hit_any := false
        for e in get_tree().get_nodes_in_group("enemies"):
                if not e.alive or e.spawning:
                        continue
                if e.global_position.distance_to(player.global_position) < r + e.radius * 0.4:
                        e.take_damage(dmg_info[0], dmg_info[1], Vector2.ZERO, status)
                        hit_any = true
        if hit_any:
                Sfx.play("aura", -12.0, 0.1)
                # موج کوچک نمایشی
                FX.shockwave(_fx_parent(), player.global_position, r, Color(1.0, 0.8, 0.35, 0.35), 0.3)

# ─────────────── شلیک ───────────────
func _fire(wdef: Dictionary, target: Node2D) -> void:
        cd = Game.cooldown_scaled(wdef["cd"])
        match wdef.get("mode", "straight"):
                "straight": _fire_straight(wdef)
                "lob": _fire_lob(wdef, target)
                "flame": _fire_flame(wdef)
                "boomerang": _fire_boomerang(wdef)
                "spiral": _fire_spiral(wdef)
                "chain": _fire_chain(wdef, target)
                "arc": _melee_arc(wdef, target)
                "thrust": _melee_thrust(wdef, target)

func _add_projectile(b: Node2D) -> void:
        if player.arena != null and is_instance_valid(player.arena):
                b.arena = player.arena
                # گلولهٔ بازیافتی ممکن است از قبل فرزند همین کانتینر باشد
                if b.get_parent() != player.arena.projectiles:
                        player.arena.projectiles.add_child(b)
        else:
                get_tree().current_scene.add_child(b)

func _get_bullet() -> Node2D:
        # از استخر گلولهٔ میدان بگیر — یا یکی بساز
        if player.arena != null and is_instance_valid(player.arena) and player.arena.has_method("get_bullet"):
                return player.arena.get_bullet()
        return Bullet.new()

# جرقهٔ دهانهٔ متحرک: فلاش + recoil + جرقه + دود
func _muzzle_fx(wdef: Dictionary, smoke := true) -> void:
        flash.visible = true
        flash.modulate = wdef.get("trail_color", Color(1, 0.95, 0.7))
        flash.position = aim_dir * 34.0
        flash.scale = Vector2(0.9, 0.9)
        flash.rotation = aim_dir.angle()
        var tw := create_tween()
        tw.tween_property(flash, "scale", Vector2(0.1, 0.1), 0.1)
        tw.tween_callback(func(): flash.visible = false)
        recoil_off = -aim_dir * 9.0
        player.add_attack_impulse(aim_dir, 2.5)
        if smoke and player.arena != null:
                FX.puff(player.arena.fx_layer, global_position + aim_dir * 40.0)
                FX.spark_burst(player.arena.fx_layer, global_position + aim_dir * 36.0,
                        wdef.get("trail_color", Color(1, 0.95, 0.7)), 5)

func _muzzle_pos() -> Vector2:
        return player.global_position + aim_dir * 22.0

func _fire_straight(wdef: Dictionary) -> void:
        var dmg_info: Array = Game.weapon_damage(wdef["dmg"], weapon_data["level"])
        var pellets: int = int(wdef.get("pellets", 1))
        var spread: float = wdef.get("spread", 0.0)
        var pierce: int = int(wdef.get("pierce", 0))
        Sfx.play(wdef.get("sound", "shoot"), -3.0)
        _muzzle_fx(wdef)
        for i in pellets:
                var ang := aim_dir.angle() + randf_range(-spread, spread) if spread > 0.0 else aim_dir.angle()
                var b = _get_bullet()
                b.setup_straight(_muzzle_pos(), Vector2.from_angle(ang),
                        Game.range_scaled(wdef["range_px"]), wdef["bullet_speed"], dmg_info[0], dmg_info[1],
                        wdef["bullet_sprite"], wdef.get("trail_color", Color(1, 1, 0.8)), pierce,
                        wdef.get("knockback", 70.0), _roll_status(wdef))
                b.is_player_bullet = true
                _add_projectile(b)

func _fire_spiral(wdef: Dictionary) -> void:
        # دو جریان مارپیچ متقارن — پوشش کل میدان
        var dmg_info: Array = Game.weapon_damage(wdef["dmg"], weapon_data["level"])
        Sfx.play(wdef.get("sound", "spiral"), -4.0)
        _muzzle_fx(wdef, false)
        _spiral_angle += 0.55
        for i in 2:
                var ang := _spiral_angle + PI * i
                var b = _get_bullet()
                b.setup_straight(player.global_position + Vector2.from_angle(ang) * 22.0,
                        Vector2.from_angle(ang),
                        Game.range_scaled(wdef["range_px"]), wdef["bullet_speed"], dmg_info[0], dmg_info[1],
                        wdef["bullet_sprite"], wdef.get("trail_color", Color(1, 1, 0.8)),
                        int(wdef.get("pierce", 0)), wdef.get("knockback", 70.0), _roll_status(wdef))
                b.is_player_bullet = true
                _add_projectile(b)
        player.add_attack_impulse(aim_dir, 1.5)

func _fire_chain(wdef: Dictionary, target: Node2D) -> void:
        # صاعقهٔ زنجیره‌ای — می‌پرد بین نزدیک‌ترین‌ها
        var dmg_info: Array = Game.weapon_damage(wdef["dmg"], weapon_data["level"])
        var chain_max: int = int(wdef.get("chain_count", 3)) + int(weapon_data["level"] > 2)
        var range_r: float = Game.range_scaled(wdef["range_px"])
        var points: Array = [player.global_position + Vector2(0, -20)]
        var hit: Array = []
        var cur: Node2D = target
        var cur_dmg: float = dmg_info[0]
        var any_hit := false
        for i in chain_max:
                if cur == null or not is_instance_valid(cur) or not cur.alive:
                        break
                points.append(cur.global_position + Vector2(0, -10))
                var push := (cur.global_position - player.global_position).normalized() * 60.0
                cur.take_damage(cur_dmg, dmg_info[1], push, _roll_status(wdef))
                hit.append(cur.get_instance_id())
                FX.spark_burst(_fx_parent(), cur.global_position + Vector2(0, -10), Color(1.0, 0.9, 0.4), 5)
                any_hit = true
                cur_dmg *= 0.75
                # بعدی: نزدیک‌ترین به دشمن فعلی که هنوز زده نشده
                var next: Node2D = null
                var best_d := 210.0
                for e in get_tree().get_nodes_in_group("enemies"):
                        if not e.alive or e.spawning or hit.has(e.get_instance_id()):
                                continue
                        var d: float = cur.global_position.distance_to(e.global_position)
                        if d < best_d:
                                best_d = d
                                next = e
                cur = next
        if any_hit:
                Sfx.play("zap", -4.0)
                FX.chain_lightning(_fx_parent(), points)
                player.add_attack_impulse(aim_dir, 2.0)
        else:
                cd = 0.2   # بدون هدف — زود دوباره تلاش کن

func _fire_lob(wdef: Dictionary, target: Node2D) -> void:
        var dmg_info: Array = Game.weapon_damage(wdef["dmg"], weapon_data["level"])
        Sfx.play(wdef.get("sound", "throw"), -2.0)
        var target_pos: Vector2 = target.global_position
        var flight: float = clampf(global_position.distance_to(target_pos) / wdef["bullet_speed"], 0.35, 1.4)
        var b = _get_bullet()
        b.setup_lob(global_position, target_pos, flight, dmg_info[0], dmg_info[1],
                wdef.get("aoe", 100.0), wdef.get("knockback", 120.0), _roll_status(wdef),
                wdef["bullet_sprite"], wdef.get("explode_color", Color(1.0, 0.6, 0.25)),
                wdef.get("cloud", {}), wdef.get("shake", 8.0))
        b.is_player_bullet = true
        _add_projectile(b)
        player.add_attack_impulse(aim_dir, 5.0)
        var tw := create_tween()
        tw.tween_property(sprite, "rotation", -0.4, 0.08)
        tw.tween_property(sprite, "rotation", 0.0, 0.12)

func _fire_flame(wdef: Dictionary) -> void:
        if flame_snd_t <= 0.0:
                flame_snd_t = 0.24
                Sfx.play("flame", -6.0, 0.1)
        var cone: float = wdef.get("flame_cone", 0.2)
        var dmg_info: Array = Game.weapon_damage(wdef["dmg"], weapon_data["level"])
        for i in 2:
                var ang := aim_dir.angle() + randf_range(-cone, cone)
                var b = _get_bullet()
                b.setup_flame(player.global_position + aim_dir * randf_range(16.0, 26.0) + Vector2(randf_range(-6, 6), randf_range(-6, 6)),
                        Vector2.from_angle(ang), wdef["bullet_speed"] * randf_range(0.75, 1.05),
                        dmg_info[0], dmg_info[1], _roll_status(wdef), wdef["bullet_sprite"])
                b.is_player_bullet = true
                _add_projectile(b)
        recoil_off = -aim_dir * 3.0
        sprite.position.y = sin(Time.get_ticks_msec() * 0.05) * 2.0

func _fire_boomerang(wdef: Dictionary) -> void:
        var dmg_info: Array = Game.weapon_damage(wdef["dmg"], weapon_data["level"])
        Sfx.play(wdef.get("sound", "boomerang"), -3.0)
        var pellets: int = int(wdef.get("pellets", 1))
        var status := _roll_status(wdef)
        for i in pellets:
                var ang_off := (i - (pellets - 1) * 0.5) * 0.35
                var dir := aim_dir.rotated(ang_off)
                var b = _get_bullet()
                b.setup_boomerang(player.global_position + dir * 20.0, dir, Game.range_scaled(wdef["range_px"]),
                        wdef["bullet_speed"], dmg_info[0], dmg_info[1], wdef["bullet_sprite"])
                if not status.is_empty():
                        b.status = status
                b.is_player_bullet = true
                _add_projectile(b)
        player.add_attack_impulse(aim_dir, 3.0)
        var tw := create_tween()
        tw.tween_property(sprite, "rotation", TAU, 0.3)

func _roll_status(wdef: Dictionary) -> Dictionary:
        var st: Dictionary = wdef.get("status", {})
        if st.is_empty():
                return {}
        if randf() > float(wdef.get("status_chance", 1.0)):
                return {}
        return st

# ─────────────── سلاح سرد: ویندآپ → ضربه → بازگشت ───────────────
func _melee_arc(wdef: Dictionary, target: Node2D) -> void:
        if anim_lock > 0.0:
                return
        anim_lock = 0.34
        Sfx.play(wdef.get("sound", "sword"), -3.0)
        var dmg_info: Array = Game.weapon_damage(wdef["dmg"], weapon_data["level"])
        var arc: float = deg_to_rad(wdef.get("arc_deg", 130.0))
        var reach: float = Game.range_scaled(wdef["range_px"])
        var knock: float = wdef.get("knockback", 120.0)
        var status := _roll_status(wdef)
        var center := player.global_position
        var base_rot := rotation
        var tw := create_tween()
        tw.tween_property(self, "rotation", base_rot - arc * 0.35, 0.05)
        tw.tween_property(self, "rotation", base_rot + arc * 0.45, 0.11).set_trans(Tween.TRANS_CUBIC)
        tw.tween_property(self, "rotation", base_rot, 0.14).set_delay(0.04)
        FX.arc_slash(player.arena.fx_layer, center, aim_dir.angle(), rad_to_deg(arc), reach * 0.85,
                wdef.get("slash_color", Color(1, 1, 1, 0.3)))
        player.add_attack_impulse(aim_dir, 4.0)
        var hits := 0
        for e in get_tree().get_nodes_in_group("enemies"):
                if not e.alive or e.spawning:
                        continue
                var to_e: Vector2 = e.global_position - center
                if to_e.length() > reach + e.radius * 0.6:
                        continue
                if absf(aim_dir.angle_to(to_e.normalized())) > arc * 0.5:
                        continue
                e.take_damage(dmg_info[0], dmg_info[1], to_e.normalized() * knock, status)
                hits += 1
        if hits > 0 and player.arena != null:
                player.arena.shake(4.0)
                FX.spark_burst(player.arena.fx_layer, center + aim_dir * reach * 0.6,
                        wdef.get("slash_color", Color(1, 1, 1)), 6)

func _melee_thrust(wdef: Dictionary, target: Node2D) -> void:
        if anim_lock > 0.0:
                return
        anim_lock = 0.32
        Sfx.play(wdef.get("sound", "thrust"), -3.0)
        var dmg_info: Array = Game.weapon_damage(wdef["dmg"], weapon_data["level"])
        var reach: float = Game.range_scaled(wdef["range_px"])
        var width: float = wdef.get("thrust_width", 44.0)
        var knock: float = wdef.get("knockback", 70.0)
        var status := _roll_status(wdef)
        var base_pos := position
        var lunge := Vector2(56.0, 0).rotated(aim_dir.angle())
        var tw := create_tween()
        tw.tween_property(self, "position", base_pos + lunge, 0.07).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        tw.tween_property(self, "position", base_pos + _slot_offset(), 0.2).set_delay(0.06)
        player.add_attack_impulse(aim_dir, 3.0)
        var hits := 0
        for e in get_tree().get_nodes_in_group("enemies"):
                if not e.alive or e.spawning:
                        continue
                var to_e: Vector2 = e.global_position - player.global_position
                var along: float = to_e.dot(aim_dir)
                if along < 0.0 or along > reach + e.radius * 0.5:
                        continue
                var perp: float = absf(to_e.cross(aim_dir))
                if perp > width * 0.5 + e.radius * 0.5:
                        continue
                e.take_damage(dmg_info[0], dmg_info[1], aim_dir * knock, status)
                hits += 1
                FX.burst(player.arena.fx_layer, e.global_position + Vector2(0, -20), Color(1, 0.85, 0.6), 5, 140.0, 0.3, 0.7)
        if hits > 0 and player.arena != null:
                player.arena.shake(3.0)

func _fx_parent() -> Node:
        if player != null and player.arena != null and is_instance_valid(player.arena):
                return player.arena.fx_layer
        return get_parent()
