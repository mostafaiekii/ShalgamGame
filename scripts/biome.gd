class_name Biome
# ─────────────────────────────────────────────────────────────
#  سیستم بایوم — ۸ محیط بصری که هر ۱۰ موج می‌چرخند
#  روز / غروب / شب / مه / طوفان / زمستان / جشن برداشت / جهنم فلفلی
#  هر بایوم: تینت زمین، مه، ذرات محیطی، تینت دشمن، پیچ صدا، پس‌زمینه
# ─────────────────────────────────────────────────────────────

enum ID { DAY, DAWN, NIGHT, FOG, STORM, WINTER, FESTIVAL, INFERNO }

const DEFS := {
        ID.DAY: {
                "name": "باغچهٔ روز", "ground_mod": Color(1.0, 1.0, 1.0, 1.0),
                "fog_color": Color(1.0, 0.95, 0.8, 0.0), "fog_alpha": 0.0,
                "ambient": "none", "enemy_tint": Color.WHITE, "music_pitch": 1.0,
                "bg_texture": "", "accent": Color(0.25, 0.74, 0.70),
        },
        ID.DAWN: {
                "name": "سحر باغچه", "ground_mod": Color(1.08, 0.94, 0.9, 1.0),
                "fog_color": Color(1.0, 0.72, 0.45, 1.0), "fog_alpha": 0.16,
                "ambient": "petals", "enemy_tint": Color(1.06, 0.98, 0.96), "music_pitch": 1.02,
                "bg_texture": "res://assets/images/biome/bg_dawn.png", "accent": Color(1.0, 0.68, 0.45),
        },
        ID.NIGHT: {
                "name": "باغچهٔ شب", "ground_mod": Color(0.7, 0.75, 0.95, 1.0),
                "fog_color": Color(0.15, 0.2, 0.45, 1.0), "fog_alpha": 0.28,
                "ambient": "fireflies", "enemy_tint": Color(0.9, 0.92, 1.1),
                "music_pitch": 0.92, "bg_texture": "res://assets/images/biome/bg_night.png",
                "accent": Color(0.55, 0.7, 1.0),
        },
        ID.FOG: {
                "name": "مه صبحگاهی", "ground_mod": Color(0.88, 0.9, 0.92, 1.0),
                "fog_color": Color(0.75, 0.8, 0.85, 1.0), "fog_alpha": 0.3,
                "ambient": "fogmotes", "enemy_tint": Color(0.94, 0.96, 0.98),
                "music_pitch": 0.96, "bg_texture": "res://assets/images/biome/bg_fog.png",
                "accent": Color(0.72, 0.78, 0.85),
        },
        ID.STORM: {
                "name": "طوفان باغچه", "ground_mod": Color(0.75, 0.78, 0.82, 1.0),
                "fog_color": Color(0.35, 0.38, 0.42, 1.0), "fog_alpha": 0.22,
                "ambient": "rain", "enemy_tint": Color(0.9, 0.92, 0.98),
                "music_pitch": 0.96, "bg_texture": "res://assets/images/biome/bg_storm.png",
                "accent": Color(0.7, 0.85, 0.95),
        },
        ID.WINTER: {
                "name": "زمستان باغچه", "ground_mod": Color(0.92, 0.95, 1.05, 1.0),
                "fog_color": Color(0.85, 0.9, 1.0, 1.0), "fog_alpha": 0.18,
                "ambient": "snow", "enemy_tint": Color(0.92, 0.95, 1.08),
                "music_pitch": 0.9, "bg_texture": "res://assets/images/biome/bg_winter.png",
                "accent": Color(0.75, 0.85, 1.0),
        },
        ID.FESTIVAL: {
                "name": "جشن برداشت", "ground_mod": Color(1.12, 1.0, 0.82, 1.0),
                "fog_color": Color(1.0, 0.7, 0.3, 1.0), "fog_alpha": 0.22,
                "ambient": "confetti", "enemy_tint": Color(1.1, 1.05, 0.95),
                "music_pitch": 1.06, "bg_texture": "res://assets/images/biome/bg_festival.png",
                "accent": Color(1.0, 0.78, 0.3),
        },
        ID.INFERNO: {
                "name": "جهنم فلفلی", "ground_mod": Color(1.05, 0.82, 0.72, 1.0),
                "fog_color": Color(0.7, 0.25, 0.12, 1.0), "fog_alpha": 0.26,
                "ambient": "embers", "enemy_tint": Color(1.12, 0.9, 0.85),
                "music_pitch": 0.88, "bg_texture": "res://assets/images/biome/bg_inferno.png",
                "accent": Color(1.0, 0.45, 0.25),
        },
}

# چرخهٔ بایوم‌ها در ۱۰۰ موج — هر ۱۰ موج یکی
const CYCLE := [ID.DAY, ID.DAWN, ID.NIGHT, ID.FOG, ID.STORM, ID.WINTER, ID.FESTIVAL, ID.INFERNO]

# نقشهٔ موج → بایوم
static func for_wave(wave: int) -> int:
        var idx := int((wave - 1) / 10) % CYCLE.size()
        return CYCLE[idx]

static func get_def(biome_id: int) -> Dictionary:
        return DEFS[biome_id]

static func name_of(biome_id: int) -> String:
        return DEFS[biome_id]["name"]

# ───────── اعمال بایوم روی میدان: تینت زمین + مه + ذرات محیطی ─────────
# این تابع نودهای لازم را روی arena می‌سازد و برمی‌گرداند تا caller پاکشان کند
# (مپ بی‌نهایت: نودها روی مرکز دید دوربین ساخته می‌شوند و arena آن‌ها را دنبال می‌کند)
static func apply(arena: Node2D, biome_id: int) -> Array:
        var def: Dictionary = DEFS[biome_id]
        var created: Array = []
        if arena == null or not is_instance_valid(arena):
                return created
        var cam_pos := Vector2.ZERO
        if "camera" in arena and arena.camera != null and is_instance_valid(arena.camera):
                cam_pos = arena.camera.global_position

        # ۱) اورلِی پس‌زمینهٔ بایوم (با کمرنگ کردن)
        if def["bg_texture"] != "":
                var bg := Sprite2D.new()
                bg.texture = load(def["bg_texture"])
                bg.centered = true
                bg.position = cam_pos
                bg.z_index = -9
                bg.modulate = Color(1, 1, 1, 0.55)
                arena.add_child(bg)
                created.append(bg)

        # ۲) لایهٔ مه رنگی بالای همه (زیر FX) — Polygon2D برای رندر مطمئن زیر Node2D
        var fog := Polygon2D.new()
        fog.polygon = PackedVector2Array([
                Vector2(-1280, -720), Vector2(1280, -720),
                Vector2(1280, 720), Vector2(-1280, 720)])
        fog.position = cam_pos
        fog.color = Color(def["fog_color"].r, def["fog_color"].g, def["fog_color"].b, def["fog_alpha"])
        fog.z_index = 8
        arena.add_child(fog)
        created.append(fog)

        # ۳) ذرات محیطی
        var amb: String = def["ambient"]
        if amb != "none":
                var p := _make_ambient(amb)
                if p != null:
                        p.position = cam_pos
                        p.z_index = 7
                        arena.add_child(p)
                        created.append(p)
                        p.emitting = true

        # ۴) رعد طوفان — تایمر فلش سفید
        if biome_id == ID.STORM:
                var storm_timer := Timer.new()
                storm_timer.name = "StormLightningTimer"
                storm_timer.wait_time = 4.0
                storm_timer.one_shot = false
                storm_timer.autostart = true
                arena.add_child(storm_timer)
                storm_timer.timeout.connect(func():
                        _lightning_flash(arena))
                created.append(storm_timer)

        # ۵) ذره‌های آتش جهنم فلفلی — جرقه‌های پراکنده دور شلغم
        if biome_id == ID.INFERNO:
                var em := Timer.new()
                em.name = "EmberSparkTimer"
                em.wait_time = 1.6
                em.one_shot = false
                em.autostart = true
                arena.add_child(em)
                em.timeout.connect(func():
                        if arena != null and is_instance_valid(arena):
                                var c := Vector2.ZERO
                                if "camera" in arena and arena.camera != null and is_instance_valid(arena.camera):
                                        c = arena.camera.global_position
                                FX.burst(arena.fx_layer,
                                        c + Vector2(randf_range(-1200, 1200), randf_range(-650, 650)),
                                        Color(1.0, 0.45, 0.15, 0.8), 6, 120.0, 0.5, 0.8, -120.0))
                created.append(em)

        return created

# فلش رعد — یک چندضلعی سفید که سریع محو می‌شود
static func _lightning_flash(arena: Node2D) -> void:
        if arena == null or not is_instance_valid(arena):
                return
        var cam_pos := Vector2.ZERO
        if "camera" in arena and arena.camera != null and is_instance_valid(arena.camera):
                cam_pos = arena.camera.global_position
        var flash := Polygon2D.new()
        flash.polygon = PackedVector2Array([
                Vector2(-1280, -720), Vector2(1280, -720),
                Vector2(1280, 720), Vector2(-1280, 720)])
        flash.position = cam_pos
        flash.color = Color(0.9, 0.95, 1.0, 0.0)
        flash.z_index = 9
        arena.add_child(flash)
        var tw := flash.create_tween()
        tw.tween_property(flash, "color:a", 0.55, 0.06)
        tw.tween_property(flash, "color:a", 0.0, 0.22)
        tw.tween_callback(flash.queue_free)

static func _make_ambient(kind: String) -> CPUParticles2D:
        var p := CPUParticles2D.new()
        p.amount = 60
        p.lifetime = 4.0
        p.explosiveness = 0.0
        p.local_coords = false
        p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
        p.emission_rect_extents = Vector2(1280, 720)
        p.gravity = Vector2.ZERO
        match kind:
                "fireflies":
                        p.texture = preload("res://assets/images/fx_dot.png")
                        p.amount = 40
                        p.lifetime = 3.5
                        p.direction = Vector2(0, -1)
                        p.spread = 30.0
                        p.initial_velocity_min = 8.0
                        p.initial_velocity_max = 22.0
                        p.scale_amount_min = 0.3
                        p.scale_amount_max = 0.6
                        p.color = Color(1.0, 0.95, 0.55)
                "rain":
                        p.texture = preload("res://assets/images/fx_tear.png")
                        p.amount = 120
                        p.lifetime = 1.2
                        p.direction = Vector2(-0.25, 1.0)
                        p.spread = 8.0
                        p.gravity = Vector2(0, 900)
                        p.initial_velocity_min = 600.0
                        p.initial_velocity_max = 800.0
                        p.scale_amount_min = 0.4
                        p.scale_amount_max = 0.8
                        p.color = Color(0.7, 0.85, 1.0, 0.5)
                "confetti":
                        p.texture = preload("res://assets/images/fx_star.png")
                        p.amount = 35
                        p.lifetime = 5.0
                        p.direction = Vector2(0, 1)
                        p.spread = 30.0
                        p.gravity = Vector2(0, 60)
                        p.initial_velocity_min = 15.0
                        p.initial_velocity_max = 40.0
                        p.angular_velocity_min = -180.0
                        p.angular_velocity_max = 180.0
                        p.scale_amount_min = 0.4
                        p.scale_amount_max = 0.9
                        p.color = Color(1, 0.9, 0.5)
                "snow":
                        p.texture = preload("res://assets/images/fx_dot.png")
                        p.amount = 90
                        p.lifetime = 6.0
                        p.direction = Vector2(0, 1)
                        p.spread = 18.0
                        p.gravity = Vector2(0, 40)
                        p.initial_velocity_min = 30.0
                        p.initial_velocity_max = 70.0
                        p.scale_amount_min = 0.25
                        p.scale_amount_max = 0.5
                        p.color = Color(1, 1, 1, 0.75)
                "embers":
                        p.texture = preload("res://assets/images/fx_dot.png")
                        p.amount = 55
                        p.lifetime = 3.2
                        p.direction = Vector2(0, -1)
                        p.spread = 40.0
                        p.gravity = Vector2(0, -70)
                        p.initial_velocity_min = 30.0
                        p.initial_velocity_max = 90.0
                        p.scale_amount_min = 0.2
                        p.scale_amount_max = 0.45
                        p.color = Color(1.0, 0.5, 0.2, 0.8)
                "petals":
                        p.texture = preload("res://assets/images/fx_star.png")
                        p.amount = 28
                        p.lifetime = 5.5
                        p.direction = Vector2(-0.4, 1)
                        p.spread = 24.0
                        p.gravity = Vector2(0, 25)
                        p.initial_velocity_min = 25.0
                        p.initial_velocity_max = 55.0
                        p.angular_velocity_min = -140.0
                        p.angular_velocity_max = 140.0
                        p.scale_amount_min = 0.3
                        p.scale_amount_max = 0.6
                        p.color = Color(1.0, 0.75, 0.8, 0.85)
                "fogmotes":
                        p.texture = preload("res://assets/images/fx_dot.png")
                        p.amount = 50
                        p.lifetime = 5.0
                        p.direction = Vector2(1, 0)
                        p.spread = 30.0
                        p.gravity = Vector2.ZERO
                        p.initial_velocity_min = 10.0
                        p.initial_velocity_max = 30.0
                        p.scale_amount_min = 0.5
                        p.scale_amount_max = 1.1
                        p.color = Color(0.92, 0.95, 1.0, 0.28)
                _:
                        return null
        return p
