extends CanvasLayer
# پنل ارتقا — انتخاب ۱ گزینه از ۴ کارت هنگام لول‌آپ (بازی متوقف می‌شود)

signal all_done

var cards_box: HBoxContainer
var choices: Array = []

func _ready() -> void:
        layer = 10
        process_mode = Node.PROCESS_MODE_WHEN_PAUSED
        visible = false
        var dim := ColorRect.new()
        dim.color = Color(0, 0, 0, 0.55)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        add_child(dim)

        var root := VBoxContainer.new()
        root.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.alignment = BoxContainer.ALIGNMENT_CENTER
        root.add_theme_constant_override("separation", 24)
        add_child(root)

        var t := UIKit.title_label("ارتقا!", 56)
        root.add_child(t)
        var sub := UIKit.label("یک امتیاز انتخاب کن", 22, UIKit.COL_TEXT)
        sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        root.add_child(sub)

        cards_box = UIKit.hbox(20)
        cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
        root.add_child(cards_box)

        Game.leveled_up.connect(_on_level_up)

func _on_level_up(_pending: int) -> void:
        if Game.state != "playing":
                return
        _open()

func _open() -> void:
        Game.state = "levelup"
        get_tree().paused = true
        visible = true
        Sfx.play("levelup", 0.0)
        choices = Game.roll_upgrades(4)
        for c in cards_box.get_children():
                c.queue_free()
        for u in choices:
                cards_box.add_child(_make_card(u))

func _make_card(u: Dictionary) -> PanelContainer:
        var rarity_color: Color = Game.RARITY_COLOR[u["rarity"]]
        var card := UIKit.glass_card(rarity_color, Vector2(210, 200))
        card.pivot_offset = Vector2(105, 100)
        # پالس ورودی
        card.modulate.a = 0.0
        card.scale = Vector2(0.8, 0.8)
        var tw0 := card.create_tween()
        tw0.set_parallel(true)
        tw0.tween_property(card, "modulate:a", 1.0, 0.2)
        tw0.tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

        var v := UIKit.vbox(8)
        v.alignment = BoxContainer.ALIGNMENT_CENTER
        card.add_child(v)

        var rar := UIKit.label("• " + Game.RARITY_FA[u["rarity"]] + " •", 15, rarity_color, true)
        rar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(rar)
        var name_l := UIKit.label(u["name"], 22, UIKit.COL_TEXT, true)
        name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        v.add_child(name_l)
        var desc := UIKit.label(u["desc"], 17, UIKit.COL_TEXT)
        desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        v.add_child(desc)
        var spacer := UIKit.spacer(false)
        v.add_child(spacer)

        var btn := UIKit.button("انتخاب", 18, rarity_color)
        btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        btn.pressed.connect(func(): _pick(u))
        v.add_child(btn)
        # کل کارت لمس‌پذیر — ضربه روی هرجای کارت = انتخاب (دوستدار موبایل)
        var tap := Button.new()
        tap.set_anchors_preset(Control.PRESET_FULL_RECT)
        tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
        for st in ["normal", "hover", "pressed", "focus", "disabled"]:
                tap.add_theme_stylebox_override(st, StyleBoxEmpty.new())
        tap.pressed.connect(func(): _pick(u))
        card.add_child(tap)
        return card

func _pick(u: Dictionary) -> void:
        Game.apply_effects(u["fx"])
        Sfx.play("click", -4.0)
        Game.pending_levels -= 1
        if Game.pending_levels > 0:
                _open()
                return
        _close()

func pick_first() -> void:
        # برای تست خودکار
        if not choices.is_empty():
                _pick(choices[0])

func _close() -> void:
        visible = false
        get_tree().paused = false
        Game.state = "playing"
        all_done.emit()
