class_name FX
# ─────────────────────────────────────────────────────────────
#  افکت‌های یک‌بارمصرف — شلغم جنگجو
#  پارتیکل، انفجار، قوس برش، دنباله، ستاره، اشک، موج‌شوک،
#  فلش صفحه، کانفتی، هیت‌استاپ + صاعقهٔ زنجیره + حلقهٔ هشدار
#  بهینه‌سازی: استخر شبح‌های دنباله + سقف تعداد افکت زنده
# ─────────────────────────────────────────────────────────────

const DOT := preload("res://assets/images/fx_dot.png")
const RING := preload("res://assets/images/fx_ring.png")
const FLASH := preload("res://assets/images/fx_flash.png")
const STAR := preload("res://assets/images/fx_star.png")
const TEAR := preload("res://assets/images/fx_tear.png")

# ───── سقف افکت‌های زنده برای حفظ فریم‌ریت روی دستگاه‌های ضعیف ─────
# روی موبایل سقف پایین‌تر — جلوگیری از فشار حافظه و کرش
static var _live_fx := 0
static var MAX_LIVE_FX := 150 if OS.has_feature("mobile") else 260

static func fx_budget_ok(amount := 6) -> bool:
        return _live_fx + amount <= MAX_LIVE_FX

static func _free_later(node: Node, t: float) -> void:
        if node == null or not is_instance_valid(node):
                return
        var cb := func():
                if is_instance_valid(node):
                        _live_fx = maxi(0, _live_fx - 1)
                        node.queue_free()
        node.get_tree().create_timer(t).timeout.connect(cb)

# انفجار ذره‌ای رنگی
static func burst(parent: Node, pos: Vector2, color: Color, amount := 10, speed := 180.0,
                                life := 0.5, scl := 1.0, gravity := 320.0, tex: Texture2D = null) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        if not fx_budget_ok(amount):
                return
        _live_fx += 1
        var p := CPUParticles2D.new()
        p.position = pos
        p.texture = DOT if tex == null else tex
        p.amount = amount
        p.lifetime = life
        p.one_shot = true
        p.explosiveness = 1.0
        p.direction = Vector2.RIGHT
        p.spread = 180.0
        p.gravity = Vector2(0, gravity)
        p.initial_velocity_min = speed * 0.35
        p.initial_velocity_max = speed
        p.angular_velocity_min = -200.0
        p.angular_velocity_max = 200.0
        p.scale_amount_min = 0.45 * scl
        p.scale_amount_max = 1.0 * scl
        p.color = color
        parent.add_child(p)
        p.emitting = true
        _free_later(p, life + 0.5)

# دود ملایم رو به بالا
static func puff(parent: Node, pos: Vector2, color := Color(0.75, 0.75, 0.78, 0.8), amount := 5) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        if not fx_budget_ok(amount):
                return
        _live_fx += 1
        var p := CPUParticles2D.new()
        p.position = pos
        p.texture = DOT
        p.amount = amount
        p.lifetime = 0.55
        p.one_shot = true
        p.explosiveness = 1.0
        p.direction = Vector2.UP
        p.spread = 55.0
        p.gravity = Vector2(0, -60)
        p.initial_velocity_min = 30.0
        p.initial_velocity_max = 80.0
        p.scale_amount_min = 0.7
        p.scale_amount_max = 1.5
        p.color = color
        parent.add_child(p)
        p.emitting = true
        _free_later(p, 1.0)

# موج انفجار + فلاش — caller صدا و لرزش را هم می‌دهد
static func explosion(parent: Node, pos: Vector2, radius: float, color := Color(1.0, 0.6, 0.25)) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        # حلقهٔ شوک
        var ring := Sprite2D.new()
        ring.texture = RING
        ring.position = pos
        ring.modulate = color
        ring.scale = Vector2(0.12, 0.12)
        parent.add_child(ring)
        var tw := ring.create_tween()
        tw.set_parallel(true)
        tw.tween_property(ring, "scale", Vector2.ONE * (radius * 2.0 / 160.0), 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        tw.tween_property(ring, "modulate:a", 0.0, 0.28)
        tw.chain().tween_callback(ring.queue_free)
        # فلاش مرکز
        var flash := Sprite2D.new()
        flash.texture = FLASH
        flash.position = pos
        flash.scale = Vector2(radius / 90.0, radius / 90.0)
        flash.modulate = Color(1, 0.95, 0.8, 0.95)
        parent.add_child(flash)
        var tw2 := flash.create_tween()
        tw2.tween_property(flash, "modulate:a", 0.0, 0.18)
        tw2.tween_callback(flash.queue_free)
        # آتش‌بازی ذره‌ای
        burst(parent, pos, color, 18, 320.0, 0.5, 1.1, 420.0)
        burst(parent, pos, Color(1.0, 0.9, 0.5), 10, 220.0, 0.35, 0.8, 420.0)

# ───────── دنبالهٔ گلوله — با استخر برای جلوگیری از churn حافظه ─────────
static var _ghost_pool: Array = []

static func ghost(parent: Node, tex: Texture2D, pos: Vector2, rot: float, scl: Vector2, color: Color, life := 0.18) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        if tex == null:
                return
        var g: Sprite2D
        if _ghost_pool.size() > 0:
                g = _ghost_pool.pop_back()
                if not is_instance_valid(g):
                        g = Sprite2D.new()
        else:
                g = Sprite2D.new()
        g.texture = tex
        g.position = pos
        g.rotation = rot
        g.scale = scl
        g.modulate = color
        g.modulate.a = 0.55
        parent.add_child(g)
        var tw := g.create_tween()
        tw.set_parallel(true)
        tw.tween_property(g, "modulate:a", 0.0, life)
        tw.tween_property(g, "scale", scl * 0.55, life)
        tw.chain().tween_callback(func():
                if is_instance_valid(g):
                        g.get_parent().remove_child(g)
                        _ghost_pool.append(g))

# قوس برش سلاح سرد
static func arc_slash(parent: Node, pos: Vector2, aim_angle: float, arc_deg: float, reach: float, color := Color(1, 1, 1, 0.32)) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        var fan := PackedVector2Array()
        fan.append(Vector2.ZERO)
        var half := deg_to_rad(arc_deg) * 0.5
        var seg := 14
        for i in seg + 1:
                var a: float = aim_angle - half + (2.0 * half) * i / seg
                fan.append(Vector2(cos(a), sin(a)) * reach)
        var poly := Polygon2D.new()
        poly.polygon = fan
        poly.position = pos
        poly.color = color
        parent.add_child(poly)
        var tw := poly.create_tween()
        tw.set_parallel(true)
        tw.tween_property(poly, "scale", Vector2(1.18, 1.18), 0.14)
        tw.tween_property(poly, "color:a", 0.0, 0.16)
        tw.chain().tween_callback(poly.queue_free)
        # لبهٔ درخشان قوس — یک خط نازک سفید روی محیط
        var edge := Line2D.new()
        edge.width = 3.0
        edge.default_color = Color(1, 1, 1, 0.8)
        edge.joint_mode = Line2D.LINE_JOINT_ROUND
        edge.begin_cap_mode = Line2D.LINE_CAP_ROUND
        edge.end_cap_mode = Line2D.LINE_CAP_ROUND
        for i in seg + 1:
                var a: float = aim_angle - half + (2.0 * half) * i / seg
                edge.add_point(Vector2(cos(a), sin(a)) * reach)
        edge.position = pos
        parent.add_child(edge)
        var tw2 := edge.create_tween()
        tw2.set_parallel(true)
        tw2.tween_property(edge, "width", 0.5, 0.18)
        tw2.tween_property(edge, "default_color:a", 0.0, 0.18)
        tw2.chain().tween_callback(edge.queue_free)

# ستاره‌های گیجی
static func stars(parent: Node, pos: Vector2) -> void:
        burst(parent, pos, Color(1, 1, 1), 6, 60.0, 0.6, 1.0, -40.0, STAR)

# قطره‌های اشک
static func tears(parent: Node, pos: Vector2) -> void:
        burst(parent, pos, Color(0.7, 0.9, 1.0), 10, 90.0, 0.7, 1.0, 260.0, TEAR)

# موج‌شوک حلقه‌ای — برای ضربات سنگین / فرود باس
static func shockwave(parent: Node, pos: Vector2, max_radius: float, color := Color(1, 1, 1, 0.9), life := 0.35) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        var ring := Sprite2D.new()
        ring.texture = RING
        ring.position = pos
        ring.modulate = color
        ring.scale = Vector2(0.1, 0.1)
        parent.add_child(ring)
        var tw := ring.create_tween()
        tw.set_parallel(true)
        tw.tween_property(ring, "scale", Vector2.ONE * (max_radius * 2.0 / 160.0), life).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        tw.tween_property(ring, "modulate:a", 0.0, life)
        tw.chain().tween_callback(ring.queue_free)

# فلش صفحهٔ رنگی — کل صفحه را برای لحظه‌ای رنگ می‌کند
static func screen_flash(arena: Node2D, color: Color, life := 0.18) -> void:
        if arena == null or not is_instance_valid(arena):
                return
        # روی نقشهٔ بی‌نهایت، فلش باید مرکز صفحه را دنبال کند
        var host: Node2D = arena
        if host.get("_screen_rig") != null:
                host = host.get("_screen_rig")
        var flash := Polygon2D.new()
        flash.polygon = PackedVector2Array([
                Vector2(-1280, -720), Vector2(1280, -720),
                Vector2(1280, 720), Vector2(-1280, 720)])
        flash.color = Color(color.r, color.g, color.b, 0.0)
        flash.z_index = 20
        host.add_child(flash)
        var tw := flash.create_tween()
        tw.tween_property(flash, "color:a", color.a, life * 0.4)
        tw.tween_property(flash, "color:a", 0.0, life * 0.6)
        tw.tween_callback(flash.queue_free)

# کانفتی پیروزی
static func confetti(parent: Node, pos: Vector2, amount := 40) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        var p := CPUParticles2D.new()
        p.position = pos
        p.texture = STAR
        p.amount = amount
        p.lifetime = 1.8
        p.one_shot = true
        p.explosiveness = 1.0
        p.direction = Vector2.UP
        p.spread = 70.0
        p.gravity = Vector2(0, 380)
        p.initial_velocity_min = 200.0
        p.initial_velocity_max = 420.0
        p.angular_velocity_min = -360.0
        p.angular_velocity_max = 360.0
        p.scale_amount_min = 0.6
        p.scale_amount_max = 1.4
        p.color = Color(1, 0.9, 0.4)
        parent.add_child(p)
        p.emitting = true
        var colors := [Color(1, 0.4, 0.4), Color(0.4, 1, 0.6), Color(0.5, 0.7, 1), Color(1, 0.85, 0.3), Color(0.9, 0.5, 1)]
        for i in colors.size():
                var pp := CPUParticles2D.new()
                pp.position = pos + Vector2(randf_range(-120, 120), randf_range(-40, 40))
                pp.texture = STAR
                pp.amount = int(amount / 4)
                pp.lifetime = 1.8
                pp.one_shot = true
                pp.explosiveness = 1.0
                pp.direction = Vector2.UP
                pp.spread = 70.0
                pp.gravity = Vector2(0, 380)
                pp.initial_velocity_min = 180.0
                pp.initial_velocity_max = 400.0
                pp.angular_velocity_min = -360.0
                pp.angular_velocity_max = 360.0
                pp.scale_amount_min = 0.5
                pp.scale_amount_max = 1.2
                pp.color = colors[i]
                parent.add_child(pp)
                pp.emitting = true
                _free_later(pp, 2.5)
        _free_later(p, 2.5)

# هیت‌استاپ — فریز کوتاه کل بازی برای «وزن» ضربات سنگین
static func hit_stop(tree: SceneTree, duration := 0.06, scale := 0.05) -> void:
        if tree == null:
                return
        Engine.time_scale = scale
        var restore := func():
                Engine.time_scale = 1.0
        # ignore_time_scale = true → تایمر در زمان واقعی می‌شمارد
        tree.create_timer(duration, true, false, true).timeout.connect(restore)

# جرقهٔ درخشان برخورد — برای کریتیکال‌ها
static func spark_burst(parent: Node, pos: Vector2, color := Color(1, 0.95, 0.7), amount := 8) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        if not fx_budget_ok(amount + 1):
                return
        _live_fx += 1
        # فلاش ستاره‌ای
        var f := Sprite2D.new()
        f.texture = FLASH
        f.position = pos
        f.scale = Vector2(0.5, 0.5)
        f.modulate = Color(color.r, color.g, color.b, 0.95)
        parent.add_child(f)
        var tw := f.create_tween()
        tw.set_parallel(true)
        tw.tween_property(f, "scale", Vector2(1.4, 1.4), 0.12)
        tw.tween_property(f, "modulate:a", 0.0, 0.18)
        tw.chain().tween_callback(f.queue_free)
        # ذرات تند
        burst(parent, pos, color, amount, 260.0, 0.28, 0.9, 120.0)

# ───────── صاعقهٔ زنجیره — بین چند نقطه با خط دندانه‌ای ─────────
static func chain_lightning(parent: Node, points: Array, color := Color(1.0, 0.9, 0.4, 0.95)) -> void:
        if parent == null or not is_instance_valid(parent) or points.size() < 2:
                return
        for layer in 2:
                var line := Line2D.new()
                line.width = 6.0 if layer == 0 else 2.5
                line.default_color = Color(1, 1, 0.9, 0.35) if layer == 0 else color
                line.joint_mode = Line2D.LINE_JOINT_SHARP
                line.begin_cap_mode = Line2D.LINE_CAP_ROUND
                line.end_cap_mode = Line2D.LINE_CAP_ROUND
                for i in points.size() - 1:
                        var a: Vector2 = points[i]
                        var b: Vector2 = points[i + 1]
                        var segs := 6
                        line.add_point(a)
                        for s in range(1, segs):
                                var t := float(s) / segs
                                var p := a.lerp(b, t)
                                p += Vector2(randf_range(-16, 16), randf_range(-16, 16))
                                line.add_point(p)
                        line.add_point(b)
                parent.add_child(line)
                var tw := line.create_tween()
                tw.set_parallel(true)
                tw.tween_property(line, "modulate:a", 0.0, 0.22)
                tw.tween_property(line, "width", 0.5, 0.22)
                tw.chain().tween_callback(line.queue_free)
        # جرقه در هر نقطهٔ گره
        for p in points:
                spark_burst(parent, p, color, 4)

# ───────── حلقهٔ هشدار — برای پرتاب شهاب/تار دشمن ─────────
static func warning_ring(parent: Node, pos: Vector2, radius: float, dur: float, color := Color(1.0, 0.3, 0.25, 0.85)) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        var ring := Sprite2D.new()
        ring.texture = RING
        ring.position = pos
        ring.modulate = color
        ring.scale = Vector2(radius * 2.0 / 160.0, radius * 2.0 / 160.0)
        parent.add_child(ring)
        # پالس تند هشدار
        var tw := ring.create_tween()
        tw.set_loops(int(dur / 0.25) + 1)
        tw.tween_property(ring, "modulate:a", 0.35, 0.12)
        tw.tween_property(ring, "modulate:a", 0.9, 0.12)
        _free_later(ring, dur)

# ───────── مکش سایه — برای تلپورت ─────────
static func teleport_poof(parent: Node, pos: Vector2, color := Color(0.6, 0.45, 1.0, 0.9)) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        shockwave(parent, pos, 70.0, color, 0.3)
        burst(parent, pos, color, 12, 160.0, 0.4, 0.8, -60.0)

# ───────── متن شناور بزرگ — برای پیام‌های رویداد میدان ─────────
static func float_banner(parent: Node, pos: Vector2, text: String, color := Color(1, 0.85, 0.4)) -> void:
        if parent == null or not is_instance_valid(parent):
                return
        var lb := Label.new()
        lb.text = text
        lb.add_theme_font_override("font", load("res://assets/fonts/Vazirmatn-Black.ttf"))
        lb.add_theme_font_size_override("font_size", 34)
        lb.add_theme_color_override("font_color", color)
        lb.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        lb.add_theme_constant_override("outline_size", 6)
        lb.position = pos
        parent.add_child(lb)
        var tw := lb.create_tween()
        tw.set_parallel(true)
        tw.tween_property(lb, "position:y", lb.position.y - 60.0, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
        tw.tween_property(lb, "modulate:a", 0.0, 0.4).set_delay(0.7)
        tw.chain().tween_callback(lb.queue_free)
