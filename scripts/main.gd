extends Node
# ─────────────────────────────────────────────────────────────
#  main — مدیر کل برنامه: منوی شیشه‌ای، شروع بازی، جریان موج/
#  فروشگاه/لول‌آپ، پایان بازی با کانفتی، مکث، تست خودکار
# ─────────────────────────────────────────────────────────────

const ArenaScript := preload("res://scripts/arena.gd")
const HudScript := preload("res://scripts/hud.gd")
const LevelUpScript := preload("res://scripts/level_up.gd")
const ShopScript := preload("res://scripts/shop.gd")
const TouchControlsScript := preload("res://scripts/touch_controls.gd")

const STORY_TEXT := "باغچهٔ مادربزرگ زیر محاصرهٔ بی‌رحم‌ترین آفت‌های ایران است! کرم‌ها، قارچ‌های خشمگین، هویج‌های کمان‌دار، موش‌های دزد، ملخ‌ها و عنکبوت‌های تارباف برای تصرف آخرین باغچهٔ سالم آمده‌اند.\n\nشلغمِ جنگجو به‌همراه دوست‌هایش — کاهو نینجا و بادمجان رزمی — ۱۰۰ موج حمله را از ۸ اقلیم مختلف دوام می‌آورند. هر ۱۰ موج یک باس عظیم از راه می‌رسد: از کدوی غول‌پیکر تا کدوی عظیم‌الجثه در موج آخر!\n\nفیروزه جمع کن، سلاح‌ها را تا سطح ۴ ارتقا بده و با آیتم درست، تکامل‌شان بده؛ دستیارها بخر و در پایان، افسانهٔ باغچه شو!"

const HELP_TEXT := "• حرکت: کلیدهای WASD یا جهت‌نما (روی گوشی: جوی‌استیک لمسی پایین‌چپ)\n• قابلیت ویژهٔ کاراکتر: کلید Space (روی گوشی: دکمهٔ ⚡ پایین‌راست)\n• مکث: کلید Esc (روی گوشی: دکمهٔ ⏸ بالا)\n• سلاح‌ها خودکار نزدیک‌ترین دشمن را نشانه می‌گیرند — تو فقط زنده بمان!\n• فیروزه‌ها هم XP هستند و هم پول فروشگاه — موش‌ها آن‌ها را می‌دزدند، سریع جمع کن!\n• تکامل سلاح: سلاح سطح ۴ + آیتم مخصوص در فروشگاه → نسخهٔ اسطوره‌ای!\n• هر ۱۰ موج یک باس با الگوهای متفاوت: کوبش، لیزر چرخان، باران شهاب، تلپورت...\n• نخبه‌ها هالهٔ رنگی دارند: سبز=سریع، طلایی=جون زیاد، نارنجی=سوختگی، آبی=سپردار، بنفش=خون‌آشام\n• نخبه‌ها گاهی صندوقچه می‌اندازند: ۲ ارتقای فوری!\n• تار عنکبوت تو را کند می‌کند — از حلقهٔ قرمز هشدار دوری کن!\n• رویدادهای میانهٔ موج: باران فیروزه و دستهٔ نخبه\n• هر ۱۰ موج اقلیم عوض می‌شود: روز، سحر، شب، مه، طوفان، زمستان، جشن، جهنم فلفلی\n• بعد از شکست باس موج ۱۰۰: حالت بی‌پایان باز می‌شود!"

var arena: Node2D = null
var hud: CanvasLayer = null
var level_up_panel: CanvasLayer = null
var shop_panel: CanvasLayer = null
var menu_root: Node = null
var overlay_root: Node = null
var touch_controls: CanvasLayer = null

func _ready() -> void:
        var theme := Theme.new()
        theme.default_font = UIKit.font_regular()
        theme.default_font_size = 18
        get_window().theme = theme
        Options.load_options()
        Options.apply_difficulty()
        Game.char_id = str(Game.meta.get("char_id", "turnip"))
        Game.new_run()
        _show_menu()
        # کنترل لمسی فقط روی دستگاه‌های لمسی (اندروید/iOS/وب لمسی)
        if _has_touch():
                touch_controls = TouchControlsScript.new()
                add_child(touch_controls)
                touch_controls.pause_requested.connect(_toggle_pause)
        # دکمهٔ Back اندروید — به‌جای بستن ناگهانی، مکث/خروج امن
        get_window().go_back_requested.connect(_on_go_back)
        var args := OS.get_cmdline_user_args()
        if args.has("--smoketest"):
                _smoketest()
        elif args.has("--smokewaves"):
                _smokewaves()

# آیا دستگاه لمسی دارد؟ (اندروید/iOS/مرورگر موبایل)
func _has_touch() -> bool:
        return OS.has_feature("mobile") \
                or OS.has_feature("web_android") or OS.has_feature("web_ios") \
                or DisplayServer.is_touchscreen_available()

# ─────────────── منوی اصلی شیشه‌ای ───────────────
func _show_menu() -> void:
        Game.state = "menu"
        _clear_gameplay()
        _clear_overlay()
        Music.play_music("menu")
        # منو به‌صورت CanvasLayer با لایهٔ بالا — مطمئن بالای همه‌چیز
        var cl := CanvasLayer.new()
        cl.layer = 12
        add_child(cl)
        menu_root = cl
        var root := Control.new()
        root.set_anchors_preset(Control.PRESET_FULL_RECT)
        cl.add_child(root)

        # پس‌زمینهٔ باغچه با تیرگی
        var bg := TextureRect.new()
        bg.texture = load("res://assets/images/ground.png")
        bg.set_anchors_preset(Control.PRESET_FULL_RECT)
        bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        bg.stretch_mode = TextureRect.STRETCH_SCALE
        bg.modulate = Color(0.55, 0.55, 0.6)
        root.add_child(bg)
        var dim := ColorRect.new()
        dim.color = Color(0.02, 0.03, 0.04, 0.55)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(dim)

        # ذرات شناور شیشه‌ای در پس‌زمینه
        _spawn_menu_ambient(root)

        var layout := HBoxContainer.new()
        layout.set_anchors_preset(Control.PRESET_FULL_RECT)
        layout.alignment = BoxContainer.ALIGNMENT_CENTER
        layout.add_theme_constant_override("separation", 60)
        root.add_child(layout)

        # تصویر شلغم با شناوری + سایه نرم
        var char_box := VBoxContainer.new()
        char_box.alignment = BoxContainer.ALIGNMENT_CENTER
        layout.add_child(char_box)
        var player_img := TextureRect.new()
        player_img.texture = load("res://assets/images/player.png")
        player_img.custom_minimum_size = Vector2(300, 360)
        player_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        player_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        char_box.add_child(player_img)
        var tw := player_img.create_tween().set_loops()
        tw.tween_property(player_img, "position:y", -14.0, 1.2).as_relative().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
        tw.tween_property(player_img, "position:y", 14.0, 1.2).as_relative().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

        # پنل شیشه‌ای سمت راست
        var glass := UIKit.glass_panel(Color(0.12, 0.15, 0.22, 0.7), UIKit.COL_ACCENT, 20, 2)
        glass.custom_minimum_size = Vector2(380, 0)
        layout.add_child(glass)

        var right := UIKit.vbox(18)
        right.alignment = BoxContainer.ALIGNMENT_CENTER
        glass.add_child(right)

        var title := UIKit.title_label("شلغم جنگجو", 78)
        right.add_child(title)
        var sub := UIKit.label("بقا در باغچه — شب‌های حملهٔ آفت‌ها", 24, UIKit.COL_ACCENT, true)
        sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        right.add_child(sub)

        # دکمهٔ «ادامه» فقط وقتی سیو ران موجود باشد
        if Game.has_run_save():
                var cont_btn := UIKit.button("ادامه بازی", 28, UIKit.COL_GOLD)
                cont_btn.custom_minimum_size = Vector2(280, 62)
                cont_btn.pressed.connect(_continue_game)
                right.add_child(cont_btn)

        var start_btn := UIKit.button("شروع بازی جدید", 28, UIKit.COL_ACCENT)
        start_btn.custom_minimum_size = Vector2(280, 62)
        start_btn.pressed.connect(_show_char_select)
        right.add_child(start_btn)

        var char_btn := UIKit.button("انتخاب کاراکتر: " + Game.CHARS[Game.char_id]["name"], 20, UIKit.COL_GOLD)
        char_btn.custom_minimum_size = Vector2(280, 52)
        char_btn.pressed.connect(func(): _show_char_select(true))
        right.add_child(char_btn)

        var options_btn := UIKit.button("تنظیمات", 22, Color(0.7, 0.75, 0.85))
        options_btn.custom_minimum_size = Vector2(280, 52)
        options_btn.pressed.connect(_show_options_panel)
        right.add_child(options_btn)

        var story_btn := UIKit.button("داستان بازی", 22, UIKit.COL_GOLD)
        story_btn.custom_minimum_size = Vector2(280, 52)
        story_btn.pressed.connect(func(): _show_text_panel("داستان", STORY_TEXT))
        right.add_child(story_btn)

        var help_btn := UIKit.button("راهنما", 22, Color(0.6, 0.7, 0.95))
        help_btn.custom_minimum_size = Vector2(280, 52)
        help_btn.pressed.connect(func(): _show_text_panel("راهنما", HELP_TEXT))
        right.add_child(help_btn)

        # آمار بهترین رکورد (از سیو متا)
        var best := int(Game.meta.get("best_wave", 0))
        if best > 0:
                var best_l := UIKit.label("بهترین رکورد: موج " + Game.fa_num(best), 16, Color(0.8, 0.82, 0.86))
                best_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
                right.add_child(best_l)

        var footer := UIKit.label("گودوت ۴ • سبک Brotato • کاراکتر: شلغم", 15, Color(0.7, 0.72, 0.78))
        footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        right.add_child(footer)

# ذرات شناور ملایم در پس‌زمینهٔ منو
func _spawn_menu_ambient(parent: Control) -> void:
        var p := CPUParticles2D.new()
        p.texture = preload("res://assets/images/fx_dot.png")
        p.amount = 30
        p.lifetime = 6.0
        p.position = Vector2(640, 720)
        p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
        p.emission_rect_extents = Vector2(640, 20)
        p.direction = Vector2(0, -1)
        p.spread = 20.0
        p.gravity = Vector2(0, -15)
        p.initial_velocity_min = 15.0
        p.initial_velocity_max = 40.0
        p.scale_amount_min = 0.3
        p.scale_amount_max = 0.8
        p.color = Color(0.4, 0.8, 0.75, 0.5)
        p.z_index = 1
        parent.add_child(p)
        p.emitting = true

# ساخت overlay به‌صورت CanvasLayer با لایهٔ بالا (بالای HUD/Shop/LevelUp)
# این مهم است چون Control زیر CanvasLayer ها رسم می‌شود
func _make_overlay(layer := 15, paused_mode := false) -> Control:
        _clear_overlay()
        var cl := CanvasLayer.new()
        cl.layer = layer
        # در حالت مکث از WHEN_PAUSED استفاده کن، در غیر اینصورت ALWAYS برای کلیک در منو
        cl.process_mode = Node.PROCESS_MODE_WHEN_PAUSED if paused_mode else Node.PROCESS_MODE_ALWAYS
        add_child(cl)
        overlay_root = cl
        var root := Control.new()
        root.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.mouse_filter = Control.MOUSE_FILTER_STOP
        cl.add_child(root)
        return root

func _show_text_panel(title: String, body: String) -> void:
        Sfx.play("click", -4.0)
        var root := _make_overlay()
        var dim := ColorRect.new()
        dim.color = Color(0, 0, 0, 0.7)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.add_child(dim)
        dim.gui_input.connect(func(ev: InputEvent):
                if ev is InputEventMouseButton and ev.pressed:
                        _clear_overlay())
        var center := CenterContainer.new()
        center.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(center)
        var panel := UIKit.glass_panel(Color(0.12, 0.15, 0.22, 0.85), UIKit.COL_BORDER, 16, 2)
        center.add_child(panel)
        var v := UIKit.vbox(14)
        panel.add_child(v)
        v.custom_minimum_size = Vector2(640, 0)
        var t := UIKit.title_label(title, 40)
        v.add_child(t)
        var body_l := UIKit.label(body, 19, UIKit.COL_TEXT)
        body_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        body_l.custom_minimum_size = Vector2(620, 0)
        v.add_child(body_l)
        var close_btn := UIKit.button("بستن", 18, UIKit.COL_ACCENT)
        close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        close_btn.pressed.connect(func(): _clear_overlay(); Sfx.play("click", -6.0))
        v.add_child(close_btn)

func _clear_overlay() -> void:
        if overlay_root != null and is_instance_valid(overlay_root):
                overlay_root.queue_free()
        overlay_root = null

# ─────────────── پنل تنظیمات ───────────────
func _show_options_panel() -> void:
        Sfx.play("click", -4.0)
        var root := _make_overlay()
        var dim := ColorRect.new()
        dim.color = Color(0, 0, 0, 0.7)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.add_child(dim)
        var center := CenterContainer.new()
        center.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(center)
        var panel := UIKit.glass_panel(Color(0.12, 0.15, 0.22, 0.92), UIKit.COL_ACCENT, 16, 2)
        center.add_child(panel)
        var v := UIKit.vbox(16)
        panel.add_child(v)
        v.custom_minimum_size = Vector2(520, 0)

        var t := UIKit.title_label("تنظیمات", 42)
        v.add_child(t)

        # سختی
        var diff_label := UIKit.label("سختی بازی: " + Options.difficulty_label(), 20, UIKit.COL_TEXT, true)
        diff_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(diff_label)
        var diff_hbox := UIKit.hbox(10)
        diff_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
        v.add_child(diff_hbox)
        for d in [0.7, 1.0, 1.3]:
                var lbl := "آسان" if d < 0.9 else ("عادی" if d < 1.1 else "سخت")
                var dbtn := UIKit.button(lbl, 18, UIKit.COL_ACCENT if absf(Options.difficulty - d) < 0.05 else Color(0.5, 0.55, 0.65))
                dbtn.custom_minimum_size = Vector2(120, 44)
                var _d: float = float(d)
                dbtn.pressed.connect(func():
                        Options.difficulty = _d
                        Options.apply_difficulty()
                        Options.save_options()
                        Sfx.play("click", -4.0)
                        _clear_overlay()
                        _show_options_panel())
                diff_hbox.add_child(dbtn)

        # صدا
        var vol_label := UIKit.label("صدا: " + Game.fa_num(int(Options.master_volume * 100)) + "٪", 20, UIKit.COL_TEXT, true)
        vol_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(vol_label)
        var vol_slider := HSlider.new()
        vol_slider.min_value = 0.0
        vol_slider.max_value = 1.0
        vol_slider.step = 0.05
        vol_slider.value = Options.master_volume
        vol_slider.custom_minimum_size = Vector2(400, 30)
        vol_slider.value_changed.connect(func(val: float):
                Options.master_volume = val
                Options.apply_to_audio()
                vol_label.text = "صدا: " + Game.fa_num(int(val * 100)) + "٪")
        v.add_child(vol_slider)

        # لرزش صفحه
        var shake_btn := UIKit.button(
                "لرزش صفحه: " + ("روشن" if Options.screen_shake else "خاموش"),
                18, UIKit.COL_ACCENT if Options.screen_shake else Color(0.5, 0.55, 0.65))
        shake_btn.custom_minimum_size = Vector2(280, 44)
        shake_btn.pressed.connect(func():
                Options.screen_shake = not Options.screen_shake
                Options.save_options()
                Sfx.play("click", -4.0)
                _clear_overlay()
                _show_options_panel())
        v.add_child(shake_btn)

        # دکمه بازگشت
        var close_btn := UIKit.button("بازگشت", 20, UIKit.COL_ACCENT)
        close_btn.custom_minimum_size = Vector2(200, 48)
        close_btn.pressed.connect(func():
                Options.save_options()
                Options.apply_difficulty()
                _clear_overlay()
                _show_menu()
                Sfx.play("click", -6.0))
        v.add_child(close_btn)

        # اطلاعات سیو
        var si := "بهترین رکورد: موج " + Game.fa_num(int(Game.meta.get("best_wave", 0)))
        si += "\nکل دشمن‌های کشته‌شده: " + Game.fa_num(int(Game.meta.get("total_kills", 0)))
        si += "\nکل بازی‌ها: " + Game.fa_num(int(Game.meta.get("total_runs", 0)))
        var stats_l := UIKit.label(si, 15, Color(0.7, 0.72, 0.78))
        stats_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(stats_l)

# ─────────────── انتخاب کاراکتر ───────────────
# موبایل‌دوست: کل کاراکتر قابل ضربه است. اگر از «شروع بازی جدید» آمده باشیم
# ضربه روی کاراکتر = شروع فوری بازی با همان کاراکتر (یک ضربه، صفر سرگردانی!)
func _show_char_select(select_only := false) -> void:
        if not select_only:
                Sfx.play("buy", -4.0)
        else:
                Sfx.play("click", -4.0)
        var touch := _has_touch()
        var root := _make_overlay()
        var dim := ColorRect.new()
        dim.color = Color(0, 0, 0, 0.75)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
        root.add_child(dim)
        var center := CenterContainer.new()
        center.set_anchors_preset(Control.PRESET_FULL_RECT)
        # فاصله از لبهٔ پایین — ناحیهٔ ژست/نوار ناوبری اندروید را اشغال نکن
        center.offset_top = 10
        center.offset_bottom = -46
        root.add_child(center)
        var panel := UIKit.glass_panel(Color(0.12, 0.15, 0.22, 0.92), UIKit.COL_ACCENT, 18, 2)
        center.add_child(panel)
        var v := UIKit.vbox(12)
        panel.add_child(v)
        var t := UIKit.title_label("کاراکترت را انتخاب کن", 40)
        v.add_child(t)
        var sub_txt := ""
        if touch:
                sub_txt = "روی هر کاراکتر ضربه بزنی، همو بازی شروع می‌شود" if not select_only \
                        else "روی کاراکتر ضربه بزن تا انتخاب شود"
        else:
                sub_txt = "برای شروع، کاراکتر را انتخاب کن" if not select_only \
                        else "قابلیت ویژه با کلید Space فعال می‌شود"
        var sub := UIKit.label(sub_txt, 17, Color(0.8, 0.82, 0.86))
        sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(sub)
        var cards := UIKit.hbox(16)
        cards.alignment = BoxContainer.ALIGNMENT_CENTER
        v.add_child(cards)
        for cid in Game.CHARS:
                var cdef: Dictionary = Game.CHARS[cid]
                var accent := UIKit.COL_ACCENT if cid == Game.char_id else UIKit.COL_BORDER
                var card := UIKit.glass_card(accent, Vector2(240, 292))
                cards.add_child(card)
                var cv := UIKit.vbox(5)
                card.add_child(cv)
                var img := TextureRect.new()
                img.texture = load(cdef["sprite"])
                img.custom_minimum_size = Vector2(0, 96)
                img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
                img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
                cv.add_child(img)
                var nm := UIKit.label(cdef["name"], 21, UIKit.COL_GOLD, true)
                nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
                cv.add_child(nm)
                var ttl := UIKit.label(cdef["title"], 13, accent, true)
                ttl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
                cv.add_child(ttl)
                var desc := UIKit.label(cdef["desc"], 12, Color(0.82, 0.84, 0.88))
                desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
                desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
                cv.add_child(desc)
                var ab := UIKit.label("قابلیت: " + cdef["ability"]["name"] + " — " + cdef["ability"]["desc"], 12, UIKit.COL_ACCENT)
                ab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
                ab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
                cv.add_child(ab)
                # کل کارکت لمس‌پذیر — دکمهٔ شفاف روی کل کارت
                var pick := Button.new()
                pick.set_anchors_preset(Control.PRESET_FULL_RECT)
                pick.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
                for st in ["normal", "hover", "pressed", "focus", "disabled"]:
                        pick.add_theme_stylebox_override(st, StyleBoxEmpty.new())
                var _cid: String = cid
                # select_only=false یعنی از «شروع بازی جدید» آمده‌ایم → ضربه روی کارت = شروع فوری
                pick.pressed.connect(func(): _pick_character(_cid, not select_only))
                card.add_child(pick)
        # دکمهٔ شروع با کاراکتر فعلی (برای کسانی که فقط «شروع» می‌خواهند)
        if not select_only:
                var start_now := UIKit.button("با کاراکتر فعلی شروع کن: " + Game.CHARS[Game.char_id]["name"], 17, UIKit.COL_GOLD)
                start_now.custom_minimum_size = Vector2(280, 50)
                start_now.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
                start_now.pressed.connect(func():
                        _clear_overlay()
                        _start_game())
                v.add_child(start_now)
        var back := UIKit.button("بازگشت", 16, Color(0.7, 0.75, 0.85))
        back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        back.pressed.connect(func(): _clear_overlay(); _show_menu())
        v.add_child(back)

# انتخاب کاراکتر — و اگر از جریان «شروع بازی جدید» آمده باشیم، شروع فوری
func _pick_character(cid: String, start_now: bool) -> void:
        Game.char_id = cid
        Game.meta["char_id"] = cid
        Game.save_meta()
        Sfx.play("buy", 0.0)
        if start_now:
                _clear_overlay()
                _start_game()
        else:
                _clear_overlay()
                _show_menu()

# ─────────────── شروع/چرخهٔ بازی ───────────────
func _start_game() -> void:
        Sfx.play("buy", -4.0)
        if menu_root != null and is_instance_valid(menu_root):
                menu_root.queue_free()
                menu_root = null
        _clear_overlay()
        _clear_gameplay()
        Game.clear_run_save()   # شروع تازه = پاک کردن سیو ران قبلی
        Game.new_run()
        Options.apply_difficulty()

        arena = ArenaScript.new()
        arena.name = "Arena"
        add_child(arena)
        hud = HudScript.new()
        add_child(hud)
        level_up_panel = LevelUpScript.new()
        add_child(level_up_panel)
        shop_panel = ShopScript.new()
        add_child(shop_panel)
        shop_panel.next_wave_requested.connect(_on_next_wave)
        level_up_panel.all_done.connect(_on_level_ups_done)

        arena.wave_started.connect(_on_wave_started)
        arena.wave_finished.connect(_on_wave_finished)
        arena.player_died.connect(_on_player_died)
        arena.boss_died.connect(_on_boss_died)
        arena.start_wave(1)

# ادامه از سیو ران
func _continue_game() -> void:
        Sfx.play("buy", -4.0)
        if menu_root != null and is_instance_valid(menu_root):
                menu_root.queue_free()
                menu_root = null
        _clear_overlay()
        _clear_gameplay()
        if not Game.load_run():
                # اگه لود نشد، شروع تازه
                _start_game()
                return
        Options.apply_difficulty()

        arena = ArenaScript.new()
        arena.name = "Arena"
        add_child(arena)
        hud = HudScript.new()
        add_child(hud)
        level_up_panel = LevelUpScript.new()
        add_child(level_up_panel)
        shop_panel = ShopScript.new()
        add_child(shop_panel)
        shop_panel.next_wave_requested.connect(_on_next_wave)
        level_up_panel.all_done.connect(_on_level_ups_done)

        arena.wave_started.connect(_on_wave_started)
        arena.wave_finished.connect(_on_wave_finished)
        arena.player_died.connect(_on_player_died)
        arena.boss_died.connect(_on_boss_died)
        # شروع از موج ذخیره‌شده
        arena.start_wave(Game.wave)

func _clear_gameplay() -> void:
        for n in [arena, hud, level_up_panel, shop_panel]:
                if n != null and is_instance_valid(n):
                        n.queue_free()
        arena = null
        hud = null
        level_up_panel = null
        shop_panel = null
        get_tree().paused = false

func _on_wave_started(_w: int, _d: float, _biome: int, _mod: int) -> void:
        if hud != null and is_instance_valid(hud):
                hud._refresh_weapons()
                hud.show_boss(false)

func _on_next_wave() -> void:
        if arena != null and is_instance_valid(arena):
                arena.start_wave(Game.wave + 1)

func _on_level_ups_done() -> void:
        # اگر لول‌آپ در لحظهٔ پایان موج بود، بعد از انتخاب‌ها فروشگاه باز شود
        var can_shop := Game.wave < Game.MAX_WAVE or Game.endless
        if Game.state == "playing" and arena != null and is_instance_valid(arena) and not arena.wave_running and can_shop:
                if shop_panel != null and is_instance_valid(shop_panel):
                        shop_panel.open()

func _on_wave_finished() -> void:
        if Game.state != "playing":
                return
        if Game.wave >= Game.MAX_WAVE and not Game.endless:
                # فقط اگر باس زنده مانده باشد — ولی موج‌های باس تا مرگ باس ادامه دارند
                _show_game_over("موج آخر تمام شد اما کدو زنده ماند...", true)
                return
        if shop_panel != null and is_instance_valid(shop_panel):
                shop_panel.open()

func _on_boss_died() -> void:
        var is_final := Game.wave >= Game.MAX_WAVE and not Game.endless
        if is_final:
                Game.state = "win"
                # انیمیشن پیروزی شلغم
                if arena != null and is_instance_valid(arena):
                        if arena.player != null and is_instance_valid(arena.player):
                                arena.player.play_victory()
                        # کانفتی بزرگ
                        for i in 3:
                                FX.confetti(arena.fx_layer, arena.player.global_position + Vector2(randf_range(-200, 200), randf_range(-100, 100)), 30)
                        # جمع‌آوری فیروزه‌های زمین
                        for p in get_tree().get_nodes_in_group("pickups"):
                                if is_instance_valid(p):
                                        if p.kind == "material":
                                                Game.add_materials(1)
                                                Game.add_xp(1)
                                        p.queue_free()
                await get_tree().create_timer(1.8).timeout
                _show_victory()
        else:
                # باس این دهه شکست خورد — جشن کوچک؛ فروشگاه با wave_finished باز می‌شود
                Game.meta["unlocked_endless"] = true
                if arena != null and is_instance_valid(arena) and arena.player != null and is_instance_valid(arena.player):
                        FX.confetti(arena.fx_layer, arena.player.global_position, 20)
                Sfx.play("evolve", -2.0)
                if hud != null and is_instance_valid(hud):
                        hud.show_banner("☠ باس نابود شد! ☠")

func _on_player_died() -> void:
        await get_tree().create_timer(1.0).timeout
        _show_game_over("شلغم به قابلمه رسید...", false)

# ─────────────── پنل‌های پایان (شیشه‌ای) ───────────────
func _stats_text() -> String:
        return "موج‌های مقاومت: %s\nدشمن‌های نابودشده: %s\nسطح شلغم: %s\nفیروزهٔ باقی‌مانده: %s\nسلاح‌ها: %s\nبهترین کامبو: %s" % [
                Game.fa_num(Game.wave), Game.fa_num(Game.kills), Game.fa_num(Game.level),
                Game.fa_num(Game.materials), Game.fa_num(Game.weapons.size()), Game.fa_num(Game.combo_best)]

func _end_panel(title: String, title_color: Color, sub: String, win: bool) -> void:
        var root := _make_overlay(20, true)
        var dim := ColorRect.new()
        dim.color = Color(0, 0, 0, 0.75)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(dim)
        var center := CenterContainer.new()
        center.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(center)
        var panel := UIKit.glass_panel(Color(0.12, 0.15, 0.22, 0.9), title_color, 18, 3)
        center.add_child(panel)
        var v := UIKit.vbox(16)
        v.alignment = BoxContainer.ALIGNMENT_CENTER
        panel.add_child(v)
        var t := UIKit.title_label(title, 54)
        t.add_theme_color_override("font_color", title_color)
        v.add_child(t)
        var s := UIKit.label(sub, 20, UIKit.COL_TEXT)
        s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(s)
        var stats := UIKit.label(_stats_text(), 18, Color(0.85, 0.87, 0.9))
        stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(stats)
        var btns := UIKit.hbox(16)
        btns.alignment = BoxContainer.ALIGNMENT_CENTER
        v.add_child(btns)
        var again := UIKit.button("دوباره تلاش کن", 22, UIKit.COL_ACCENT)
        again.pressed.connect(_start_game)
        btns.add_child(again)
        # ادامهٔ بی‌پایان — فقط در پیروزی
        if win:
                var endless_btn := UIKit.button("ادامهٔ بی‌پایان ←", 22, UIKit.COL_GOLD)
                endless_btn.pressed.connect(_continue_endless)
                btns.add_child(endless_btn)
        var to_menu := UIKit.button("منوی اصلی", 22, UIKit.COL_GOLD if not win else UIKit.COL_ACCENT)
        to_menu.pressed.connect(func(): _clear_overlay(); _show_menu())
        btns.add_child(to_menu)

func _continue_endless() -> void:
        _clear_overlay()
        Game.endless = true
        Game.save_meta()
        get_tree().paused = false
        Game.state = "playing"
        Sfx.play("buy", 0.0)
        if hud != null and is_instance_valid(hud):
                hud.show_banner("حالت بی‌پایان — تا کجا می‌توانی بروی؟")
        # موج بعدی شروع می‌شود
        if arena != null and is_instance_valid(arena):
                arena.start_wave(Game.wave + 1)

func _show_victory() -> void:
        Game.save_meta()
        Game.clear_run_save()   # پیروزی = پاک کردن سیو ران
        Game.meta["wins"] = int(Game.meta.get("wins", 0)) + 1
        Game.meta["unlocked_endless"] = true
        Music.play_music("victory")
        _end_panel("پیروزی!", UIKit.COL_ACCENT, "کدوی عظیم‌الجثه شکست خورد؛ باغچهٔ مادربزرگ نجات یافت!\nشلغم جنگجو حالا یک افسانه است — یا در حالت بی‌پایان ادامه بده!", true)
        # کانفتی مداوم روی پنل
        if overlay_root != null:
                var p := CPUParticles2D.new()
                p.texture = preload("res://assets/images/fx_star.png")
                p.amount = 50
                p.lifetime = 3.0
                p.position = Vector2(640, -20)
                p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
                p.emission_rect_extents = Vector2(640, 20)
                p.direction = Vector2(0, 1)
                p.spread = 40.0
                p.gravity = Vector2(0, 120)
                p.initial_velocity_min = 100.0
                p.initial_velocity_max = 250.0
                p.angular_velocity_min = -360.0
                p.angular_velocity_max = 360.0
                p.scale_amount_min = 0.4
                p.scale_amount_max = 1.0
                p.color = Color(1, 0.85, 0.3)
                overlay_root.add_child(p)
                p.emitting = true

func _show_game_over(reason: String, boss_survived := false) -> void:
        if Game.state == "win":
                return
        Game.state = "over"
        get_tree().paused = false
        Game.save_meta()   # ذخیره بهترین رکورد
        Game.clear_run_save()   # مرگ = پاک کردن سیو ران
        Music.play_music("gameover")
        Sfx.play("dirge", -2.0)
        _end_panel("باغچه سقوط کرد...", UIKit.COL_RED, reason, false)
        if boss_survived:
                Sfx.play("roar", -2.0)

# ─────────────── مکث ───────────────
func _unhandled_input(event: InputEvent) -> void:
        if event.is_action_pressed("ui_cancel"):
                _toggle_pause()

# دکمهٔ Back اندروید — خروج ناگهانی نیست؛ مثل Esc رفتار می‌کند
func _on_go_back() -> void:
        if Game.state == "menu":
                # در منو، دکمهٔ برگشت یعنی خروج از برنامه
                get_tree().quit()
        else:
                _toggle_pause()

func _toggle_pause() -> void:
        if Game.state == "playing" and arena != null:
                Game.state = "paused"
                get_tree().paused = true
                _show_pause_menu()
        elif Game.state == "paused":
                _resume()

func _show_pause_menu() -> void:
        var root := _make_overlay(20, true)
        var dim := ColorRect.new()
        dim.color = Color(0, 0, 0, 0.6)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(dim)
        var center := CenterContainer.new()
        center.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(center)
        var panel := UIKit.glass_panel(Color(0.12, 0.15, 0.22, 0.85), UIKit.COL_BORDER, 16, 2)
        center.add_child(panel)
        var v := UIKit.vbox(12)
        panel.add_child(v)
        var t := UIKit.title_label("مکث", 42)
        v.add_child(t)
        var resume := UIKit.button("ادامه", 22, UIKit.COL_ACCENT)
        resume.pressed.connect(_resume)
        v.add_child(resume)
        # سیو وسط ران و خروج
        var save_exit := UIKit.button("سیو و خروج به منو", 22, UIKit.COL_GOLD)
        save_exit.pressed.connect(func():
                Game.save_run()
                get_tree().paused = false
                _show_menu())
        v.add_child(save_exit)
        var restart := UIKit.button("شروع دوباره", 22, Color(0.9, 0.6, 0.4))
        restart.pressed.connect(func(): get_tree().paused = false; _start_game())
        v.add_child(restart)
        var menu := UIKit.button("منوی اصلی (بدون سیو)", 22, Color(0.7, 0.75, 0.85))
        menu.pressed.connect(func(): get_tree().paused = false; _show_menu())
        v.add_child(menu)

func _resume() -> void:
        _clear_overlay()
        get_tree().paused = false
        Game.state = "playing"
        Sfx.play("click", -6.0)

# ─────────────── به‌روزرسانی HUD در فریم ───────────────
func _process(_delta: float) -> void:
        if hud == null or not is_instance_valid(hud):
                return
        if Game.state == "playing":
                hud.set_time(Game.wave_time_left)
                if arena != null and is_instance_valid(arena) and arena.boss_ref != null and is_instance_valid(arena.boss_ref) and arena.boss_ref.alive:
                        hud.show_boss(true, arena.boss_ref.hp / arena.boss_ref.max_hp, arena.boss_ref._boss_name)
                else:
                        hud.show_boss(false)

# ─────────────── تست خودکار (هدلس) ───────────────
func _smoketest() -> void:
        print("[SMOKE] begin")
        await get_tree().create_timer(0.4).timeout
        _start_game()
        await get_tree().create_timer(1.5).timeout
        print("[SMOKE] combat test: spawning enemies next to player")
        for i in 3:
                arena.spawn_enemy("worm", arena.player.global_position + Vector2(70.0 + i * 12.0, 0))
        await get_tree().create_timer(2.0).timeout
        print("[SMOKE] after_combat kills=", Game.kills, " hp=", Game.hp, " xp=", Game.xp, " mats=", Game.materials, " combo=", Game.combo)
        print("[SMOKE] all-weapons test: giving all ", Game.WEAPONS.size(), " weapons")
        var all_w: Array = []
        for wid in Game.WEAPONS:
                all_w.append({"id": wid, "level": 2})
        Game.weapons = all_w
        arena.player.build_weapons()
        for i in 8:
                arena.spawn_enemy("worm", arena.player.global_position + Vector2(100.0 + i * 34.0, randf_range(-50, 50)))
        arena.spawn_enemy("mushroom", arena.player.global_position + Vector2(140.0, 60.0))
        await get_tree().create_timer(3.5).timeout
        print("[SMOKE] after_all_weapons kills=", Game.kills, " hp=", Game.hp, " weapons=", Game.weapons.size(), " combo=", Game.combo)
        Game.add_xp(40)
        await get_tree().create_timer(0.8).timeout
        print("[SMOKE] levelup_visible=", level_up_panel.visible, " level=", Game.level)
        for i in 8:
                if not level_up_panel.visible:
                        break
                level_up_panel.pick_first()
                await get_tree().create_timer(0.3).timeout
        print("[SMOKE] after_levelup state=", Game.state, " stats_hp=", Game.stat("max_hp"))
        Game.add_materials(500)
        arena.force_wave_end()
        await get_tree().create_timer(0.8).timeout
        for i in 8:
                if not level_up_panel.visible:
                        break
                level_up_panel.pick_first()
                await get_tree().create_timer(0.3).timeout
        print("[SMOKE] shop_visible=", shop_panel.visible, " offers=", shop_panel.offers.size())
        shop_panel.buy_first_affordable()
        shop_panel._on_next()
        await get_tree().create_timer(3.0).timeout
        print("[SMOKE] wave=", Game.wave, " weapons=", Game.weapons.size(), " kills=", Game.kills, " hp=", Game.hp, " state=", Game.state, " biome=", arena.biome_id)
        print("[SMOKE] SMOKE_TEST_OK")
        get_tree().quit(0)

func _smokewaves() -> void:
        print("[WAVES] begin — full ", Game.MAX_WAVE, " wave sweep")
        await get_tree().create_timer(0.4).timeout
        _start_game()
        Game.stats["max_hp"] = 99999.0
        Game.hp = 99999.0
        Game.stats["harvesting"] = 50.0
        Game.stats["damage_pct"] = 400.0
        for w in range(1, Game.MAX_WAVE + 1):
                await get_tree().create_timer(0.15).timeout
                for i in 12:
                        if not level_up_panel.visible:
                                break
                        level_up_panel.pick_first()
                        await get_tree().create_timer(0.05).timeout
                if Game.wave >= Game.MAX_WAVE:
                        # موج آخر: کشتن باس نهایی
                        await get_tree().create_timer(0.5).timeout
                        print("[WAVES] final boss alive=", is_instance_valid(arena.boss_ref) and arena.boss_ref.alive, " state=", Game.state)
                        if arena.boss_ref != null and is_instance_valid(arena.boss_ref):
                                arena.boss_ref.take_damage(9999999.0)
                        await get_tree().create_timer(3.0).timeout
                        break
                if Game.state == "playing":
                        if WaveMod.is_boss_wave(Game.wave):
                                # موج باس: کشتن باس برای پایان موج
                                await get_tree().create_timer(0.4).timeout
                                if arena.boss_ref != null and is_instance_valid(arena.boss_ref):
                                        arena.boss_ref.take_damage(9999999.0)
                                await get_tree().create_timer(0.6).timeout
                        else:
                                arena.force_wave_end()
                                await get_tree().create_timer(0.2).timeout
                        for i in 12:
                                if not level_up_panel.visible:
                                        break
                                level_up_panel.pick_first()
                                await get_tree().create_timer(0.05).timeout
                if Game.state == "shop" and shop_panel != null and is_instance_valid(shop_panel):
                        if w % 20 == 0:
                                print("[WAVES] wave ", w, " biome=", arena.biome_id, " mod=", arena.mod_id, " cleared -> shop -> next")
                        shop_panel._on_next()
                        await get_tree().create_timer(0.15).timeout
        print("[WAVES] final state=", Game.state, " wave=", Game.wave, " kills=", Game.kills, " level=", Game.level, " best_combo=", Game.combo_best)
        if Game.state == "win":
                print("[WAVES] WAVES_TEST_OK")
                get_tree().quit(0)
        else:
                print("[WAVES] WAVES_TEST_FAIL")
                get_tree().quit(1)
