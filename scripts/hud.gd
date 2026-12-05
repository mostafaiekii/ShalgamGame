extends CanvasLayer
# ─────────────────────────────────────────────────────────────
#  HUD — نوار XP/جان شیشه‌ای، شمارندهٔ فیروزه، موج/تایمر،
#  اسلحه‌ها، نوار خون باس، شمارندهٔ کامبو، نشانگر بایوم/اصلاح‌گر
# ─────────────────────────────────────────────────────────────

var xp_bar: ProgressBar
var hp_bar: ProgressBar
var hp_text: Label
var shield_bar: ProgressBar   # نوار شیلد زیر جان
var mats_text: Label
var wave_text: Label
var time_text: Label
var weapons_box: HBoxContainer
var boss_bar: ProgressBar
var boss_row: HBoxContainer
var combo_label: Label
var combo_bar: ProgressBar
var combo_row: HBoxContainer
var biome_label: Label
var wave_prog: ProgressBar
var score_text: Label
var ability_label: Label
var ability_bar: ProgressBar
var _vig: TextureRect   # وینیت — با نبض قرمز در کم‌خونی

func _ready() -> void:
        layer = 5
        # وینیت
        var vig := TextureRect.new()
        vig.texture = load("res://assets/images/vignette.png")
        vig.set_anchors_preset(Control.PRESET_FULL_RECT)
        vig.stretch_mode = TextureRect.STRETCH_SCALE
        vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(vig)
        _vig = vig

        var root := Control.new()
        root.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(root)

        # نوار XP بالای صفحه (شیشه‌ای)
        xp_bar = UIKit.bar(10, UIKit.COL_ACCENT)
        xp_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
        xp_bar.position = Vector2(0, 0)
        xp_bar.anchor_left = 0.0; xp_bar.anchor_right = 1.0
        xp_bar.offset_left = 0; xp_bar.offset_right = 0
        xp_bar.offset_top = 0
        xp_bar.max_value = 1.0
        xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.add_child(xp_bar)

        # جان — بالا چپ (شیشه‌ای) با نوار شیلد زیرش
        var hp_vbox := UIKit.vbox(4)
        hp_vbox.position = Vector2(18, 22)
        root.add_child(hp_vbox)
        var hp_box := UIKit.hbox(8)
        hp_vbox.add_child(hp_box)
        hp_bar = UIKit.bar(22, UIKit.COL_RED)
        hp_bar.custom_minimum_size = Vector2(230, 22)
        hp_box.add_child(hp_bar)
        hp_text = UIKit.label("", 16, UIKit.COL_TEXT, true)
        hp_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        hp_text.add_theme_constant_override("outline_size", 4)
        hp_box.add_child(hp_text)
        # نوار شیلد (آبی) — فقط وقتی max_shield > 0
        shield_bar = UIKit.bar(8, Color(0.4, 0.85, 1.0))
        shield_bar.custom_minimum_size = Vector2(230, 8)
        shield_bar.max_value = 1.0
        shield_bar.value = 0.0
        shield_bar.visible = false
        hp_vbox.add_child(shield_bar)

        # فیروزه — بالا راست (شیشه‌ای)
        var mats_box := UIKit.hbox(8)
        mats_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
        mats_box.anchor_left = 1.0; mats_box.anchor_right = 1.0
        mats_box.offset_left = -190; mats_box.offset_right = -18
        mats_box.offset_top = 20
        root.add_child(mats_box)
        var gem := TextureRect.new()
        gem.texture = load("res://assets/images/pickup_material.png")
        gem.custom_minimum_size = Vector2(30, 30)
        gem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        gem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        mats_box.add_child(gem)
        mats_text = UIKit.label("۰", 24, UIKit.COL_ACCENT, true)
        mats_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        mats_text.add_theme_constant_override("outline_size", 5)
        mats_box.add_child(mats_text)

        # امتیاز — زیر فیروزه
        var score_box := UIKit.hbox(8)
        score_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
        score_box.anchor_left = 1.0; score_box.anchor_right = 1.0
        score_box.offset_left = -230; score_box.offset_right = -18
        score_box.offset_top = 56
        root.add_child(score_box)
        var score_ic := TextureRect.new()
        score_ic.texture = load("res://assets/images/fx_star.png")
        score_ic.custom_minimum_size = Vector2(26, 26)
        score_ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        score_ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        score_box.add_child(score_ic)
        score_text = UIKit.label("۰", 22, UIKit.COL_GOLD, true)
        score_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        score_text.add_theme_constant_override("outline_size", 5)
        score_box.add_child(score_text)

        # موج و تایمر — بالا وسط
        var wave_box := UIKit.vbox(0)
        wave_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
        wave_box.anchor_left = 0.5; wave_box.anchor_right = 0.5
        wave_box.offset_left = -160; wave_box.offset_right = 160
        wave_box.offset_top = 14
        wave_box.alignment = BoxContainer.ALIGNMENT_CENTER
        root.add_child(wave_box)
        wave_text = UIKit.label("", 26, UIKit.COL_GOLD, true)
        wave_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        wave_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        wave_text.add_theme_constant_override("outline_size", 5)
        wave_box.add_child(wave_text)
        time_text = UIKit.label("", 20, UIKit.COL_TEXT, true)
        time_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        time_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        time_text.add_theme_constant_override("outline_size", 4)
        wave_box.add_child(time_text)
        # نوار پیشرفت موج — زیر تایمر
        wave_prog = UIKit.bar(5, UIKit.COL_ACCENT)
        wave_prog.custom_minimum_size = Vector2(180, 5)
        wave_prog.max_value = 1.0
        wave_box.add_child(wave_prog)
        # نشانگر بایوم / اصلاح‌گر موج
        biome_label = UIKit.label("", 15, UIKit.COL_ACCENT, true)
        biome_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        biome_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        biome_label.add_theme_constant_override("outline_size", 3)
        wave_box.add_child(biome_label)

        # اسلحه‌ها — پایین چپ (شیشه‌ای)
        weapons_box = UIKit.hbox(6)
        weapons_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
        weapons_box.anchor_top = 1.0; weapons_box.anchor_bottom = 1.0
        weapons_box.offset_left = 18
        weapons_box.offset_top = -64
        weapons_box.offset_bottom = -16
        root.add_child(weapons_box)

        # کامبو — پایین راست (مخفی تا کامبو>۰)
        combo_row = UIKit.hbox(8)
        combo_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
        combo_row.anchor_left = 1.0; combo_row.anchor_right = 1.0
        combo_row.anchor_top = 1.0; combo_row.anchor_bottom = 1.0
        combo_row.offset_left = -200; combo_row.offset_right = -18
        combo_row.offset_top = -64
        combo_row.offset_bottom = -16
        root.add_child(combo_row)
        var combo_v := UIKit.vbox(2)
        combo_v.alignment = BoxContainer.ALIGNMENT_END
        combo_row.add_child(combo_v)
        combo_label = UIKit.label("کامبو ۰", 22, UIKit.COL_GOLD, true)
        combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        combo_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        combo_label.add_theme_constant_override("outline_size", 4)
        combo_v.add_child(combo_label)
        combo_bar = UIKit.bar(6, UIKit.COL_GOLD)
        combo_bar.custom_minimum_size = Vector2(170, 6)
        combo_bar.max_value = 1.0
        combo_v.add_child(combo_bar)
        combo_row.visible = false

        # قابلیت ویژه — بالا راست زیر فیروزه (با فاصله از دکمهٔ مکث لمسی)
        var ability_box := UIKit.vbox(2)
        ability_box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
        ability_box.anchor_left = 1.0; ability_box.anchor_right = 1.0
        ability_box.offset_left = -240; ability_box.offset_right = -120
        ability_box.offset_top = 98
        root.add_child(ability_box)
        ability_label = UIKit.label("", 15, UIKit.COL_GOLD, true)
        ability_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
        ability_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
        ability_label.add_theme_constant_override("outline_size", 3)
        ability_box.add_child(ability_label)
        ability_bar = UIKit.bar(6, UIKit.COL_GOLD)
        ability_bar.custom_minimum_size = Vector2(118, 6)
        ability_bar.max_value = 1.0
        ability_box.add_child(ability_bar)

        # نوار خون باس — پایین وسط
        boss_row = UIKit.hbox(10)
        boss_row.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
        boss_row.anchor_left = 0.5; boss_row.anchor_right = 0.5
        boss_row.anchor_top = 1.0; boss_row.anchor_bottom = 1.0
        boss_row.offset_left = -260; boss_row.offset_right = 260
        boss_row.offset_top = -58
        boss_row.offset_bottom = -24
        root.add_child(boss_row)
        var boss_label := UIKit.label("کدو غول‌پیکر", 18, Color(1.0, 0.55, 0.4), true)
        boss_row.add_child(boss_label)
        boss_bar = UIKit.bar(20, Color(0.95, 0.45, 0.25))
        boss_bar.custom_minimum_size = Vector2(380, 20)
        boss_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        boss_bar.max_value = 1.0
        boss_row.add_child(boss_bar)
        boss_row.visible = false

        _update_all()

        Game.hp_changed.connect(func(_hp, _mx): _update_hp())
        Game.shield_changed.connect(func(_s, _mx): _update_shield())
        Game.mats_changed.connect(func(_m): _update_mats())
        Game.xp_changed.connect(func(_x, _n, _l): _update_xp())
        Game.wave_changed.connect(_on_wave_changed)
        Game.combo_changed.connect(_on_combo_changed)
        Game.score_changed.connect(_on_score_changed)

func _on_wave_changed(w: int) -> void:
        if Game.endless:
                wave_text.text = "موج " + Game.fa_num(w) + " — بی‌پایان"
        else:
                wave_text.text = "موج " + Game.fa_num(w) + " از " + Game.fa_num(Game.MAX_WAVE)
        _update_mats()
        # نشانگر بایوم + اصلاح‌گر
        var bid := Biome.for_wave(w)
        var mid := WaveMod.for_wave(w)
        biome_label.text = Biome.name_of(bid) + " • " + WaveMod.name_of(mid)
        biome_label.add_theme_color_override("font_color", Biome.get_def(bid)["accent"])
        # بنر تغییر بایوم (هر ۱۰ موج)
        if w > 1 and (w - 1) % 10 == 0 and not WaveMod.is_boss_wave(w):
                show_banner("اقلیم عوض شد: " + Biome.name_of(bid))
        # بنر موج‌های ویژه
        match mid:
                WaveMod.ID.AMBUSH:
                        show_banner("⚠ موج " + Game.fa_num(w) + " — حملهٔ غافلگیرانه! ⚠")
                WaveMod.ID.BOMBER:
                        show_banner("⚠ موج " + Game.fa_num(w) + " — بمب‌گذارها از راه می‌رسند! ⚠")
                WaveMod.ID.HUNTER:
                        show_banner("⚠ موج " + Game.fa_num(w) + " — شکارچی‌های سریع! ⚠")
                WaveMod.ID.ELITE:
                        show_banner("☠ موج " + Game.fa_num(w) + " — نخبه‌ها بیدار شدند! ☠")
                WaveMod.ID.THIEF:
                        show_banner("⚠ موج " + Game.fa_num(w) + " — موش‌های دزد فیروزه! ⚠")
                WaveMod.ID.LOCUST:
                        show_banner("⚠ موج " + Game.fa_num(w) + " — طوفان ملخ‌ها! ⚠")
                WaveMod.ID.WEB:
                        show_banner("⚠ موج " + Game.fa_num(w) + " — عنکبوت‌های تارباف! ⚠")
                WaveMod.ID.SIEGE:
                        show_banner("⚠ موج " + Game.fa_num(w) + " — محاصرهٔ سنگین! ⚠")
                WaveMod.ID.BOSSWAVE:
                        show_banner("☠☠ موج " + Game.fa_num(w) + " — باس از راه می‌رسد! ☠☠")
        if w == Game.MAX_WAVE and not Game.endless:
                show_banner("⚠ موج آخر — کدوی عظیم‌الجثه بیدار شد! ⚠")

# بنر بزرگ وسط صفحه (ورود باس و…) — خودکار محو می‌شود
func show_banner(text: String) -> void:
        var banner := UIKit.title_label(text, 44)
        banner.add_theme_color_override("font_color", Color(1.0, 0.5, 0.35))
        banner.set_anchors_preset(Control.PRESET_CENTER)
        banner.anchor_left = 0.5; banner.anchor_right = 0.5
        banner.anchor_top = 0.35; banner.anchor_bottom = 0.35
        banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
        banner.grow_vertical = Control.GROW_DIRECTION_BOTH
        banner.modulate.a = 0.0
        banner.scale = Vector2(0.6, 0.6)
        add_child(banner)
        banner.pivot_offset = banner.size / 2.0
        var tw := banner.create_tween()
        tw.set_parallel(true)
        tw.tween_property(banner, "modulate:a", 1.0, 0.3)
        tw.tween_property(banner, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        tw.chain().tween_interval(1.6)
        tw.chain().tween_property(banner, "modulate:a", 0.0, 0.5)
        tw.chain().tween_callback(banner.queue_free)

func _update_all() -> void:
        _update_hp(); _update_shield(); _update_mats(); _update_xp()
        _on_wave_changed(Game.wave)
        _refresh_weapons()
        _update_ability_ui()

func _update_hp() -> void:
        var mx: float = Game.stat("max_hp")
        hp_bar.max_value = mx
        hp_bar.value = Game.hp
        hp_text.text = "%s / %s" % [Game.fa_num(int(ceil(Game.hp))), Game.fa_num(int(mx))]

func _update_shield() -> void:
        var mx: float = Game.stat("max_shield")
        if mx <= 0.0:
                shield_bar.visible = false
                return
        shield_bar.visible = true
        shield_bar.max_value = mx
        shield_bar.value = Game.shield

func _update_mats() -> void:
        mats_text.text = Game.fa_num(Game.materials)

func _on_score_changed(s: int) -> void:
        score_text.text = Game.fa_num(s)
        # پالس کوچک هنگام گرفتن امتیاز
        score_text.pivot_offset = score_text.size / 2.0
        var tw := score_text.create_tween()
        tw.tween_property(score_text, "scale", Vector2(1.2, 1.2), 0.06).set_ease(Tween.EASE_OUT)
        tw.tween_property(score_text, "scale", Vector2.ONE, 0.12).set_ease(Tween.EASE_OUT)

func _update_xp() -> void:
        xp_bar.max_value = Game.xp_needed()
        xp_bar.value = Game.xp

func _refresh_weapons() -> void:
        for c in weapons_box.get_children():
                c.queue_free()
        for w in Game.weapons:
                var slot := PanelContainer.new()
                var sb := StyleBoxFlat.new()
                sb.bg_color = Color(0.1, 0.14, 0.2, 0.65)
                sb.set_corner_radius_all(8)
                sb.set_content_margin_all(5)
                sb.border_color = Color(1, 1, 1, 0.12)
                sb.set_border_width_all(1)
                slot.add_theme_stylebox_override("panel", sb)
                # محتوای کارت شیشه‌ای: آیکون + نقاط سطح
                var slot_v := VBoxContainer.new()
                slot_v.alignment = BoxContainer.ALIGNMENT_CENTER
                slot_v.add_theme_constant_override("separation", 3)
                var icon := TextureRect.new()
                icon.texture = load(Game.WEAPONS[w["id"]]["sprite"])
                icon.custom_minimum_size = Vector2(44, 30)
                icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
                icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
                icon.tooltip_text = Game.WEAPONS[w["id"]]["name"] + " — سطح " + Game.fa_num(w["level"])
                slot_v.add_child(icon)
                # نقاط سطح
                var lvl_box := HBoxContainer.new()
                lvl_box.alignment = BoxContainer.ALIGNMENT_CENTER
                lvl_box.add_theme_constant_override("separation", 2)
                for i in 4:
                        var dot := ColorRect.new()
                        dot.color = UIKit.COL_GOLD if i < w["level"] else Color(0.3, 0.3, 0.35, 0.6)
                        dot.custom_minimum_size = Vector2(5, 5)
                        lvl_box.add_child(dot)
                slot_v.add_child(lvl_box)
                slot.add_child(slot_v)
                weapons_box.add_child(slot)

func show_boss(show_it: bool, ratio := 1.0, boss_name := "") -> void:
        boss_row.visible = show_it
        boss_bar.value = ratio
        if boss_name != "":
                boss_row.get_child(0).text = boss_name

func set_time(t: float) -> void:
        if WaveMod.is_boss_wave(Game.wave):
                time_text.text = "باس را نابود کن!"
                wave_prog.value = 1.0
        else:
                time_text.text = Game.fa_time(maxf(0.0, t))
                if Game.wave_duration > 0.0:
                        wave_prog.value = 1.0 - clampf(t / Game.wave_duration, 0.0, 1.0)

# ─────────────── قابلیت ویژه ───────────────
func _update_ability_ui() -> void:
        var cdef: Dictionary = Game.CHARS.get(Game.char_id, Game.CHARS["turnip"])
        var aname: String = cdef.get("ability", {}).get("name", "")
        if aname == "":
                return
        var player = get_tree().get_first_node_in_group("player")
        if player == null:
                return
        var cd_ratio: float = clampf(player.ability_cd / player.ability_cd_max, 0.0, 1.0)
        ability_bar.value = 1.0 - cd_ratio
        if cd_ratio <= 0.0:
                # روی دستگاه لمسی به دکمهٔ ⚡ اشاره می‌شود نه کلید Space
                var hint := "" if TouchControls.enabled else " (Space)"
                ability_label.text = aname + " — آماده!" + hint
                ability_label.add_theme_color_override("font_color", UIKit.COL_GOLD)
        else:
                ability_label.text = aname + " — " + Game.fa_num(int(ceil(player.ability_cd))) + " ثانیه"
                ability_label.add_theme_color_override("font_color", Color(0.75, 0.78, 0.82))

# ─────────────── به‌روزرسانی هر فریم: قابلیت + نبض کم‌خونی ───────────────
func _process(delta: float) -> void:
        if Game.state == "playing":
                _update_ability_ui()
                _update_vignette(delta)

# نبض قرمز وینیت وقتی شلغم کم‌خون است — فشار واقعیِ «دو بمان!»
func _update_vignette(delta: float) -> void:
        if _vig == null:
                return
        var mx: float = Game.stat("max_hp")
        var low: bool = mx > 0.0 and Game.hp > 0.0 and Game.hp / mx < 0.3
        var target := Color(1, 1, 1)
        if low:
                target = Color(1.0, 0.25 + 0.15 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006)), 0.3)
        _vig.modulate = _vig.modulate.lerp(target, minf(1.0, delta * 4.0))

# ─────────────── کامبو ───────────────
func _on_combo_changed(c: int, ratio: float) -> void:
        if c <= 0:
                combo_row.visible = false
                return
        combo_row.visible = true
        combo_label.text = "کامبو " + Game.fa_num(c)
        combo_bar.value = ratio
        # مقیاس پالس هنگام افزایش
        if c > 0:
                combo_label.pivot_offset = combo_label.size / 2.0
                var tw := combo_label.create_tween()
                tw.tween_property(combo_label, "scale", Vector2(1.25, 1.25), 0.08).set_ease(Tween.EASE_OUT)
                tw.tween_property(combo_label, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_OUT)
        # رنگ بر اساس شدت
        var col := UIKit.COL_GOLD
        if c >= 20: col = Color(1.0, 0.4, 0.4)  # قرمز داغ
        elif c >= 10: col = Color(1.0, 0.6, 0.3)  # نارنجی
        combo_label.add_theme_color_override("font_color", col)
