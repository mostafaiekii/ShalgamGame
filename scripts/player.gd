extends CharacterBody2D
# ─────────────────────────────────────────────────────────────
#  بازیکن — شلغم جنگجو و دوستانش (۳ کاراکتر)
#  حرکت ۸ جهته + ماشین حالت انیمیشن کامل
#  قابلیت ویژهٔ هر کاراکتر با کلید Space:
#    شلغم: شلغم‌نوش (درمان) / کاهو: جهش سایه (دَش) / بادمجان: کوبش زمینی
#  وضعیت کندی (تار عنکبوت) + حلقهٔ شیلد + لگد حمله
# ─────────────────────────────────────────────────────────────

const Bullet := preload("res://scripts/bullet.gd")
const WeaponScript := preload("res://scripts/weapon.gd")
const DamageNumber := preload("res://scripts/damage_number.gd")

const ACCEL := 2400.0
const FRICTION := 1900.0
const BASE_SCALE := 0.45
const BASE_Y := -6.0
const RUN_THRESHOLD := 0.75

var arena: Node2D
var hands: Node2D
var sprite: Sprite2D
var shadow: Sprite2D
var shield_ring: Sprite2D
var invuln := 0.0
var walk_t := 0.0
var footstep_t := 0.0
var dead := false
var state := Anim.S.IDLE
var victory_tween: Tween = null

# قابلیت ویژه
var ability_cd := 0.0
var ability_cd_max := 1.0
var _ability_ready_pinged := false

# dash (fast move) — right button on mobile, 20s recharge; locked-speed run ≈5× old range
const DASH_SPEED := 1150.0
const DASH_T := 1.3          # مدت دَش قفل‌سرعت — دامنه ≈ ۱۵۰۰ پیکسل (۵ برابر حالت قبل)
var dash_cd := 0.0
var dash_cd_max := 20.0
var _dash_t := 0.0           # اگر > ۰ باشد سرعت دَش قفل است (اصطکاک اثر نمی‌کند)
var _dash_vec := Vector2.RIGHT
var _dash_ghost_t := 0.0
var _dash_dir := Vector2.RIGHT   # last move direction — for standing dash
var dash_ring: Sprite2D          # هالهٔ طلایی وقتی دَش شارژ است
var _dash_was_ready := true
var _trail_t := 0.0              # ردپای سرعت در دویدن
var _prev_input := Vector2.ZERO  # برای گردوخاک ترمز

# کندی (تار)
var slow_t := 0.0
var slow_f := 1.0
var _web_overlay: Sprite2D = null

var _impulse := Vector2.ZERO

var leg_l: Sprite2D = null   # پای چپ — هنگام دویدن تناوبی
var leg_r: Sprite2D = null   # پای راست
const LEG_REST_Y := 38.0

func _ready() -> void:
        collision_layer = 1
        collision_mask = 8
        add_to_group("player")
        var shape := CollisionShape2D.new()
        var circle := CircleShape2D.new()
        circle.radius = 30.0
        shape.shape = circle
        add_child(shape)

        shadow = Sprite2D.new()
        shadow.texture = load("res://assets/images/shadow.png")
        shadow.position = Vector2(0, 46)
        shadow.scale = Vector2(1.0, 0.7)
        add_child(shadow)

        # پاها — زیر تن، موقع حرکت مثل دویدن تناوب می‌زنند
        for side in [-1.0, 1.0]:
                var leg := Sprite2D.new()
                leg.texture = load("res://assets/images/fx_dot.png")
                leg.modulate = Color(0.42, 0.28, 0.16)
                leg.scale = Vector2(1.3, 1.0)
                leg.position = Vector2(8.0 * side, LEG_REST_Y)
                add_child(leg)
                if side < 0:
                        leg_l = leg
                else:
                        leg_r = leg

        shield_ring = Sprite2D.new()
        shield_ring.texture = load("res://assets/images/fx_ring.png")
        shield_ring.position = Vector2(0, -6)
        shield_ring.scale = Vector2(0.55, 0.55)
        shield_ring.modulate = Color(0.4, 0.8, 1.0, 0.0)
        shield_ring.z_index = -1
        add_child(shield_ring)

        # هالهٔ دَش — طلایی و تپنده وقتی دَش ۳۰ ثانیه‌ای شارژ شده
        dash_ring = Sprite2D.new()
        dash_ring.texture = load("res://assets/images/fx_ring.png")
        dash_ring.position = Vector2(0, -6)
        dash_ring.scale = Vector2(0.72, 0.72)
        dash_ring.modulate = Color(1.0, 0.84, 0.4, 0.0)
        dash_ring.z_index = -1
        add_child(dash_ring)

        sprite = Sprite2D.new()
        var cdef: Dictionary = Game.CHARS.get(Game.char_id, Game.CHARS["turnip"])
        sprite.texture = load(cdef["sprite"])
        sprite.scale = Vector2(BASE_SCALE, BASE_SCALE)
        sprite.position = Vector2(0, BASE_Y)
        add_child(sprite)

        # اورلِی تار — فقط هنگام کندی دیده می‌شود
        _web_overlay = Sprite2D.new()
        _web_overlay.texture = load("res://assets/images/fx_web.png")
        _web_overlay.scale = Vector2(1.2, 1.2)
        _web_overlay.modulate = Color(1, 1, 1, 0.0)
        _web_overlay.position = Vector2(0, -6)
        add_child(_web_overlay)

        hands = Node2D.new()
        hands.name = "Hands"
        add_child(hands)

        var adef: Dictionary = cdef.get("ability", {})
        ability_cd_max = float(adef.get("cd", 30.0))
        ability_cd = 0.0

func build_weapons() -> void:
        for w in hands.get_children():
                w.queue_free()
        var slots := [Vector2(20, -26), Vector2(-20, -26), Vector2(0, -40), Vector2(30, 10), Vector2(-30, 10), Vector2(0, 26), Vector2(36, -8)]
        for i in Game.weapons.size():
                var w = WeaponScript.new()
                w.weapon_data = Game.weapons[i]
                w.slot_index = i
                w.player = self
                w.position = slots[i % slots.size()]
                hands.add_child(w)

func _physics_process(delta: float) -> void:
        if dead or Game.state != "playing":
                velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
                if dead:
                        return
                _animate(delta, Vector2.ZERO)
                return
        var input := Vector2.ZERO
        if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
                input.x -= 1
        if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
                input.x += 1
        if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
                input.y -= 1
        if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
                input.y += 1
        input = input.normalized()
        # جوی‌استیک لمسی (چپ) — بردار حرکت چهارجهته
        if TouchControls.move_vec.length() > 0.05:
                input = (input + TouchControls.move_vec).limit_length(1.0)
        # کندی تار
        if slow_t > 0.0:
                slow_t -= delta
                if slow_t <= 0.0:
                        slow_f = 1.0
        var max_speed := 330.0 * (1.0 + Game.stat("speed_pct") / 100.0) * slow_f
        if _dash_t > 0.0:
                # دَش فعال — سرعت قفل می‌ماند تا کل دامنه طی شود؛ با جوی‌استیک می‌توان فرمان داد
                _dash_t -= delta
                if input != Vector2.ZERO:
                        _dash_vec = input.normalized()
                velocity = _dash_vec * DASH_SPEED
                _dash_ghost_t -= delta
                if _dash_ghost_t <= 0.0 and arena != null and is_instance_valid(arena):
                        _dash_ghost_t = 0.07
                        FX.ghost(arena.fx_layer, sprite.texture,
                                global_position + Vector2(0, -10), 0.0,
                                Vector2(BASE_SCALE, BASE_SCALE) * 0.9, trail_color(), 0.24)
        elif input != Vector2.ZERO:
                velocity = velocity.move_toward(input * max_speed, ACCEL * delta)
        else:
                velocity = velocity.move_toward(Vector2.ZERO, FRICTION * delta)
        # گردوخاک ترمز — تغییر جهت ناگهانی در سرعت
        if input != Vector2.ZERO and _prev_input != Vector2.ZERO \
                        and input.dot(_prev_input) < -0.3 and velocity.length() > 180.0 \
                        and arena != null and is_instance_valid(arena):
                Anim.footstep_dust(arena.fx_layer, global_position + Vector2(randf_range(-10, 10), 40),
                        Color(0.9, 0.85, 0.7, 0.75))
        _prev_input = input
        move_and_slide()   # نقشهٔ بی‌نهایت — بدون محدوده

        # جهت دَش را ذخیره کن
        if input.length() > 0.1:
                _dash_dir = input.normalized()

        # تایمرد دَش
        if dash_cd > 0.0:
                dash_cd -= delta

        Game.regen_tick(delta)
        if invuln > 0.0:
                invuln -= delta
                sprite.self_modulate.a = 0.45 + 0.4 * absf(sin(Time.get_ticks_msec() * 0.02))
        else:
                sprite.self_modulate.a = 1.0
        _update_shield_ring()
        _update_dash_ring(delta)
        _update_ability(delta)
        _update_web_overlay()
        _animate(delta, input)

# هالهٔ طلایی دَش — تپش آرام وقتی شارژ است، محو وقتی در حال شارژ
func _update_dash_ring(delta: float) -> void:
        if dash_ring == null:
                return
        var ready := dash_cd <= 0.0 and not dead and Game.state == "playing"
        if ready and not _dash_was_ready:
                # دَش شارژ شد — فلاش طلایی کوچک
                FX.shockwave(arena.fx_layer if arena != null and is_instance_valid(arena) else self,
                        global_position, 40.0, Color(1.0, 0.85, 0.4, 0.55), 0.25)
        _dash_was_ready = ready
        var target_a := (0.32 + 0.16 * sin(Time.get_ticks_msec() * 0.008)) if ready else 0.0
        dash_ring.modulate.a = move_toward(dash_ring.modulate.a, target_a, delta * 2.5)
        dash_ring.rotation += delta * 1.3

# ───────── قابلیت ویژهٔ کاراکتر ─────────
func _update_ability(delta: float) -> void:
        if ability_cd > 0.0:
                ability_cd -= delta
                if ability_cd <= 0.0:
                        Sfx.play("ready", -6.0)
                        _ability_ready_pinged = true
                        FX.shockwave(arena.fx_layer if arena != null and is_instance_valid(arena) else self,
                                global_position, 44.0, Color(1.0, 0.85, 0.4, 0.5), 0.25)
        # کیبورد: Space/E = قابلیت شلغم، Shift = دَش
        var pressed := Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_E)
        if pressed and ability_cd <= 0.0 and not dead:
                _use_ability()
        if Input.is_key_pressed(KEY_SHIFT):
                dash()

func _use_ability() -> void:
        var cdef: Dictionary = Game.CHARS.get(Game.char_id, Game.CHARS["turnip"])
        var aid: String = cdef.get("ability", {}).get("id", "heal")
        ability_cd = ability_cd_max
        match aid:
                "heal":
                        var missing: float = Game.stat("max_hp") - Game.hp
                        var amount := int(maxf(3.0, missing * 0.3))
                        Game.heal_player(amount)
                        heal_fx(amount)
                        Sfx.play("heal", -2.0)
                        if arena != null and is_instance_valid(arena):
                                FX.confetti(arena.fx_layer, global_position, 16)
                                FX.shockwave(arena.fx_layer, global_position, 70.0, Color(0.45, 1.0, 0.5, 0.7), 0.4)
                "dash":
                        var dir := velocity.normalized() if velocity.length() > 20.0 else Vector2.RIGHT
                        velocity = dir * 950.0
                        invuln = maxf(invuln, 0.35)
                        Sfx.play("dash", -2.0)
                        if arena != null and is_instance_valid(arena):
                                for i in 5:
                                        FX.ghost(arena.fx_layer, sprite.texture,
                                                global_position + Vector2(0, -10) - dir * i * 18.0, 0.0,
                                                Vector2(BASE_SCALE, BASE_SCALE) * 0.9, Color(0.6, 0.95, 1.0, 0.5), 0.22)
                "slam":
                        Sfx.play("slam", -1.0)
                        var dmg := (14.0 + Game.level * 2.0) * (1.0 + Game.stat("damage_pct") / 100.0)
                        var reach := 185.0
                        if arena != null and is_instance_valid(arena):
                                FX.shockwave(arena.fx_layer, global_position, reach + 40.0, Color(1.0, 0.6, 0.3, 0.85), 0.4)
                                FX.burst(arena.fx_layer, global_position, Color(0.8, 0.6, 0.4), 18, 260.0, 0.5, 1.0)
                                arena.shake(12.0)
                        for e in get_tree().get_nodes_in_group("enemies"):
                                if not e.alive or e.spawning:
                                        continue
                                var to_e: Vector2 = e.global_position - global_position
                                if to_e.length() < reach + e.radius * 0.5:
                                        e.take_damage(dmg, false, to_e.normalized() * 420.0, {})
                        invuln = maxf(invuln, 0.2)
        # جلوهٔ پالس قابلیت روی حلقهٔ شیلد
        var tw := create_tween()
        tw.tween_property(shield_ring, "scale", Vector2(0.75, 0.75), 0.15)
        tw.tween_property(shield_ring, "scale", Vector2(0.55, 0.55), 0.2)

# ───────── حرکت سریع (دَش) — دکمهٔ راست موبایل، هر ۳۰ ثانیه ─────────
func dash() -> bool:
        if dead or dash_cd > 0.0 or Game.state != "playing":
                return false
        dash_cd = dash_cd_max
        var dir := _dash_dir
        _dash_vec = dir
        _dash_t = DASH_T
        _dash_ghost_t = 0.0
        velocity = dir * DASH_SPEED
        invuln = maxf(invuln, 0.45)
        Sfx.play("dash", -2.0)
        _vibrate(40)
        if arena != null and is_instance_valid(arena):
                FX.shockwave(arena.fx_layer, global_position, 60.0, Color(0.6, 0.95, 1.0, 0.7), 0.3)
                for i in 6:
                        FX.ghost(arena.fx_layer, sprite.texture,
                                global_position + Vector2(0, -10) - dir * i * 26.0, 0.0,
                                Vector2(BASE_SCALE, BASE_SCALE) * 0.9, trail_color(), 0.26)
                arena.dash_punch()   # پانچ دوربین — حس شتاب
        return true

# ویبرهٔ گوشی — فقط اگر در تنظیمات فعال باشد (روی دسکتاپ بی‌اثر)
func _vibrate(ms: int = 60, amp := 0.7) -> void:
        if not Options.vibration:
                return
        Input.vibrate_handheld(ms, amp)

# کندی بازیکن (تار عنکبوت)
func apply_slow(factor: float, dur: float) -> void:
        slow_f = minf(slow_f, factor)
        slow_t = maxf(slow_t, dur)

func _update_web_overlay() -> void:
        if _web_overlay == null:
                return
        var target_a := 0.5 if slow_t > 0.0 else 0.0
        _web_overlay.modulate.a = move_toward(_web_overlay.modulate.a, target_a, 0.08)
        if slow_t > 0.0:
                sprite.self_modulate = Color(0.75, 0.85, 1.05)
        elif invuln <= 0.0:
                sprite.self_modulate = Color.WHITE

# آپدیت حلقهٔ شیلد
func _update_shield_ring() -> void:
        var mx := Game.stat("max_shield")
        if mx <= 0.0 or Game.shield <= 0.0:
                shield_ring.modulate.a = move_toward(shield_ring.modulate.a, 0.0, 0.1)
                return
        var ratio := clampf(Game.shield / mx, 0.0, 1.0)
        var target_a := 0.3 + ratio * 0.4
        shield_ring.modulate.a = move_toward(shield_ring.modulate.a, target_a, 0.08)
        var t := Time.get_ticks_msec() * 0.003
        shield_ring.scale = Vector2(0.55, 0.55) * (1.0 + sin(t) * 0.04)
        shield_ring.rotation = t * 0.5

# ─────────────── ماشین حالت انیمیشن ───────────────
func _animate(delta: float, input: Vector2) -> void:
        var spd_ratio := clampf(velocity.length() / 380.0, 0.0, 1.0)
        var moving := input.length() > 0.1

        if dead:
                state = Anim.S.DIE
        elif invuln > 0.15:
                state = Anim.S.HURT
        elif moving and spd_ratio > RUN_THRESHOLD:
                state = Anim.S.RUN
        elif moving:
                state = Anim.S.WALK
        else:
                state = Anim.S.IDLE

        footstep_t -= delta
        if (state == Anim.S.WALK or state == Anim.S.RUN) and footstep_t <= 0.0:
                footstep_t = 0.32 if state == Anim.S.WALK else 0.22
                if arena != null and is_instance_valid(arena):
                        Anim.footstep_dust(arena.fx_layer, global_position + Vector2(randf_range(-12, 12), 40),
                                Color(0.8, 0.75, 0.65, 0.6))

        # ردپای سرعت — در دویدن تمام‌عیار، سایهٔ محوشونده پشت شلغم می‌ماند
        if state == Anim.S.RUN and spd_ratio > 0.8 and arena != null and is_instance_valid(arena):
                _trail_t -= delta
                if _trail_t <= 0.0:
                        _trail_t = 0.13
                        FX.ghost(arena.fx_layer, sprite.texture, global_position + Vector2(0, -10),
                                sprite.rotation, sprite.scale,
                                Color(trail_color().r, trail_color().g, trail_color().b, 0.25), 0.18)
        else:
                _trail_t = 0.0

        match state:
                Anim.S.WALK:
                        walk_t += delta * 11.0
                        Anim.walk(sprite, walk_t, spd_ratio, velocity, BASE_SCALE, BASE_Y)
                Anim.S.RUN:
                        walk_t += delta * 15.0
                        Anim.run(sprite, walk_t, spd_ratio, velocity, BASE_SCALE, BASE_Y)
                Anim.S.IDLE:
                        walk_t = 0.0
                        Anim.idle(sprite, Time.get_ticks_msec() * 0.001, BASE_SCALE, BASE_Y)
                Anim.S.HURT:
                        sprite.position.y = move_toward(sprite.position.y, BASE_Y, delta * 30.0)
                Anim.S.DIE:
                        pass
                _:
                        Anim.idle(sprite, Time.get_ticks_msec() * 0.001, BASE_SCALE, BASE_Y)

        _impulse = _impulse.move_toward(Vector2.ZERO, 60.0 * delta)
        sprite.position.x = _impulse.x
        sprite.position.y += _impulse.y

        # انیمیشن پاها — در دویدن تناوب متناوب، در سکون زیر تن آرام می‌گیرند
        if leg_l != null and is_instance_valid(leg_l) and leg_r != null and is_instance_valid(leg_r):
                var facing := 1.0
                if absf(velocity.x) > 10.0:
                        facing = signf(velocity.x)
                if dead:
                        leg_l.modulate.a = 0.0
                        leg_r.modulate.a = 0.0
                elif state == Anim.S.WALK or state == Anim.S.RUN:
                        leg_l.modulate.a = 1.0
                        leg_r.modulate.a = 1.0
                        var ph := walk_t * (1.0 if state == Anim.S.WALK else 1.35)
                        var swing := sin(ph)
                        var intens := clampf(spd_ratio + 0.25, 0.0, 1.0)
                        leg_l.position.x = -8.0 + swing * 7.0 * intens * facing
                        leg_r.position.x = 8.0 - swing * 7.0 * intens * facing
                        leg_l.position.y = LEG_REST_Y - maxf(0.0, swing) * 5.0 * intens
                        leg_r.position.y = LEG_REST_Y - maxf(0.0, -swing) * 5.0 * intens
                else:
                        leg_l.modulate.a = 1.0
                        leg_r.modulate.a = 1.0
                        leg_l.position.x = move_toward(leg_l.position.x, -8.0, 30.0 * delta)
                        leg_r.position.x = move_toward(leg_r.position.x, 8.0, 30.0 * delta)
                        leg_l.position.y = move_toward(leg_l.position.y, LEG_REST_Y, 30.0 * delta)
                        leg_r.position.y = move_toward(leg_r.position.y, LEG_REST_Y, 30.0 * delta)

# رنگ ردپا — آبی پیش‌فرض؛ طلایی برای امتیازدهندگان (آپشن باز‌شده از موج ۱۰)
func trail_color() -> Color:
        if Options.gold_trail and Game.is_rated():
                return Color(1.0, 0.85, 0.35, 0.5)
        return Color(0.6, 0.95, 1.0, 0.5)

func add_attack_impulse(dir: Vector2, strength: float) -> void:
        _impulse = -dir * strength * 0.35
        if state != Anim.S.DIE:
                var sq := 0.04
                sprite.scale = Vector2(BASE_SCALE * (1.0 + sq), BASE_SCALE * (1.0 - sq))
                var tw := create_tween()
                tw.tween_property(sprite, "scale", Vector2(BASE_SCALE, BASE_SCALE), 0.12)

func take_hit(raw_dmg: float) -> void:
        if dead or invuln > 0.0 or Game.state != "playing":
                return
        var shield_before := Game.shield
        var result := Game.hurt_player(raw_dmg)
        if result == -1:
                spawn_number("فرار!", Color(0.5, 0.95, 1.0), false, "dodge")
                return
        if shield_before > 0.0 and Game.shield < shield_before and result == 0:
                _shield_hit_fx()
                return
        invuln = 0.45
        Anim.hurt(sprite, BASE_SCALE)
        spawn_number(str(Game.fa_num(int(result))), Color(1.0, 0.45, 0.45), true, "player")
        Sfx.play("hurt", -2.0)
        # ویبرهٔ واقعی گوشی موقع دمیج خوردن شلغم
        _vibrate(70 if raw_dmg >= 8.0 else 45, 0.8)
        if arena and arena.has_method("shake"):
                arena.shake(14.0 if raw_dmg >= 8.0 else 10.0)
                FX.burst(arena.fx_layer, global_position + Vector2(0, -30), Color(1.0, 0.4, 0.4), 8, 160.0, 0.4, 0.7)
                FX.screen_flash(arena, Color(1.0, 0.2, 0.2, 0.18), 0.2)
                # آسیب سنگین: هیت‌استاپ کوتاه — وزن ضربه
                if raw_dmg >= 8.0:
                        FX.hit_stop(get_tree(), 0.05, 0.12)
        Game.break_combo()
        if Game.hp <= 0.0:
                _die()

# افکت بصری وقتی شیلد ضربه را جذب می‌کند
func _shield_hit_fx() -> void:
        _vibrate(30, 0.4)
        sprite.modulate = Color(0.6, 0.85, 1.3)
        var tw := create_tween()
        tw.tween_property(sprite, "modulate", Color.WHITE, 0.25)
        spawn_number("شیلد!", Color(0.5, 0.9, 1.0), false, "shield")
        Sfx.play("click", 2.0)
        if arena and is_instance_valid(arena):
                FX.shockwave(arena.fx_layer, global_position + Vector2(0, -10), 50.0, Color(0.5, 0.85, 1.0, 0.8), 0.25)
                FX.burst(arena.fx_layer, global_position + Vector2(0, -20), Color(0.5, 0.85, 1.0), 6, 120.0, 0.3, 0.6, 20.0)

func heal_fx(amount: int) -> void:
        spawn_number("+" + Game.fa_num(amount), Color(0.45, 1.0, 0.5), false, "heal")
        var tw := create_tween()
        tw.tween_property(sprite, "modulate", Color(0.6, 1.0, 0.65), 0.12)
        tw.tween_property(sprite, "modulate", Color.WHITE, 0.25)

func spawn_number(text: String, color: Color, big := false, num_kind := "normal") -> void:
        if arena == null:
                return
        var dn = DamageNumber.new()
        dn.setup(text, color, big, num_kind)
        dn.position = global_position + Vector2(randf_range(-14, 14), -70)
        arena.fx_layer.add_child(dn)

func _die() -> void:
        _vibrate(160, 1.0)
        dead = true
        Anim.death(sprite, BASE_SCALE, 0.7)
        if arena != null and is_instance_valid(arena):
                FX.burst(arena.fx_layer, global_position, Color(0.9, 0.75, 0.5), 24, 280.0, 0.7, 1.2, 200.0)
                FX.shockwave(arena.fx_layer, global_position, 140.0, Color(1, 0.5, 0.3, 0.7), 0.4)
        var tw := create_tween()
        tw.tween_property(shadow, "modulate:a", 0.0, 0.5)
        Game.state = "over"
        Sfx.play("die", 0.0)
        if arena and arena.has_method("on_player_died"):
                arena.on_player_died()

# ─────────────── پیروزی — پرش شادی ───────────────
func play_victory() -> void:
        if dead:
                return
        victory_tween = Anim.victory(sprite, BASE_Y)
        if arena != null and is_instance_valid(arena):
                FX.confetti(arena.fx_layer, global_position + Vector2(0, -60), 50)
