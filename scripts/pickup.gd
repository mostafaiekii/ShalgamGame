extends Area2D
# ─────────────────────────────────────────────────────────────
#  پیکاپ — فیروزه (متریال/XP)، قلب و صندوقچه؛ آهن‌ربا به بازیکن
#  صندوقچه: از نخبه‌ها می‌افتد — ۲ ارتقای تصادفی فوری!
#  فیروزه‌ها را موش‌ها هم می‌دزدند (stolen)
# ─────────────────────────────────────────────────────────────

var kind := "material"
var _t := 0.0
var _magnet := false
var _collected := false
var stolen := false   # موش آن را قاپیده

func setup(k: String) -> void:
        kind = k

func _ready() -> void:
        collision_layer = 0
        collision_mask = 0
        add_to_group("pickups")
        _t = randf() * TAU
        var sprite := Sprite2D.new()
        if kind == "material":
                sprite.texture = load("res://assets/images/pickup_material.png")
                sprite.scale = Vector2(1.15, 1.15)   # آیکون‌های دریافتی کمی بزرگ‌تر (درخواست کاربر)
        elif kind == "chest":
                sprite.texture = load("res://assets/images/pickup_chest.png")
                sprite.scale = Vector2(1.4, 1.4)
                # درخشش صندوقچه
                var tw := sprite.create_tween().set_loops(0)
                tw.tween_property(sprite, "modulate", Color(1.25, 1.15, 0.8, 1.0), 0.5)
                tw.tween_property(sprite, "modulate", Color.WHITE, 0.5)
        else:
                sprite.texture = load("res://assets/images/pickup_heart.png")
                sprite.scale = Vector2(1.25, 1.25)
        add_child(sprite)

func _physics_process(delta: float) -> void:
        if Game.state != "playing":
                return
        _t += delta * 3.0
        var spr := get_child(0) as Sprite2D
        if spr != null:
                spr.position.y = sin(_t) * 4.0
        var player = get_tree().get_first_node_in_group("player")
        if player == null or player.dead:
                return
        if stolen:
                return   # موش آن را حمل می‌کند — آهن‌ربا کار نمی‌کند
        var dist := global_position.distance_to(player.global_position)
        var magnet_range := 90.0 + Game.stat("harvesting") * 3.0
        if not _magnet and dist < magnet_range:
                _magnet = true
        if _magnet:
                var speed := 420.0
                global_position = global_position.move_toward(player.global_position, speed * delta)
        if dist < 40.0 and not _collected:
                _collected = true
                _collect(player)

func _collect(player: Node2D) -> void:
        if kind == "material":
                Game.add_materials(1)
                Game.add_xp(1)
                Game.add_score(2)   # خوردن سکه = امتیاز کم — امتیاز اصلی کشتن دشمن است
                Sfx.play("pickup", -8.0, 0.2)
        elif kind == "chest":
                _open_chest(player)
        else:
                var amount := 3 + int(Game.stat("max_hp") * 0.05)
                Game.heal_player(amount)
                if player.has_method("heal_fx"):
                        player.heal_fx(amount)
                Sfx.play("pickup", -4.0)
        queue_free()

# صندوقچه — دو ارتقای تصادفی بلافاصله + جشن
func _open_chest(player: Node2D) -> void:
        Sfx.play("chest", 0.0)
        Sfx.play("evolve", -4.0)
        var ups := Game.roll_upgrades(2)
        var names := []
        for u in ups:
                Game.apply_effects(u["fx"])
                names.append(u["name"])
        if player.has_method("heal_fx"):
                pass
        FX.confetti(get_parent(), global_position + Vector2(0, -20), 26)
        FX.shockwave(get_parent(), global_position, 80.0, Color(1.0, 0.85, 0.4, 0.8), 0.4)
        var text := "صندوقچه! " + " + ".join(names)
        FX.float_banner(get_parent(), global_position + Vector2(-70, -60), text, Color(1.0, 0.85, 0.4))
