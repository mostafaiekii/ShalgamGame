extends Node2D
# ─────────────────────────────────────────────────────────────
#  میدان نبرد — زمین/دیوارها/دوربین، اسپاون دشمن‌ها، بایوم،
#  اصلاح‌گر موج، موج‌های باس (هر ۱۰ موج)، رویدادهای میانهٔ موج
#  (باران فیروزه / دستهٔ نخبه)، استخر گلوله برای کارایی
# ─────────────────────────────────────────────────────────────

const EnemyScript := preload("res://scripts/enemy.gd")
const PlayerScript := preload("res://scripts/player.gd")
const PickupScript := preload("res://scripts/pickup.gd")
const CompanionScript := preload("res://scripts/companion.gd")
const BulletScript := preload("res://scripts/bullet.gd")

const ARENA_W := 2560.0   # اندازهٔ بافت زمین (تایل تکرارشونده)
const ARENA_H := 1440.0
const GROUND_REGION := 3.0   # ۳×۳ تایل زمین همیشه دور بازیکن

signal wave_started(wave: int, duration: float, biome_id: int, mod_id: int)
signal wave_finished
signal player_died
signal boss_died

var player: CharacterBody2D
var camera: Camera2D
var enemies: Node2D
var projectiles: Node2D
var pickups: Node2D
var fx_layer: Node2D
var companions_layer: Node2D
var pickup_script = PickupScript
var ground_sprite: Sprite2D
var _screen_rig: Node2D   # گره‌ای که همیشه مرکز صفحه را دنبال می‌کند (مه/پس‌زمینه/فلش)
var _leash_t := 1.0

var wave_running := false
var _time_left := 0.0
var _spawn_t := 1.0
var _shake := 0.0
var boss_ref: CharacterBody2D = null
var is_boss_wave := false

# دوربین زنده — لید حرکت + زوم پویا (پانچ دَش/ورود باس)
var _cam_look := Vector2.ZERO
var _zoom_kick := 0.0

# رویدادهای میانهٔ موج
var _event_slots: Array = []   # نسبت‌های زمانی رخداد (0..1)
var _event_i := 0

# بایوم فعلی
var biome_id: int = Biome.ID.DAY
var mod_id: int = WaveMod.ID.NORMAL
var _biome_nodes: Array = []

# استخر گلوله
var _bullet_pool: Array = []

func _ready() -> void:
        _screen_rig = Node2D.new()
        _screen_rig.name = "ScreenRig"
        add_child(_screen_rig)
        _build_ground()

        enemies = Node2D.new(); enemies.name = "Enemies"; add_child(enemies)
        projectiles = Node2D.new(); projectiles.name = "Projectiles"; add_child(projectiles)
        pickups = Node2D.new(); pickups.name = "Pickups"; add_child(pickups)
        fx_layer = Node2D.new(); fx_layer.name = "Fx"; add_child(fx_layer)
        companions_layer = Node2D.new(); companions_layer.name = "Companions"; add_child(companions_layer)

        player = PlayerScript.new()
        player.name = "Player"
        player.arena = self
        player.position = Vector2.ZERO
        add_child(player)
        player.build_weapons()

        camera = Camera2D.new()
        camera.zoom = Vector2(0.5, 0.5)
        # دوربین نرم — با تأخیر کوتاه دنبال شلغم می‌رود (حس لطیف)
        camera.position_smoothing_enabled = true
        camera.position_smoothing_speed = 5.5
        add_child(camera)
        camera.make_current()

        _apply_biome(1)

        # جلوه‌های پاداش — لول‌آپ انفجاری و قلب جایزهٔ کامبو
        Game.leveled_up.connect(_on_leveled_up)
        Game.combo_reward.connect(_on_combo_reward)

# ───────── استخر گلوله ─────────
func get_bullet() -> Node2D:
        while _bullet_pool.size() > 0:
                var b = _bullet_pool.pop_back()
                if b != null and is_instance_valid(b):
                        b.reset_for_reuse()
                        return b
        return BulletScript.new()

func release_bullet(b) -> void:
        if b != null and is_instance_valid(b):
                _bullet_pool.append(b)

func _build_ground() -> void:
        ground_sprite = Sprite2D.new()
        ground_sprite.texture = load("res://assets/images/ground.png")
        ground_sprite.centered = true
        ground_sprite.position = Vector2.ZERO
        ground_sprite.z_index = -10
        # نقشهٔ بی‌نهایت: بافت تکرارشونده — quad بزرگ دور بازیکن، UV ثابت در جهان
        ground_sprite.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
        ground_sprite.region_enabled = true
        ground_sprite.region_rect = Rect2(Vector2.ZERO, Vector2(ARENA_W * GROUND_REGION, ARENA_H * GROUND_REGION))
        add_child(ground_sprite)

# ─────────────── بایوم ───────────────
func _apply_biome(wave: int) -> void:
        var new_biome := Biome.for_wave(wave)
        if new_biome == biome_id and _biome_nodes.size() > 0:
                return
        for n in _biome_nodes:
                if n != null and is_instance_valid(n):
                        n.queue_free()
        _biome_nodes.clear()
        biome_id = new_biome
        var bdef: Dictionary = Biome.get_def(biome_id)
        if ground_sprite != null:
                ground_sprite.modulate = bdef["ground_mod"]
        var created: Array = Biome.apply(self, biome_id, _screen_rig)
        _biome_nodes = created
        for e in get_tree().get_nodes_in_group("enemies"):
                if is_instance_valid(e):
                        e._update_look() if e.has_method("_update_look") else null

# ─────────────── چرخهٔ موج ───────────────
func start_wave(w: int) -> void:
        Game.wave = w
        is_boss_wave = WaveMod.is_boss_wave(w)
        # موج‌های طولانی‌تر (درخواست کاربر) — باس‌ها بدون محدودیت زمان
        Game.wave_duration = 60.0 if is_boss_wave else minf(30.0 + (w - 1) * 0.5, 65.0)
        _time_left = Game.wave_duration
        wave_running = true
        _spawn_t = 0.6
        Game.state = "playing"
        _apply_biome(w)
        mod_id = WaveMod.for_wave(w)
        # نقاط رویداد میانهٔ موج (۳۰٪ و ۶۵٪) — از موج ۵ به بعد
        _event_i = 0
        _event_slots = []
        if w >= 5 and not is_boss_wave:
                _event_slots = [0.3, 0.65]
        if Game.stat("heal_wave") > 0.0:
                Game.heal_player(int(Game.stat("heal_wave")))
        Game.reset_combo()
        _build_companions()
        if is_boss_wave:
                _spawn_boss(w)
        # موسیقی متناسب با موج
        var mname := "boss" if is_boss_wave else "battle"
        if Music.current != mname:
                Music.play_music(mname)
        wave_started.emit(w, Game.wave_duration, biome_id, mod_id)
        Game.wave_changed.emit(w)
        # دوربین فوری روی شلغم بنشیند (بدون پن از مرکز)
        if camera != null:
                camera.global_position = player.global_position
                camera.reset_smoothing()

func _spawn_boss(w: int) -> void:
        var boss_id: String = Game.boss_for_wave(w)
        # نزدیک لبهٔ دید — باس همان اول تقریباً دیده می‌شود (بند لش هم نگهش می‌دارد)
        boss_ref = spawn_enemy(boss_id, _edge_point(120.0))
        boss_ref.arena = self
        Sfx.play("siren", 0.0)
        Sfx.play("roar", -2.0)
        if camera != null:
                # پانچ دوربین روی ورود باس — زوم لحظه‌ای که نرم برمی‌گردد
                _zoom_kick = 0.13
        FX.shockwave(fx_layer, boss_ref.global_position, 220.0, Color(1.0, 0.4, 0.25, 0.8), 0.6)
        FX.screen_flash(self, Color(0.9, 0.3, 0.2, 0.25), 0.3)

# ساخت دستیارها
func _build_companions() -> void:
        for c in companions_layer.get_children():
                c.queue_free()
        for i in Game.companions.size():
                var comp_id: String = Game.companions[i]["id"]
                var comp = CompanionScript.new()
                comp.setup(comp_id, player)
                comp.orbit_t = i * 1.5
                comp.position = player.global_position
                companions_layer.add_child(comp)

func _process(delta: float) -> void:
        if not wave_running or Game.state != "playing":
                return
        # موج باس: زمان تمام نمی‌شود — تا مرگ باس ادامه دارد
        if not is_boss_wave:
                _time_left -= delta
                Game.wave_time_left = _time_left
                if _time_left <= 0.0:
                        force_wave_end()
                        return
                _check_events()
        else:
                Game.wave_time_left = 0.0
                # باس بی‌پایان خشم می‌گیرد که مبارزه کش نیاید
                if boss_ref != null and is_instance_valid(boss_ref) and boss_ref.alive:
                        boss_ref._boss_timer -= delta * 0.5   # الگوهای باس تندتر در کش
                _check_events()
        _spawn_t -= delta
        var interval: float = maxf(0.35, 1.15 - Game.wave * 0.011)
        var mod_def: Dictionary = WaveMod.get_def(mod_id)
        # بودجهٔ دشمن — بعد از موج ۱۰ گوشی هنگ می‌کرد؛ سقف محافظه‌کارانه‌تر روی موبایل
        var alive_cap := 44.0 if OS.has_feature("mobile") else 80.0
        var max_alive: int = int(minf(20 + Game.wave * 1.5, alive_cap) * float(mod_def["count_mul"]))
        if is_boss_wave:
                max_alive = int(max_alive * 0.5)
        if _spawn_t <= 0.0 and alive_enemies() < max_alive:
                _spawn_t = interval * (0.65 if mod_id == WaveMod.ID.SWARM else 1.0)
                var batch := 1 + int(Game.wave / 9)
                var cluster_point := _edge_point(60.0)
                for i in batch:
                        if mod_id == WaveMod.ID.AMBUSH and randf() < 0.4 and player != null:
                                var ang := randf_range(0.0, TAU)
                                var apos := player.global_position + Vector2.from_angle(ang) * randf_range(380.0, 520.0)
                                _spawn_ambush(_pick_type(), apos)
                                continue
                        var pos := cluster_point + Vector2(randf_range(-60, 60), randf_range(-60, 60)) if mod_id == WaveMod.ID.SWARM else _edge_point(60.0)
                        spawn_enemy(_pick_type(), pos)
        # بودجهٔ پیکاپ — فیروزه‌های جمع‌نشده انباشته می‌شوند و موبایل هنگ می‌کند؛
        # قدیمی‌ترین‌ها خودکار جمع می‌شوند (پاداش کامل، بدون گرهٔ اضافه)
        if Engine.get_physics_frames() % 60 == 0:
                var pk_count := pickups.get_child_count()
                if pk_count > 130:
                        var culled := 0
                        for c in pickups.get_children():
                                if culled >= pk_count - 130:
                                        break
                                if is_instance_valid(c) and str(c.get("kind")) == "material" and not bool(c.get("_collected")):
                                        c.set("_collected", true)
                                        Game.add_materials(1)
                                        Game.add_xp(1)
                                        Game.add_score(2)
                                        c.queue_free()
                                        culled += 1

# ───────── رویدادهای میانهٔ موج — بازی را زنده نگه می‌دارند ─────────
func _check_events() -> void:
        if _event_i >= _event_slots.size() or Game.wave_duration <= 0.0:
                return
        var progress := 1.0 - (_time_left / Game.wave_duration)
        if progress >= float(_event_slots[_event_i]):
                _event_i += 1
                _run_event()

func _run_event() -> void:
        var roll := randf()
        if roll < 0.55:
                _event_gold_rain()
        else:
                _event_elite_squad()

# باران فیروزه — پاداش جمع‌کردن سریع
func _event_gold_rain() -> void:
        if player == null or not is_instance_valid(player):
                return
        Sfx.play("gold", -2.0)
        FX.float_banner(fx_layer, player.global_position + Vector2(-60, -130), "باران فیروزه!", Color(0.4, 1.0, 0.9))
        for i in 14:
                var p = pickup_script.new()
                p.setup("material")
                var pos := player.global_position + Vector2(randf_range(-320, 320), randf_range(-260, 260))
                p.position = pos
                pickups.add_child(p)
                # درخشش فرود
                FX.spark_burst(fx_layer, pos, Color(0.4, 1.0, 0.9, 0.7), 3)

# دستهٔ نخبه — خطر + پاداش
func _event_elite_squad() -> void:
        Sfx.play("siren", -4.0)
        if player != null and is_instance_valid(player):
                FX.float_banner(fx_layer, player.global_position + Vector2(-80, -130), "دستهٔ نخبه!", Color(1.0, 0.45, 0.35))
        for i in 3:
                var pos := _edge_point(400.0)
                _spawn_ambush(_pick_type(), pos, true)

# اسپاون غافلگیرانه — اول حلقهٔ هشدار، بعد دشمن
func _spawn_ambush(type: String, pos: Vector2, force_elite := false) -> void:
        FX.shockwave(fx_layer, pos, 70.0, Color(1.0, 0.35, 0.3, 0.9), 0.45)
        var tree := get_tree()
        var me := self
        tree.create_timer(0.45).timeout.connect(func():
                if is_instance_valid(me) and me.wave_running and Game.state == "playing":
                        var e = me.spawn_enemy(type, pos)
                        if force_elite and e != null and is_instance_valid(e) and not e.is_boss:
                                e.elite = true
                                e.setup(e.etype, Game.wave, true)
                                e.elite = true)

func _pick_type() -> String:
        return WaveMod.pick_type(mod_id, Game.wave)

func _edge_point(min_dist: float) -> Vector2:
        # اسپاون در حلقهٔ دور شلغم — فقط بیرون کادر دید (نقشهٔ بی‌نهایت)
        var base := Vector2.ZERO
        if player != null and is_instance_valid(player):
                base = player.global_position
        for attempt in 12:
                var side := randi() % 4
                var p := base
                match side:
                        0: p = base + Vector2(randf_range(-1420, 1420), -randf_range(830, 930))
                        1: p = base + Vector2(randf_range(-1420, 1420), randf_range(830, 930))
                        2: p = base + Vector2(-randf_range(1330, 1500), randf_range(-760, 760))
                        3: p = base + Vector2(randf_range(1330, 1500), randf_range(-760, 760))
                if p.distance_to(base) > min_dist:
                        return p
        return base + Vector2(0, -900)

func spawn_enemy(type: String, pos: Vector2) -> CharacterBody2D:
        var e = EnemyScript.new()
        var mod_def: Dictionary = WaveMod.get_def(mod_id)
        var elite_chance: float = float(mod_def["elite_chance"])
        var elite := Game.wave >= 8 and randf() < maxf(0.08, elite_chance * Game.difficulty)
        if type.begins_with("boss"):
                elite = false
        e.setup(type, Game.wave, elite)
        e.position = pos
        e.arena = self
        enemies.add_child(e)
        return e

func alive_enemies() -> int:
        var n := 0
        for e in get_tree().get_nodes_in_group("enemies"):
                if e.alive:
                        n += 1
        return n

func force_wave_end() -> void:
        if not wave_running:
                return
        wave_running = false
        # برداشت مجانی حذف شد — فیروزه فقط با جمع کردن واقعی امتیاز می‌دهد
        Game.add_materials(int(Game.stat("harvesting")))
        for e in get_tree().get_nodes_in_group("enemies"):
                if is_instance_valid(e):
                        e.queue_free()
        for b in projectiles.get_children():
                if is_instance_valid(b):
                        b.queue_free()
        _bullet_pool.clear()
        Sfx.play("waveend", 0.0)
        wave_finished.emit()

func on_boss_died() -> void:
        # جشن نابودی باس — فلاش طلایی + موج انفجاری + بارش فیروزهٔ جایزه
        if boss_ref != null and is_instance_valid(boss_ref):
                var bpos: Vector2 = boss_ref.global_position
                FX.shockwave(fx_layer, bpos, 320.0, Color(1.0, 0.85, 0.4, 0.9), 0.8)
                FX.screen_flash(self, Color(1.0, 0.9, 0.5, 0.35), 0.5)
                for i in 18:
                        var gp = pickup_script.new()
                        gp.setup("material")
                        gp.position = bpos + Vector2.from_angle(randf_range(0.0, TAU)) * randf_range(30.0, 130.0)
                        pickups.add_child(gp)
        # اول سیگنال باس — بعد بستن موج (main تصمیم می‌گیرد پیروزی یا فروشگاه)
        boss_died.emit()
        if wave_running:
                wave_running = false
                # فیروزه‌های زمین می‌مانند — فقط با دویدن جمع می‌شوند
                for e in get_tree().get_nodes_in_group("enemies"):
                        if is_instance_valid(e) and not e.is_boss:
                                e.queue_free()
                for b in projectiles.get_children():
                        if is_instance_valid(b):
                                b.queue_free()
                _bullet_pool.clear()
                Sfx.play("waveend", 0.0)
                wave_finished.emit()

# ───────── جلوه‌های پاداش ─────────
func _on_leveled_up(_n: int) -> void:
        # انفجار طلایی لول‌آپ دور شلغم
        if player == null or not is_instance_valid(player):
                return
        FX.shockwave(fx_layer, player.global_position, 110.0, Color(1.0, 0.85, 0.4, 0.7), 0.45)
        FX.screen_flash(self, Color(1.0, 0.9, 0.5, 0.12), 0.25)

func _on_combo_reward(m: int) -> void:
        # قلب جایزهٔ کامبو — درست کنار شلغم می‌افتد
        if player == null or not is_instance_valid(player):
                return
        var h = pickup_script.new()
        h.setup("heart")
        h.position = player.global_position + Vector2(randf_range(-60, 60), randf_range(-60, 60))
        pickups.add_child(h)
        FX.shockwave(fx_layer, player.global_position, 90.0, Color(1.0, 0.5, 0.6, 0.6), 0.4)

func on_player_died() -> void:
        wave_running = false
        player_died.emit()

# ─────────────── دوربین: لرزش ───────────────
func shake(amount: float) -> void:
        if not Options.screen_shake:
                return
        _shake = amount

# پانچ دوربین هنگام دَش — حس شتاب لحظه‌ای (زوم بیرون + لرزش کوچک)
func dash_punch() -> void:
        _zoom_kick = -0.07
        shake(6.0)

func _physics_process(delta: float) -> void:
        if camera == null:
                return
        # نقشهٔ بی‌نهایت — دوربین همیشه روی شلغم، با اسموث نرم
        if player != null and is_instance_valid(player):
                # ── دوربین زنده ──
                # لید حرکت: دوربین کمی جلوتر از شلغم می‌رود — حس سرعت و جهت
                var pv: Vector2 = player.velocity
                _cam_look = _cam_look.lerp(pv.limit_length(420.0) * 0.28, 1.0 - exp(-4.5 * delta))
                # زوم پویا: در دویدن کمی عقب می‌کشد؛ پانچ دَش/باس نرم برمی‌گردد
                _zoom_kick = move_toward(_zoom_kick, 0.0, delta * 0.22)
                var spd_ratio := clampf(pv.length() / 330.0, 0.0, 1.0)
                var target_zoom := 0.5 - 0.045 * spd_ratio - _zoom_kick
                camera.zoom = camera.zoom.lerp(Vector2.ONE * maxf(0.34, target_zoom), 1.0 - exp(-5.0 * delta))
                camera.global_position = player.global_position + _cam_look
                # ── زمین بی‌نهایت: quad دور بازیکن، ولی UV چسبیده به جهان ──
                # رفع باگ «شلغم راه می‌رود ولی سر جایش است»: قبلاً بافت زمین به
                # بازیکن چسبیده بود و با او جابه‌جا می‌شد؛ حالا پنجرهٔ UV با
                # جابه‌جایی بازیکن می‌لغزد تا زمین زیر پای شلغم واقعاً حرکت کند
                if ground_sprite != null:
                        ground_sprite.global_position = player.global_position
                        var half: Vector2 = Vector2(ARENA_W, ARENA_H) * (GROUND_REGION * 0.5)
                        ground_sprite.region_rect = Rect2(player.global_position - half,
                                Vector2(ARENA_W, ARENA_H) * GROUND_REGION)
                if _screen_rig != null:
                        _screen_rig.global_position = camera.get_screen_center_position()
        # دشمن‌های خیلی دور را به حلقهٔ دور بازیکن برگردان (تعقیب بی‌پایان)
        _leash_t -= delta
        if _leash_t <= 0.0 and wave_running and Game.state == "playing":
                _leash_t = 1.0
                if player != null and is_instance_valid(player):
                        var ppos: Vector2 = player.global_position
                        for e in get_tree().get_nodes_in_group("enemies"):
                                if not is_instance_valid(e) or not e.alive or e.is_boss or e.spawning:
                                        continue
                                if e.global_position.distance_to(ppos) > 2600.0:
                                        e.global_position = _edge_point(0.0)
                                        FX.puff(fx_layer, e.global_position, Color(0.8, 0.78, 0.8, 0.5), 4)
        if _shake > 0.0:
                _shake = maxf(0.0, _shake - 40.0 * delta)
                camera.offset = Vector2(randf_range(-_shake, _shake), randf_range(-_shake, _shake))
        else:
                camera.offset = Vector2.ZERO
