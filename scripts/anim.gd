class_name Anim
# ─────────────────────────────────────────────────────────────
#  کتابخانهٔ انیمیشن رویه‌ای چندلایه — شلغم جنگجو
#  بدون spritesheet: با باب/اسکواش/تاب/لرزش/خاک‌پا/هیت‌استاپ
#  همهٔ توابع static هستند و روی sprite تکی کار می‌کنند.
# ─────────────────────────────────────────────────────────────

# وضعیت‌های انیمیشن کاراکتر
enum S { IDLE, WALK, RUN, HURT, ATTACK, DIE, VICTORY, SPAWN }

# ───────────────────────── حرکت: راه‌رفتن / دویدن ─────────────────────────
# phase: زمان انیمیشن (هر فریم اضافه می‌شود)، speed_ratio: ۰..۱
static func walk(sprite: Sprite2D, phase: float, speed_ratio: float, vel: Vector2,
                                base_scale := 0.45, base_y := -6.0) -> void:
        var intensity := 0.4 + speed_ratio * 0.6
        sprite.position.y = base_y + sin(phase) * 5.0 * intensity
        sprite.rotation = sin(phase * 0.5) * 0.06 + vel.x * 0.0004
        var sq := sin(phase * 2.0)
        sprite.scale.y = base_scale * (1.0 - speed_ratio * 0.05 + sq * 0.025)
        sprite.scale.x = base_scale * (1.0 + speed_ratio * 0.06 - sq * 0.02)
        if absf(vel.x) > 10.0:
                sprite.flip_h = vel.x < 0

# دویدن = راه‌رفتن شدیدتر + کمی خم‌روبه‌جلو
static func run(sprite: Sprite2D, phase: float, speed_ratio: float, vel: Vector2,
                                base_scale := 0.45, base_y := -6.0) -> void:
        walk(sprite, phase * 1.4, clampf(speed_ratio, 0.5, 1.0), vel, base_scale, base_y)
        sprite.rotation += 0.08 * signf(vel.x if absf(vel.x) > 10 else 0.0)

# ───────────────────────── سکون: تنفس آرام ─────────────────────────
static func idle(sprite: Sprite2D, t_sec: float, base_scale := 0.45, base_y := -6.0) -> void:
        var breathe := sin(t_sec * 2.6) * 0.018
        var sway := sin(t_sec * 1.3) * 0.01
        sprite.position.y = move_toward(sprite.position.y, base_y, 0.6)
        sprite.rotation = move_toward(sprite.rotation, sway, 0.01)
        sprite.scale.y = move_toward(sprite.scale.y, base_scale + breathe, 0.01)
        sprite.scale.x = move_toward(sprite.scale.x, base_scale - breathe * 0.6, 0.01)

# ───────────────────────── ضربه خوردن: فلش قرمز + لرزش + عقب‌نشانی ─────────────────────────
# یک tween برمی‌گرداند تا caller بتواند آن را زنجیره کند
static func hurt(sprite: Sprite2D, base_scale := 0.45) -> Tween:
        sprite.modulate = Color(1.0, 0.35, 0.35)
        var tw := sprite.create_tween()
        tw.set_parallel(true)
        tw.tween_property(sprite, "modulate", Color.WHITE, 0.3)
        # لرزش سریع افقی
        var sx := sprite.position.x
        for i in 4:
                tw.parallel().tween_property(sprite, "position:x",
                        sx + (6.0 if i % 2 == 0 else -6.0), 0.04)
        tw.parallel().tween_property(sprite, "position:x", sx, 0.06)
        # اسکواش ضربه
        tw.parallel().tween_property(sprite, "scale",
                Vector2(base_scale * 1.18, base_scale * 0.84), 0.08)
        tw.parallel().tween_property(sprite, "scale",
                Vector2(base_scale, base_scale), 0.18).set_delay(0.08)
        return tw

# ───────────────────────── حمله: لگد به عقب + اسکواش ─────────────────────────
# impulse روی sprite.position اعمال می‌شود؛ caller باید آن را هر فریم fade کند
static func attack_recoil(sprite: Sprite2D, dir: Vector2, strength: float,
                                base_x := 0.0, base_y := -6.0) -> void:
        var off := -dir * strength * 0.35
        sprite.position.x = base_x + off.x
        sprite.position.y = base_y + off.y

# ───────────────────────── مرگ: چرخش + کوچک‌شدن + محو ─────────────────────────
static func death(sprite: Sprite2D, base_scale := 0.45, duration := 0.7) -> Tween:
        var tw := sprite.create_tween()
        tw.set_parallel(true)
        tw.tween_property(sprite, "scale", Vector2(0.05, 0.05), duration).set_trans(Tween.TRANS_BACK)
        tw.tween_property(sprite, "rotation", 1.6, duration)
        tw.tween_property(sprite, "modulate:a", 0.2, duration)
        return tw

# ───────────────────────── پیروزی: پرش شادی + درخشش ─────────────────────────
static func victory(sprite: Sprite2D, base_y := -6.0) -> Tween:
        var tw := sprite.create_tween().set_loops(0)
        tw.tween_property(sprite, "position:y", base_y - 18.0, 0.28).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
        tw.tween_property(sprite, "position:y", base_y, 0.28).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
        return tw

# ───────────────────────── فرود: اسکواش سریع ─────────────────────────
static func landing_squash(sprite: Sprite2D, base_scale := 0.45, base_y := -6.0) -> void:
        var tw := sprite.create_tween()
        tw.set_parallel(true)
        tw.tween_property(sprite, "scale",
                Vector2(base_scale * 1.22, base_scale * 0.78), 0.07)
        tw.parallel().tween_property(sprite, "scale",
                Vector2(base_scale, base_scale), 0.16).set_delay(0.07)

# ───────────────────────── ظاهرشدن: پاف گردوغبار + بزرگ‌شدن ─────────────────────────
static func spawn_pop(node: Node2D, sprite: Sprite2D, base_scale: Vector2) -> void:
        node.modulate.a = 0.0
        node.scale = Vector2(0.4, 0.4)
        sprite.scale = base_scale
        var tw := node.create_tween()
        tw.set_parallel(true)
        tw.tween_property(node, "modulate:a", 1.0, 0.35)
        tw.tween_property(node, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ───────────────────────── هالهٔ نخبه: حلقهٔ پالس ─────────────────────────
# یک نود زیر-parent می‌سازد که خودش را حذف می‌کند؛ رنگ پالس می‌زند
static func elite_aura(parent: Node, radius: float, color: Color) -> Node2D:
        if parent == null or not is_instance_valid(parent):
                return null
        var ring := Sprite2D.new()
        ring.texture = preload("res://assets/images/fx_ring.png")
        ring.modulate = color
        ring.scale = Vector2(radius / 80.0, radius / 80.0)
        ring.z_index = -1
        parent.add_child(ring)
        var tw := ring.create_tween().set_loops(0)
        tw.tween_property(ring, "modulate:a", 0.25, 0.5).set_trans(Tween.TRANS_SINE)
        tw.tween_property(ring, "modulate:a", 0.7, 0.5).set_trans(Tween.TRANS_SINE)
        # ذرات ریز چرخان
        var p := CPUParticles2D.new()
        p.texture = preload("res://assets/images/fx_dot.png")
        p.amount = 10
        p.lifetime = 1.2
        p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
        p.emission_sphere_radius = radius
        p.direction = Vector2(0, -1)
        p.spread = 30.0
        p.gravity = Vector2.ZERO
        p.initial_velocity_min = 10.0
        p.initial_velocity_max = 30.0
        p.scale_amount_min = 0.3
        p.scale_amount_max = 0.6
        p.color = color
        p.z_index = -1
        parent.add_child(p)
        p.emitting = true
        return ring

# ───────────────────────── خاک‌پا: پاف خاک زیر پای کاراکتر ─────────────────────────
# فاصلهٔ بین پاف‌ها را caller کنترل می‌کند (مثلاً هر ۰.۳ ثانیه هنگام راه‌رفتن)
static func footstep_dust(parent: Node, pos: Vector2, color := Color(0.8, 0.75, 0.65, 0.7)) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        var p := CPUParticles2D.new()
        p.position = pos
        p.texture = preload("res://assets/images/fx_dot.png")
        p.amount = 4
        p.lifetime = 0.4
        p.one_shot = true
        p.explosiveness = 1.0
        p.direction = Vector2.UP
        p.spread = 60.0
        p.gravity = Vector2(0, -40)
        p.initial_velocity_min = 20.0
        p.initial_velocity_max = 50.0
        p.scale_amount_min = 0.4
        p.scale_amount_max = 0.8
        p.color = color
        parent.add_child(p)
        p.emitting = true
        var cb := func():
                if is_instance_valid(p):
                        p.queue_free()
        p.get_tree().create_timer(0.9).timeout.connect(cb)

# ───────────────────────── هیت‌استاپ: فریز کوتاه کل بازی ─────────────────────────
# برای ضربات سنگین — از نسخهٔ اصلی در FX استفاده می‌کند
static func hit_stop(tree: SceneTree, duration: float, scale := 0.06) -> void:
        FX.hit_stop(tree, duration, scale)
