extends CanvasLayer
# فروشگاه عمو ناظر — بین موج‌ها: خرید اسلحه/آیتم، تاس دوباره، قفل پیشنهادها

signal next_wave_requested

const MAX_SLOTS := 4

var offers: Array = []
var locked: Array = [false, false, false, false]
var cards_box: HBoxContainer
var mats_label: Label
var reroll_btn: Button
var next_btn: Button
var slots_label: Label
var wave_done_label: Label

func _ready() -> void:
        layer = 10
        process_mode = Node.PROCESS_MODE_WHEN_PAUSED
        visible = false
        var dim := ColorRect.new()
        dim.color = Color(0, 0, 0, 0.6)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        add_child(dim)

        var root := VBoxContainer.new()
        root.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.alignment = BoxContainer.ALIGNMENT_CENTER
        root.add_theme_constant_override("separation", 16)
        add_child(root)

        var header := UIKit.title_label("فروشگاه عمو ناظر", 46)
        root.add_child(header)
        wave_done_label = UIKit.label("", 20, UIKit.COL_ACCENT)
        wave_done_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        root.add_child(wave_done_label)

        cards_box = UIKit.hbox(16)
        cards_box.alignment = BoxContainer.ALIGNMENT_CENTER
        root.add_child(cards_box)

        var controls := UIKit.hbox(14)
        controls.alignment = BoxContainer.ALIGNMENT_CENTER
        root.add_child(controls)
        slots_label = UIKit.label("", 18, UIKit.COL_TEXT, true)
        controls.add_child(slots_label)
        reroll_btn = UIKit.button("تاس دوباره (۲)", 18, UIKit.COL_GOLD)
        reroll_btn.pressed.connect(_on_reroll)
        controls.add_child(reroll_btn)
        var hint := UIKit.label("سلاح‌ها خودکار می‌جنگند؛ همین که بخرید به دست شلغم می‌رسند!", 15, Color(0.8, 0.82, 0.86))
        controls.add_child(hint)

        var footer := UIKit.hbox(14)
        footer.alignment = BoxContainer.ALIGNMENT_CENTER
        root.add_child(footer)
        mats_label = UIKit.label("", 24, UIKit.COL_ACCENT, true)
        footer.add_child(mats_label)
        var next_btn := UIKit.button("موج بعدی ←", 24, UIKit.COL_ACCENT)
        next_btn.pressed.connect(_on_next)
        footer.add_child(next_btn)
        self.next_btn = next_btn

func open() -> void:
        Game.state = "shop"
        get_tree().paused = true
        visible = true
        wave_done_label.text = "موج " + Game.fa_num(Game.wave) + " پاک‌سازی شد! اجناس تازه رسیده."
        locked = [false, false, false, false]
        offers = Game.roll_offers(MAX_SLOTS, locked, [])
        _refresh()

func _refresh() -> void:
        mats_label.text = "فیروزه: " + Game.fa_num(Game.materials)
        reroll_btn.text = "تاس دوباره (" + Game.fa_num(Game.reroll_cost()) + ")"
        reroll_btn.disabled = Game.materials < Game.reroll_cost()
        slots_label.text = "جای سلاح: " + Game.fa_num(Game.weapons.size()) + "/" + Game.fa_num(Game.MAX_WEAPONS)
        for c in cards_box.get_children():
                c.queue_free()
        for i in offers.size():
                cards_box.add_child(_make_card(offers[i], i))

func _make_card(offer: Dictionary, idx: int) -> PanelContainer:
        var is_weapon: bool = offer["kind"] == "weapon"
        var is_evolution: bool = offer["kind"] == "evolution"
        var wdef: Dictionary = {}
        var item: Dictionary = {}
        var card_name := ""
        var desc := ""
        var price := 0
        var accent := UIKit.COL_ACCENT
        var icon_path := ""
        var extra := ""

        if is_evolution:
                var base_id: String = offer["ref"]["id"]
                var evo_id: String = offer["ref"]["evo"]
                var base_def: Dictionary = Game.WEAPONS[base_id]
                var evo_def: Dictionary = Game.WEAPONS[evo_id]
                card_name = "تکامل: " + base_def["name"] + " ← " + evo_def["name"]
                desc = "\u2605 سلاحت به نسخهٔ اسطوره‌ای تبدیل می‌شود! " + evo_def["desc"]
                price = Game.evolution_offer_price(base_id)
                icon_path = evo_def["sprite"]
                accent = Color(1.0, 0.55, 0.2)
                extra = "تکامل!"
        elif is_weapon:
                var wid: String = offer["ref"]["id"]
                wdef = Game.WEAPONS[wid]
                var lvl := 1
                for w in Game.weapons:
                        if w["id"] == wid:
                                lvl = w["level"] + 1
                                break
                card_name = wdef["name"] + ("  (سطح %s)" % Game.fa_num(lvl) if lvl > 1 else "")
                desc = wdef["desc"]
                price = Game.weapon_offer_price(wid)
                icon_path = wdef["sprite"]
                var is_upgrade := lvl > 1
                accent = UIKit.COL_GOLD if is_upgrade else UIKit.COL_ACCENT
                extra = "ارتقای سلاح!" if is_upgrade else ("سلاح " + Game.fa_num(Game.weapons.size() + 1))
        else:
                item = offer["ref"]
                card_name = item["name"]
                desc = item["desc"]
                price = Game.item_offer_price(item)
                accent = Game.RARITY_COLOR[int(item["rarity"])]
                extra = Game.RARITY_FA[int(item["rarity"])]
                # اگه آیتم companion داره، تگ «دستیار» نشون بده
                if item.has("companion"):
                        extra = "دستیار"

        var card := UIKit.glass_card(accent, Vector2(250, 250))
        card.pivot_offset = Vector2(125, 125)
        # پالس ورودی کارت
        card.modulate.a = 0.0
        card.scale = Vector2(0.85, 0.85)
        var tw0 := card.create_tween()
        tw0.set_parallel(true)
        tw0.tween_property(card, "modulate:a", 1.0, 0.18)
        tw0.tween_property(card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

        var v := UIKit.vbox(6)
        card.add_child(v)

        # ردیف بالا: قفل + برچسب نوع
        var top := UIKit.hbox(6)
        v.add_child(top)
        var tag := UIKit.label(extra, 14, accent, true)
        top.add_child(tag)
        top.add_child(UIKit.spacer())
        var lock_btn := UIKit.button("قفل", 13, Color(0.6, 0.64, 0.72))
        lock_btn.toggle_mode = true
        lock_btn.button_pressed = locked[idx]
        lock_btn.toggled.connect(func(on: bool):
                locked[idx] = on
                Sfx.play("click", -6.0))
        top.add_child(lock_btn)

        if icon_path != "":
                var icon := TextureRect.new()
                icon.texture = load(icon_path)
                icon.custom_minimum_size = Vector2(0, 54)
                icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
                icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
                v.add_child(icon)
        else:
                v.add_child(UIKit.spacer(false))

        var name_l := UIKit.label(card_name, 20, UIKit.COL_TEXT, true)
        name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        v.add_child(name_l)
        var desc_l := UIKit.label(desc, 15, Color(0.82, 0.84, 0.88))
        desc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        v.add_child(desc_l)
        v.add_child(UIKit.spacer(false))

        var buy_btn := UIKit.button("خرید — " + Game.fa_num(price) + " فیروزه", 16, accent)
        buy_btn.disabled = not _can_afford(offer, price) or (is_weapon and Game.weapons.size() >= Game.MAX_WEAPONS and not _is_upgradable(offer))
        buy_btn.pressed.connect(func(): _buy(offer, price))
        v.add_child(buy_btn)
        return card

func _is_upgradable(offer: Dictionary) -> bool:
        if offer["kind"] != "weapon":
                return false
        for w in Game.weapons:
                if w["id"] == offer["ref"]["id"] and w["level"] < 4:
                        return true
        return false

# چک خریدپذیری برای همهٔ انواع کارت
func _can_afford(offer: Dictionary, price: int) -> bool:
        return Game.materials >= price

func _buy(offer: Dictionary, price: int) -> void:
        if not Game.spend_materials(price):
                return
        Sfx.play("buy", 0.0)
        if offer["kind"] == "weapon":
                Game.buy_weapon(offer["ref"]["id"])
                # خریدهای قفل‌شده هم بعد از خرید دوباره رول می‌شوند؛ اسلحه خریداری‌شده در جای خودش
                locked[offers.find(offer)] = false
                offers = Game.roll_offers(MAX_SLOTS, [false, false, false, false], [])
        elif offer["kind"] == "evolution":
                Game.apply_evolution(offer["ref"]["id"])
                Sfx.play("evolve", 0.0)
                offers[offers.find(offer)] = Game._roll_single_offer()
        else:
                Game.items.append(offer["ref"])
                Game.apply_effects(offer["ref"]["fx"])
                # اگه آیتم companion داره، اضافه‌اش کن
                if offer["ref"].has("companion"):
                        Game.buy_companion(offer["ref"]["companion"])
                var idx := offers.find(offer)
                locked[idx] = false
                offers[idx] = Game._roll_single_offer()
        # مهم: سلاح‌های واقعی بازیکن بازسازی شوند (اصلاح باگ نسخهٔ قبل)
        _rebuild_player_weapons()
        _refresh()
        Game.hp_changed.emit(Game.hp, Game.stat("max_hp"))

func _rebuild_player_weapons() -> void:
        # اسلحه‌های خریداری‌شده باید واقعاً به دست شلغم برسند!
        var main_node := get_tree().root.get_node_or_null("Main")
        if main_node != null and main_node.arena != null and is_instance_valid(main_node.arena):
                if main_node.arena.player != null and is_instance_valid(main_node.arena.player):
                        main_node.arena.player.build_weapons()

func _on_reroll() -> void:
        if not Game.spend_materials(Game.reroll_cost()):
                return
        Sfx.play("click", 0.0)
        offers = Game.roll_offers(MAX_SLOTS, locked, offers)
        _refresh()

func _on_next() -> void:
        Sfx.play("click", -2.0)
        visible = false
        get_tree().paused = false
        next_wave_requested.emit()

func buy_first_affordable() -> void:
        # برای تست خودکار
        for i in offers.size():
                var offer: Dictionary = offers[i]
                var price: int
                if offer["kind"] == "weapon":
                        price = Game.weapon_offer_price(offer["ref"]["id"])
                elif offer["kind"] == "evolution":
                        price = Game.evolution_offer_price(offer["ref"]["id"])
                else:
                        price = Game.item_offer_price(offer["ref"])
                if Game.materials >= price:
                        _buy(offer, price)
                        return
