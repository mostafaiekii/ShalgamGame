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

const STORY_TEXT := "باغچهٔ مادربزرگ زیر محاصرهٔ بی‌رحم‌ترین آفت‌های ایران است! کرم‌ها، قارچ‌های خشمگین، هویج‌های کمان‌دار، موش‌های دزد، ملخ‌ها و عنکبوت‌های تارباف برای تصرف آخرین باغچهٔ سالم آمده‌اند.\n\nشلغمِ جنگجو تنها اما سرسخت، ۱۰۰ موج حمله را از ۸ اقلیم مختلف دوام می‌آورد. هر ۱۰ موج یک باس عظیم از راه می‌رسد: از کدوی غول‌پیکر تا کدوی عظیم‌الجثه در موج آخر!\n\nفیروزه جمع کن، سلاح‌ها را تا سطح ۴ ارتقا بده و با آیتم درست، تکامل‌شان بده؛ دستیارها بخر و در پایان، افسانهٔ باغچه شو!"


var arena: Node2D = null
var hud: CanvasLayer = null
var level_up_panel: CanvasLayer = null
var shop_panel: CanvasLayer = null
var menu_root: Node = null
var overlay_root: Node = null
var touch_controls: TouchControls = null

func _notification(what: int) -> void:
        # ذخیرهٔ خودکار ران در هر لحظهٔ خروج — مهم برای اندروید و دسکتاپ
        match what:
                NOTIFICATION_APPLICATION_PAUSED, \
                NOTIFICATION_APPLICATION_FOCUS_OUT, \
                NOTIFICATION_WM_CLOSE_REQUEST, \
                NOTIFICATION_WM_GO_BACK_REQUEST:
                        Game.save_run()
                        if what == NOTIFICATION_WM_CLOSE_REQUEST:
                                get_tree().quit()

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
        # چک اینترنت در شروع — نتیجه برای مسیر تبلیغ/سکهٔ احیا کش می‌شود
        Net.check(func(_ok: bool) -> void: pass)
        # دکمهٔ Back اندروید — به‌جای بستن ناگهانی، مکث/خروج امن
        get_window().go_back_requested.connect(_on_go_back)
        var args := OS.get_cmdline_user_args()
        if args.has("--smoketest"):
                _smoketest()
        elif args.has("--smokewaves"):
                _smokewaves()
        elif args.has("--testchars"):
                _testchars()
        elif args.has("--testsave"):
                _testsave()
        elif args.has("--testassets"):
                _testassets()
        elif args.has("--shots"):
                _shots()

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

        # دکمهٔ «ادامه» فقط وقتی سیو ران موجود باشد — با شمارهٔ موج ذخیره‌شده
        var run_info := Game.run_save_info()
        if not run_info.is_empty():
                var cont_btn := UIKit.button("ادامه بازی — موج " + Game.fa_num(int(run_info.get("wave", 1))) + " (" + str(run_info.get("char_name", "")) + ")", 22, UIKit.COL_GOLD, "res://assets/images/fx_star.png")
                cont_btn.custom_minimum_size = Vector2(300, 62)
                cont_btn.pressed.connect(_continue_game)
                right.add_child(cont_btn)

        var start_btn := UIKit.button("شروع بازی جدید", 28, UIKit.COL_ACCENT, "res://assets/images/player.png")
        start_btn.custom_minimum_size = Vector2(280, 62)
        start_btn.pressed.connect(_start_game)
        right.add_child(start_btn)

        # مارکت‌پلیس — سکه/حذف تبلیغات/سلاح ویژه (درگاه مایکت/کافه‌بازار آمادهٔ اتصال)
        var market_btn := UIKit.button("مارکت‌پلیس", 22, UIKit.COL_GOLD, "res://assets/images/pickup_material.png")
        market_btn.custom_minimum_size = Vector2(280, 52)
        market_btn.pressed.connect(_show_market)
        right.add_child(market_btn)

        var options_btn := UIKit.button("تنظیمات", 22, Color(0.7, 0.75, 0.85), "res://assets/images/fx_ring.png")
        options_btn.custom_minimum_size = Vector2(280, 52)
        options_btn.pressed.connect(_show_options_panel)
        right.add_child(options_btn)

        var story_btn := UIKit.button("داستان بازی", 22, UIKit.COL_GOLD)
        story_btn.custom_minimum_size = Vector2(280, 52)
        story_btn.pressed.connect(func(): _show_text_panel("داستان", STORY_TEXT))
        right.add_child(story_btn)


        # آمار بهترین رکورد (از سیو متا)
        var best := int(Game.meta.get("best_wave", 0))
        if best > 0:
                var best_l := UIKit.label("بهترین رکورد: موج " + Game.fa_num(best), 16, Color(0.8, 0.82, 0.86))
                best_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
                right.add_child(best_l)

        var footer := UIKit.label("نسخهٔ ۲.۷.۰ • گودوت ۴ • صداها: Kenney & OpenGameArt (CC0)", 14, Color(0.7, 0.72, 0.78))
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
        center.offset_bottom = -46
        root.add_child(center)
        var panel := UIKit.glass_panel(Color(0.12, 0.15, 0.22, 0.92), UIKit.COL_ACCENT, 16, 2)
        center.add_child(panel)
        var v := UIKit.vbox(14)
        panel.add_child(v)
        v.custom_minimum_size = Vector2(520, 0)

        var t := UIKit.title_label("تنظیمات", 42)
        v.add_child(t)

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

        # موسیقی
        var mus_label := UIKit.label("موسیقی: " + Game.fa_num(int(Options.music_volume * 100)) + "٪", 20, UIKit.COL_TEXT, true)
        mus_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(mus_label)
        var mus_slider := HSlider.new()
        mus_slider.min_value = 0.0
        mus_slider.max_value = 1.0
        mus_slider.step = 0.05
        mus_slider.value = Options.music_volume
        mus_slider.custom_minimum_size = Vector2(400, 30)
        mus_slider.value_changed.connect(func(val: float):
                Options.music_volume = val
                Music.set_volume(val)
                mus_label.text = "موسیقی: " + Game.fa_num(int(val * 100)) + "٪")
        v.add_child(mus_slider)

        # ویبرهٔ گوشی — واقعی، موقع دمیج خوردن شلغم
        var vib_btn := UIKit.button(
                "ویبرهٔ گوشی: " + ("روشن" if Options.vibration else "خاموش"),
                18, UIKit.COL_ACCENT if Options.vibration else Color(0.5, 0.55, 0.65))
        vib_btn.custom_minimum_size = Vector2(300, 46)
        vib_btn.pressed.connect(func():
                Options.vibration = not Options.vibration
                Options.save_options()
                Sfx.play("click", -4.0)
                vib_btn.text = "ویبرهٔ گوشی: " + ("روشن" if Options.vibration else "خاموش")
                vib_btn.add_theme_color_override("font_color", UIKit.COL_ACCENT if Options.vibration else Color(0.5, 0.55, 0.65)))
        v.add_child(vib_btn)

        # لرزش صفحه
        var shake_btn := UIKit.button(
                "لرزش صفحه: " + ("روشن" if Options.screen_shake else "خاموش"),
                18, UIKit.COL_ACCENT if Options.screen_shake else Color(0.5, 0.55, 0.65))
        shake_btn.custom_minimum_size = Vector2(300, 46)
        shake_btn.pressed.connect(func():
                Options.screen_shake = not Options.screen_shake
                Options.save_options()
                Sfx.play("click", -4.0)
                shake_btn.text = "لرزش صفحه: " + ("روشن" if Options.screen_shake else "خاموش")
                shake_btn.add_theme_color_override("font_color", UIKit.COL_ACCENT if Options.screen_shake else Color(0.5, 0.55, 0.65)))
        v.add_child(shake_btn)

        # ردپای طلایی — آپشن ویژهٔ امتیازدهندگان (از موج ۱۰ باز می‌شود)
        if Game.is_rated():
                var gold_btn := UIKit.button(
                        "ردپای طلایی: " + ("روشن" if Options.gold_trail else "خاموش"),
                        18, UIKit.COL_GOLD if Options.gold_trail else Color(0.5, 0.55, 0.65))
                gold_btn.custom_minimum_size = Vector2(300, 46)
                gold_btn.pressed.connect(func():
                        Options.gold_trail = not Options.gold_trail
                        Options.save_options()
                        Sfx.play("click", -4.0)
                        gold_btn.text = "ردپای طلایی: " + ("روشن" if Options.gold_trail else "خاموش")
                        gold_btn.add_theme_color_override("font_color", UIKit.COL_GOLD if Options.gold_trail else Color(0.5, 0.55, 0.65)))
                v.add_child(gold_btn)

        # سختی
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
                        for b in diff_hbox.get_children():
                                b.add_theme_color_override("font_color",
                                        UIKit.COL_ACCENT if absf(Options.difficulty - float(b.get_meta("diff", 1.0))) < 0.05 else Color(0.5, 0.55, 0.65)))
                dbtn.set_meta("diff", _d)
                diff_hbox.add_child(dbtn)

        # دکمه بازگشت
        var close_btn := UIKit.button("بازگشت", 20, UIKit.COL_ACCENT)
        close_btn.custom_minimum_size = Vector2(200, 48)
        close_btn.pressed.connect(func():
                Options.save_options()
                Options.apply_difficulty()
                Music.set_volume(Options.music_volume)
                _clear_overlay()
                Sfx.play("click", -6.0))
        v.add_child(close_btn)

# ─────────────── شروع/چرخهٔ بازی ───────────────
func _start_game() -> void:
        # سخت‌سازی: اول منو و اورلی حذف شود — هیچ خطایی نباید منو را گیر بیندازد
        _dismiss_menu()
        _clear_overlay()
        if Game.state == "playing" and arena != null and is_instance_valid(arena):
                return   # جلوگیری از شروع دوباره وسط بازی
        _clear_gameplay()   # پاک‌سازی کامل ران قبلی — رفع انباشت آرنا/HUD/کنترل لمس در «تلاش دوباره»
        Game.clear_run_save()   # شروع تازه = پاک کردن سیو ران قبلی
        Game.new_run()
        _rate_prompt_shown = false   # درخواست امتیاز در هر ران تازه فقط یک بار
        Options.apply_difficulty()
        _build_run_scene()
        arena.start_wave(1)
        _setup_touch_controls()
        Sfx.play("buy", -4.0)

# ساخت صحنهٔ ران (آرنا + HUD + پنل‌ها) — مشترک بین شروع/ادامه/تست
func _build_run_scene() -> void:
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

# ادامه از سیو ران
func _continue_game() -> void:
        # سخت‌سازی: اول منو و اورلی حذف شود — رفع باگ «گیر کردن در منو بعد از سیو»
        _dismiss_menu()
        _clear_overlay()
        if Game.state == "playing" and arena != null and is_instance_valid(arena):
                return   # جلوگیری از ادامهٔ دوباره وسط بازی
        _clear_gameplay()
        get_tree().paused = false
        Options.apply_difficulty()
        if not Game.load_run():
                # اگه لود نشد، شروع تازه
                _start_game()
                return
        _build_run_scene()
        # شروع از موج ذخیره‌شده — دقیقاً ادامهٔ همان ران
        if hud != null and is_instance_valid(hud):
                hud.show_banner("ادامه از موج " + Game.fa_num(Game.wave))
        arena.start_wave(Game.wave)
        _setup_touch_controls()
        Sfx.play("buy", -4.0)

# حذف فوری و مطمئن منوی اصلی
func _dismiss_menu() -> void:
        if menu_root != null and is_instance_valid(menu_root):
                menu_root.queue_free()
        menu_root = null
        get_tree().paused = false

func _clear_gameplay() -> void:
        for n in [arena, hud, level_up_panel, shop_panel, touch_controls]:
                if n != null and is_instance_valid(n):
                        n.queue_free()
        arena = null
        hud = null
        level_up_panel = null
        shop_panel = null
        touch_controls = null
        TouchControls.move_vec = Vector2.ZERO
        get_tree().paused = false

func _on_wave_started(_w: int, _d: float, _biome: int, _mod: int) -> void:
        if hud != null and is_instance_valid(hud):
                hud._refresh_weapons()
                hud.show_boss(false)
        # رسیدن به موج ۱۰ → درخواست امتیاز (تا کاربر امتیاز بدهد، هر بار که به موج ۱۰ برسد تکرار می‌شود)
        if _w == 10 and not Game.is_rated() and not _rate_prompt_shown:
                _rate_prompt_shown = true
                get_tree().create_timer(1.5).timeout.connect(_show_rate_prompt)

func _on_next_wave() -> void:
        if arena != null and is_instance_valid(arena):
                arena.start_wave(Game.wave + 1)
        # ذخیرهٔ خودکار هنگام رفتن به موج بعد
        Game.save_run()

func _on_level_ups_done() -> void:
        # ذخیرهٔ خودکار پس از انتخاب ارتقاها
        Game.save_run()
        # اگر لول‌آپ در لحظهٔ پایان موج بود، بعد از انتخاب‌ها فروشگاه باز شود
        var can_shop := Game.wave < Game.MAX_WAVE or Game.endless
        if Game.state == "playing" and arena != null and is_instance_valid(arena) and not arena.wave_running and can_shop:
                if shop_panel != null and is_instance_valid(shop_panel):
                        shop_panel.open()

func _on_wave_finished() -> void:
        if Game.state != "playing":
                return
        # ذخیرهٔ خودکار پس از هر موج — ادامه از همین‌جا ممکن است
        Game.save_run()
        Game.add_coins(5)   # پاداش پایان موج — سکهٔ مارکت‌پلیس
        if Game.wave >= Game.MAX_WAVE and not Game.endless:
                # فقط اگر باس زنده مانده باشد — ولی موج‌های باس تا مرگ باس ادامه دارند
                _show_game_over("موج آخر تمام شد اما کدو زنده ماند...", true)
                return
        if shop_panel != null and is_instance_valid(shop_panel):
                shop_panel.open()

func _on_boss_died() -> void:
        Game.add_coins(50)   # پاداش کشتن باس — سکهٔ مارکت‌پلیس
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
        return "امتیاز: %s\nموج‌های مقاومت: %s\nدشمن‌های نابودشده: %s\nسطح شلغم: %s\nبهترین کامبو: %s" % [
                Game.fa_num(Game.score), Game.fa_num(Game.wave), Game.fa_num(Game.kills),
                Game.fa_num(Game.level), Game.fa_num(Game.combo_best)]

func _end_panel(title: String, title_color: Color, sub: String, win: bool) -> void:
        # مهم: درخت در پایان بازی مکث نیست؛ اگر لایه WHEN_PAUSED ساخته شود
        # دکمه‌ها کور می‌شوند (باگ «پنجرهٔ مرگ که هیچ دکمه‌ای کار نمی‌کرد»)
        var root := _make_overlay(20, false)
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
        # گزینه‌های احیا — فقط در مرگ و فقط یک بار در هر ران
        if not win and not Game.revive_used:
                _add_revive_options(v)
        var to_menu := UIKit.button("منوی اصلی", 22, UIKit.COL_GOLD if not win else UIKit.COL_ACCENT)
        to_menu.pressed.connect(func(): _clear_overlay(); _show_menu())
        btns.add_child(to_menu)

# ─────────────── احیا با تماشای پیام حمایتی (۱۰ ثانیه) ───────────────
# این جایگاه، تبلیغ خودِ بازی است؛ در نسخهٔ اتصال درگاه، SDK مایکت/کافه‌بازار
# همین‌جا وارد می‌شود — ساختار UI و جریان پاداش بدون تغییر می‌ماند.
const REVIVE_AD_SECONDS := 10.0

var _revive_countdown: Label = null
var _revive_bar: ProgressBar = null
var _revive_t := 0.0
var _revive_running := false
var _over_reason := "شلغم به قابلمه رسید..."   # دلیل آخرین مرگ — برای برگشت از لغو تبلیغ

func _show_revive_ad() -> void:
        Sfx.play("click", -4.0)
        _revive_t = REVIVE_AD_SECONDS
        _revive_running = true
        # همیشه ALWAYS — درخت مکث نیست و لایه WHEN_PAUSED دکمهٔ لغو را کور می‌کرد
        var root := _make_overlay(22, false)
        var dim := ColorRect.new()
        dim.color = Color(0, 0, 0, 0.85)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(dim)
        var center := CenterContainer.new()
        center.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(center)
        var panel := UIKit.glass_panel(Color(0.10, 0.14, 0.20, 0.95), Color(0.5, 0.95, 0.6), 18, 3)
        center.add_child(panel)
        var v := UIKit.vbox(14)
        panel.add_child(v)
        v.custom_minimum_size = Vector2(520, 0)
        var t := UIKit.title_label("پیام حمایتی", 40)
        v.add_child(t)
        # محتوای پیام حمایتی — خودِ بازی
        var ad_img := TextureRect.new()
        ad_img.texture = load("res://assets/images/player.png")
        ad_img.custom_minimum_size = Vector2(0, 120)
        ad_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        ad_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
        v.add_child(ad_img)
        var s := UIKit.label("شلغم برای برگشتن به میدان کمی تشویق می‌خواهد!\nاین پیام حمایتی ۱۰ ثانیه‌ای را ببین تا شلغم برگردد.", 17, UIKit.COL_TEXT)
        s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        s.custom_minimum_size = Vector2(480, 0)
        v.add_child(s)
        _revive_bar = UIKit.bar(14, Color(0.5, 0.95, 0.6))
        _revive_bar.max_value = 1.0
        _revive_bar.custom_minimum_size = Vector2(440, 14)
        v.add_child(_revive_bar)
        _revive_countdown = UIKit.label("۱۰", 30, Color(0.5, 0.95, 0.6), true)
        _revive_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(_revive_countdown)
        var cancel := UIKit.button("لغو", 18, Color(0.7, 0.75, 0.85))
        cancel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        cancel.pressed.connect(func():
                _revive_running = false
                # لغو تبلیغ → برگشت به پنجرهٔ مرگ — نه صفحهٔ خالیِ گیرکرده
                _end_panel("باغچه سقوط کرد...", UIKit.COL_RED, _over_reason, false))
        v.add_child(cancel)
        set_process(true)

# ─────────────── گزینه‌های احیا + مارکت‌پلیس + درخواست امتیاز ───────────────
var _rate_prompt_shown := false
var _market_offer_label: Label = null
var _market_shine: ColorRect = null
var _market_t := 0.0
var _market_offer_idx := 0
var _market_return := ""
const MARKET_OFFER_PERIOD := 20.0
const MARKET_OFFERS := [
        "صندوق سکه — بهترین ارزش برای فروشگاه و احیا",
        "سلاح ویژه: توپ هندوانه — شروع قدرتمند هر ران",
        "حذف تبلیغات — احیای رایگان و بی‌درنگ برای همیشه",
        "کیسهٔ سکه — شروع عالی، سبک و سریع",
]

# مسیر احیا بر اساس وضعیت اینترنت و خریدها:
#  خریدار «حذف تبلیغات» → احیای رایگان | آنلاین → پیام حمایتی | آفلاین → احیا با سکه
func _revive_kind() -> String:
        if Game.ads_removed():
                return "free"
        if Net.force_online:
                return "ad"
        if Net.force_offline:
                return "coins"
        if Net.checked:
                return "ad" if Net.cached_online else "coins"
        return "coins"   # پیش‌فرض امن وقتی هنوز چک نشده

func _add_revive_options(v: VBoxContainer) -> void:
        var kind := _revive_kind()
        match kind:
                "free":
                        var free_btn := UIKit.button("احیای ویژهٔ خریدار — رایگان و بی‌درنگ", 20, Color(1.0, 0.84, 0.4))
                        free_btn.custom_minimum_size = Vector2(400, 54)
                        free_btn.pressed.connect(func():
                                Sfx.play("evolve", -4.0)
                                _do_revive())
                        v.add_child(free_btn)
                "ad":
                        var revive_btn := UIKit.button("ادامه با تماشای تبلیغ (۱۰ ثانیه)", 20, Color(0.5, 0.95, 0.6))
                        revive_btn.custom_minimum_size = Vector2(360, 54)
                        revive_btn.pressed.connect(_show_revive_ad)
                        v.add_child(revive_btn)
                "coins":
                        var can_pay: bool = Game.coins() >= Market.REVIVE_COIN_COST
                        var coin_btn := UIKit.button("ادامه با %s سکه (موجودی: %s)" % [
                                Game.fa_num(Market.REVIVE_COIN_COST), Game.fa_num(Game.coins())], 20,
                                Color(0.5, 0.95, 0.6) if can_pay else Color(0.7, 0.75, 0.85))
                        coin_btn.custom_minimum_size = Vector2(420, 54)
                        coin_btn.disabled = not can_pay
                        coin_btn.pressed.connect(_revive_with_coins)
                        v.add_child(coin_btn)
                        var market_btn := UIKit.button("خرید سکه از مارکت‌پلیس", 18, UIKit.COL_GOLD, "res://assets/images/pickup_material.png")
                        market_btn.custom_minimum_size = Vector2(420, 48)
                        market_btn.pressed.connect(func(): _show_market("death"))
                        v.add_child(market_btn)
        # سیو ران موجود است → ادامه از سیو؛ وگرنه فقط «دوباره تلاش کن» (از اول)
        if Game.has_run_save():
                var info := Game.run_save_info()
                var save_btn := UIKit.button("ادامه از سیو — موج " + Game.fa_num(int(info.get("wave", 1))), 20, UIKit.COL_GOLD)
                save_btn.custom_minimum_size = Vector2(420, 52)
                save_btn.pressed.connect(_continue_game)
                v.add_child(save_btn)

func _revive_with_coins() -> void:
        if Game.spend_coins(Market.REVIVE_COIN_COST):
                Game.save_meta(false)
                Sfx.play("buy", -2.0)
                _do_revive()

# ─────────────── مارکت‌پلیس — تم شیشه‌ای + پیشنهاد ویژهٔ ۲۰ ثانیه‌ای ───────────────
func _show_market(return_to := "") -> void:
        Sfx.play("click", -4.0)
        _market_return = return_to
        _market_t = 0.0
        var root := _make_overlay(21, false)
        var dim := ColorRect.new()
        dim.color = Color(0.02, 0.05, 0.09, 0.86)
        dim.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(dim)
        var center := CenterContainer.new()
        center.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.add_child(center)
        var panel := UIKit.glass_panel(Color(0.10, 0.14, 0.21, 0.93), UIKit.COL_GOLD, 22, 3)
        center.add_child(panel)
        var v := UIKit.vbox(12)
        panel.add_child(v)
        v.custom_minimum_size = Vector2(620, 0)

        var t := UIKit.title_label("مارکت‌پلیس شلغم", 44)
        t.add_theme_color_override("font_color", UIKit.COL_GOLD)
        t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(t)

        var bal := UIKit.label("موجودی سکه: %s" % Game.fa_num(Game.coins()), 20, Color(1.0, 0.9, 0.55), true)
        bal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(bal)

        _market_offer_label = UIKit.label("پیشنهاد ویژهٔ ۲۰ ثانیه‌ای: " + MARKET_OFFERS[_market_offer_idx], 16, Color(0.55, 0.9, 1.0), true)
        _market_offer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(_market_offer_label)

        # ردیف محصولات — کارت شیشه‌ای با آیکون، توضیح و دکمهٔ دریافت
        for pid in Market.PRODUCTS:
                var pdef: Dictionary = Market.PRODUCTS[pid]
                var row := UIKit.panel_box(Color(0.14, 0.18, 0.26, 0.85), pdef["accent"], 14, 2)
                var rh := HBoxContainer.new()
                rh.add_theme_constant_override("separation", 14)
                row.add_child(rh)
                var ic := TextureRect.new()
                ic.texture = load(pdef["icon"])
                ic.custom_minimum_size = Vector2(56, 56)
                ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
                ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
                rh.add_child(ic)
                var info := VBoxContainer.new()
                info.add_theme_constant_override("separation", 2)
                info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
                rh.add_child(info)
                var nm := UIKit.label(str(pdef["name"]), 19, pdef["accent"], true)
                info.add_child(nm)
                var ds := UIKit.label(str(pdef["desc"]), 14, Color(0.8, 0.83, 0.88))
                info.add_child(ds)
                if Market.owned(pid):
                        var ok := UIKit.label("دارد — فعال", 16, Color(0.5, 0.95, 0.6), true)
                        ok.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
                        rh.add_child(ok)
                else:
                        var buy := UIKit.button("دریافت", 17, pdef["accent"])
                        buy.custom_minimum_size = Vector2(110, 46)
                        buy.pressed.connect(func():
                                if Market.request_purchase(pid):
                                        Sfx.play("buy", -2.0)
                                        _show_market(_market_return)   # بازسازی پنل برای به‌روزرسانی موجودی/وضعیت
                                else:
                                        Sfx.play("hurt", -6.0))
                        rh.add_child(buy)
                v.add_child(row)

        var note := UIKit.label("دریافت فوری در این نسخه فعال است؛ پرداخت امن مایکت/کافه‌بازار در به‌روزرسانی بعدی متصل می‌شود.", 13, Color(0.65, 0.68, 0.75))
        note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        note.custom_minimum_size = Vector2(560, 0)
        v.add_child(note)

        var close_btn := UIKit.button("بازگشت", 19, UIKit.COL_ACCENT)
        close_btn.custom_minimum_size = Vector2(220, 48)
        close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
        close_btn.pressed.connect(_close_market)
        v.add_child(close_btn)

        # درخشش شیشه‌ای — نوار نور که روی مارکت می‌گذرد (با هر پیشنهاد ویژه)
        var shine := ColorRect.new()
        shine.color = Color(1, 1, 1, 0.06)
        shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
        shine.size = Vector2(200, 1500)
        shine.rotation_degrees = 18.0
        shine.position = Vector2(-320, -120)
        root.add_child(shine)
        _market_shine = shine
        _sweep_market_shine()

func _sweep_market_shine() -> void:
        if _market_shine == null or not is_instance_valid(_market_shine):
                return
        _market_shine.position.x = -320.0
        var tw := _market_shine.create_tween()
        tw.tween_property(_market_shine, "position:x", 1600.0, 1.5) \
                .set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func _close_market() -> void:
        _clear_overlay()
        _market_offer_label = null
        _market_shine = null
        if _market_return == "death":
                _end_panel("باغچه سقوط کرد...", UIKit.COL_RED, _over_reason, false)
        _market_return = ""

# ─────────────── درخواست امتیاز — از موج ۱۰ (غیرمزاحم برای مبارزه) ───────────────
func _show_rate_prompt() -> void:
        if Game.is_rated():
                return
        Sfx.play("ready", -4.0)
        var root := _make_overlay(24, false)
        root.mouse_filter = Control.MOUSE_FILTER_IGNORE
        var top := VBoxContainer.new()
        top.set_anchors_preset(Control.PRESET_CENTER_TOP)
        top.anchor_left = 0.5
        top.anchor_right = 0.5
        top.offset_left = -320
        top.offset_right = 320
        top.offset_top = 54
        root.add_child(top)
        var panel := UIKit.glass_panel(Color(0.12, 0.15, 0.22, 0.95), UIKit.COL_GOLD, 20, 3)
        top.add_child(panel)
        var v := UIKit.vbox(10)
        v.alignment = BoxContainer.ALIGNMENT_CENTER
        panel.add_child(v)
        var t := UIKit.title_label("شلغم دوست دارد بداند!", 30)
        t.add_theme_color_override("font_color", UIKit.COL_GOLD)
        t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        v.add_child(t)
        var stars := HBoxContainer.new()
        stars.alignment = BoxContainer.ALIGNMENT_CENTER
        stars.add_theme_constant_override("separation", 6)
        for i in 5:
                var st := TextureRect.new()
                st.texture = load("res://assets/images/fx_star.png")
                st.custom_minimum_size = Vector2(34, 34)
                st.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
                st.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
                st.modulate = Color(1.0, 0.85, 0.35)
                stars.add_child(st)
        v.add_child(stars)
        var s := UIKit.label("تا موج ۱۰ آمدی — اگر از بازی لذت می‌بری، به ما امتیاز بده!\nدر ازای امتیاز، آپشن ویژهٔ «ردپای طلایی» در تنظیمات باز می‌شود.", 16, UIKit.COL_TEXT)
        s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        v.add_child(s)
        var hb := HBoxContainer.new()
        hb.alignment = BoxContainer.ALIGNMENT_CENTER
        hb.add_theme_constant_override("separation", 12)
        v.add_child(hb)
        var rate_btn := UIKit.button("امتیاز می‌دهم!", 19, UIKit.COL_GOLD, "res://assets/images/fx_star.png")
        rate_btn.custom_minimum_size = Vector2(200, 48)
        rate_btn.pressed.connect(func():
                Game.meta["rated"] = true
                Game.save_meta(false)
                Sfx.play("evolve", -2.0)
                _clear_overlay()
                Market.open_store_listing()
                _show_text_panel("ممنون از شما!", "آپشن ویژهٔ «ردپای طلایی» باز شد!\nاز منوی تنظیمات فعالش کن — ردپای دَش و دویدن طلایی می‌شود."))
        hb.add_child(rate_btn)
        var later := UIKit.button("بعداً", 19, Color(0.7, 0.75, 0.85))
        later.custom_minimum_size = Vector2(120, 48)
        later.pressed.connect(func(): _clear_overlay())
        hb.add_child(later)

func _process(delta: float) -> void:
        # پیشنهاد ویژهٔ ۲۰ ثانیه‌ای مارکت + درخشش شیشه‌ای روی پنل
        if _market_offer_label != null and is_instance_valid(_market_offer_label):
                _market_t += delta
                if _market_t >= MARKET_OFFER_PERIOD:
                        _market_t = 0.0
                        _market_offer_idx = (_market_offer_idx + 1) % MARKET_OFFERS.size()
                        _market_offer_label.text = "پیشنهاد ویژهٔ ۲۰ ثانیه‌ای: " + MARKET_OFFERS[_market_offer_idx]
                        Sfx.play("ready", -9.0)
                        _sweep_market_shine()
        # شمارش معکوس تبلیغ احیا
        if _revive_running:
                _revive_t -= delta
                if _revive_bar != null and is_instance_valid(_revive_bar):
                        _revive_bar.value = clampf(1.0 - _revive_t / REVIVE_AD_SECONDS, 0.0, 1.0)
                if _revive_countdown != null and is_instance_valid(_revive_countdown):
                        _revive_countdown.text = Game.fa_num(int(ceil(maxf(0.0, _revive_t))))
                if _revive_t <= 0.0:
                        _revive_running = false
                        _do_revive()
        # به‌روزرسانی HUD در فریم
        if hud == null or not is_instance_valid(hud):
                return
        if Game.state == "playing":
                hud.set_time(Game.wave_time_left)
                if arena != null and is_instance_valid(arena) and arena.boss_ref != null and is_instance_valid(arena.boss_ref) and arena.boss_ref.alive:
                        hud.show_boss(true, arena.boss_ref.hp / arena.boss_ref.max_hp, arena.boss_ref._boss_name)
                else:
                        hud.show_boss(false)

func _do_revive() -> void:
        # تبلیغ تمام شد → شلغم برمی‌گردد!
        Game.revive_used = true
        _clear_overlay()
        get_tree().paused = false
        if arena == null or not is_instance_valid(arena) or arena.player == null or not is_instance_valid(arena.player):
                _start_game()
                return
        var pl = arena.player
        pl.dead = false
        pl.invuln = 2.5
        pl.velocity = Vector2.ZERO
        pl.sprite.modulate = Color.WHITE
        pl.sprite.self_modulate = Color.WHITE
        pl.sprite.rotation = 0.0
        pl.sprite.scale = Vector2(0.45, 0.45)
        pl.sprite.position = Vector2(0, -6)
        if is_instance_valid(pl.shadow):
                pl.shadow.modulate.a = 1.0
        var mx: float = Game.stat("max_hp")
        Game.hp = mx * 0.5
        Game.shield = Game.stat("max_shield")
        Game.hp_changed.emit(Game.hp, mx)
        Game.shield_changed.emit(Game.shield, Game.stat("max_shield"))
        # پاک کردن اطراف شلغم — فرصت نفس‌گیری
        for e in get_tree().get_nodes_in_group("enemies"):
                if is_instance_valid(e) and e.alive and not e.is_boss:
                        if e.global_position.distance_to(pl.global_position) < 420.0:
                                e.take_damage(999999.0)
        FX.shockwave(arena.fx_layer, pl.global_position, 460.0, Color(0.5, 1.0, 0.6, 0.85), 0.6)
        FX.confetti(arena.fx_layer, pl.global_position, 30)
        Sfx.play("evolve", 0.0)
        Music.play_music("boss" if arena.is_boss_wave else "battle")
        Game.state = "playing"
        arena.wave_running = true
        if hud != null and is_instance_valid(hud):
                hud.show_banner("شلغم برگشت!")
        if TouchControls.enabled and touch_controls == null:
                _setup_touch_controls()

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
        _over_reason = reason   # برای برگشت از «لغو» تبلیغ احیا
        Game.save_meta()   # ذخیره بهترین رکورد
        # سیو ران پاک نمی‌شود — اگر بازیکن احیا نخرد، «ادامه از سیو» ممکن است
        # (اگر سیو نداشته باشد، پنل فقط «از اول» می‌دهد — درخواست کاربر)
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
                _pause_game()
        elif Game.state == "paused":
                _resume()

func _pause_game() -> void:
        Game.state = "paused"
        get_tree().paused = true
        _show_pause_menu()

func _setup_touch_controls() -> void:
        # جوی‌استیک دوقلو لمسی — فقط روی دستگاه‌های لمسی
        TouchControls.enabled = _has_touch() or OS.get_cmdline_user_args().has("--touchsim")
        if not TouchControls.enabled:
                return
        touch_controls = TouchControlsScript.new()
        touch_controls.add_to_group("touch_controls")
        touch_controls.pause_requested.connect(func():
                if Game.state == "playing":
                        Sfx.play("click", -6.0)
                        _pause_game())
        # دکمهٔ راست — فقط حرکت سریع (دَش) با شارژ ۳۰ ثانیه‌ای
        touch_controls.dash_requested.connect(func():
                if arena != null and is_instance_valid(arena) and arena.player != null and is_instance_valid(arena.player):
                        arena.player.dash())
        add_child(touch_controls)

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

# ─────────────── تست انتخاب کاراکتر (هدلس) ───────────────
func _testchars() -> void:
        print("[TESTCHARS] begin")
        await get_tree().create_timer(0.4).timeout
        var all_ok := true
        for cid in Game.CHARS:
                _clear_gameplay()
                Game.clear_run_save()
                Game.char_id = cid
                Game.new_run()
                Options.apply_difficulty()
                _build_run_scene()
                arena.start_wave(1)
                await get_tree().create_timer(1.2).timeout
                var p = arena.player
                var sprite_ok: bool = p != null and is_instance_valid(p) and p.sprite != null and p.sprite.texture != null
                var want_n: int = Game.CHARS[cid]["start"].size()
                var weapons_ok: bool = Game.weapons.size() == want_n and p.hands.get_child_count() == Game.weapons.size()
                var sprite_name := ""
                if sprite_ok:
                        sprite_name = p.sprite.texture.resource_path.get_file()
                # تست رزم
                var kills0 := Game.kills
                for i in 3:
                        arena.spawn_enemy("worm", arena.player.global_position + Vector2(90.0 + i * 14.0, 0))
                await get_tree().create_timer(2.0).timeout
                var combat_ok := Game.kills > kills0
                # تست قابلیت ویژه
                var ability_used := true
                if not p.dead and p.ability_cd <= 0.0:
                        p._use_ability()
                        ability_used = p.ability_cd > 0.0
                var ok := sprite_ok and weapons_ok and combat_ok and ability_used
                all_ok = all_ok and ok
                print("[TESTCHARS] ", cid, " -> sprite=", sprite_ok, "(", sprite_name, ") weapons=", weapons_ok, "(", Game.weapons.size(), "/", want_n, ") combat=", combat_ok, " ability=", ability_used, " => ", "PASS" if ok else "FAIL")
                _clear_gameplay()
        # پاک‌سازی سیو تست
        Game.clear_run_save()
        Game.char_id = "turnip"
        Game.new_run()
        print("[TESTCHARS] ", "TESTCHARS_OK" if all_ok else "TESTCHARS_FAIL")
        get_tree().quit(0 if all_ok else 1)

# ─────────────── تست سیو/ادامه (هدلس) ───────────────
func _testsave() -> void:
        print("[TESTSAVE] begin")
        await get_tree().create_timer(0.4).timeout
        var ok := true
        # ۱) شروع ران با شلغم، رفتن به موج ۷ و وضعیت متمایز
        _clear_gameplay()
        Game.clear_run_save()
        Game.char_id = "turnip"
        Game.new_run()
        Options.apply_difficulty()
        _build_run_scene()
        arena.start_wave(7)
        await get_tree().create_timer(0.8).timeout
        var mats_expected := Game.materials + 123
        Game.add_materials(123)
        Game.weapons.append({"id": "garlic_bomb", "level": 3})
        arena.player.build_weapons()
        Game.add_xp(25)   # برای داشتن pending_levels احتمالی
        # ۲) مکث و سیو — همان مسیری که کاربر طی می‌کند
        Game.state = "paused"
        Game.save_run()
        var saved := Game.has_run_save()
        ok = ok and saved
        var info := Game.run_save_info()
        print("[TESTSAVE] saved=", saved, " info=", info)
        # ۳) شبیه‌سازی خروج کامل و اجرای دوباره: ران تازه + لود سیو
        _clear_gameplay()
        Game.new_run()
        var loaded := Game.load_run()
        ok = ok and loaded
        var wave_ok := Game.wave == 7
        var char_ok := Game.char_id == "turnip"
        var mats_ok := Game.materials == mats_expected
        var w_ok := false
        for w in Game.weapons:
                if str(w["id"]) == "garlic_bomb" and int(w["level"]) == 3:
                        w_ok = true
        ok = ok and wave_ok and char_ok and mats_ok and w_ok
        print("[TESTSAVE] loaded=", loaded, " wave=", Game.wave, " char=", Game.char_id, " mats=", Game.materials, " weapon_garlic=", w_ok)
        # ۴) ادامهٔ واقعی از سیو — دقیقاً مسیر دکمهٔ «ادامه»
        _build_run_scene()
        arena.start_wave(Game.wave)
        await get_tree().create_timer(1.0).timeout
        var playing_ok: bool = Game.state == "playing" and arena.wave_running and Game.wave == 7
        ok = ok and playing_ok
        print("[TESTSAVE] resumed_playing=", playing_ok, " state=", Game.state, " wave_running=", arena.wave_running)
        # پاک‌سازی
        _clear_gameplay()
        Game.clear_run_save()
        Game.char_id = "turnip"
        Game.new_run()
        print("[TESTSAVE] ", "TESTSAVE_OK" if ok else "TESTSAVE_FAIL")
        get_tree().quit(0 if ok else 1)

# ─────────────── تست سلامت همهٔ دارایی‌ها (هدلس) ───────────────
func _testassets() -> void:
        var missing: Array = []
        for wid in Game.WEAPONS:
                var w: Dictionary = Game.WEAPONS[wid]
                if w.has("sprite") and not ResourceLoader.exists(str(w["sprite"])):
                        missing.append("weapon:" + wid + ":" + str(w["sprite"]))
                if w.has("bullet_sprite") and not ResourceLoader.exists(str(w["bullet_sprite"])):
                        missing.append("bullet:" + wid + ":" + str(w["bullet_sprite"]))
                if w.has("sound") and not Sfx.SOUNDS.has(str(w["sound"])):
                        missing.append("weapon-sound:" + wid + ":" + str(w["sound"]))
        for eid in Game.ENEMIES:
                var e: Dictionary = Game.ENEMIES[eid]
                if e.has("sprite") and not ResourceLoader.exists(str(e["sprite"])):
                        missing.append("enemy:" + eid + ":" + str(e["sprite"]))
        for cid in Game.CHARS:
                if not ResourceLoader.exists(str(Game.CHARS[cid]["sprite"])):
                        missing.append("char:" + cid + ":" + str(Game.CHARS[cid]["sprite"]))
        for k in Sfx.SOUNDS:
                if Sfx.SOUNDS[k] == null:
                        missing.append("sfx-null:" + k)
        for m in ["menu", "battle", "boss", "victory", "gameover"]:
                if not Music.TRACKS.has(m) or Music.TRACKS[m] == null:
                        missing.append("music:" + m)
        if missing.size() == 0:
                print("[TESTASSETS] TESTASSETS_OK — all sprites, sounds and music resolve")
                get_tree().quit(0)
        else:
                for m in missing:
                        print("[TESTASSETS] MISSING ", m)
                print("[TESTASSETS] TESTASSETS_FAIL — ", missing.size(), " missing")
                get_tree().quit(1)

# ─────────────── گرفتن اسکرین‌شات برای بازبینی بصری (نیاز به نمایشگر) ───────────────
func _shots() -> void:
        var dir := "/tmp/render_shots"
        DirAccess.make_dir_recursive_absolute(dir)
        await get_tree().create_timer(0.6).timeout
        await _snap(dir + "/01_menu.png")
        _start_game()
        await get_tree().create_timer(1.2).timeout
        # نمایش اسلحه‌های بازطراحی‌شده در میدان
        Game.weapons = [
                {"id": "tomato_shotgun", "level": 2},
                {"id": "potato_catapult", "level": 2},
                {"id": "grape_boomerang", "level": 2},
                {"id": "pomegranate_blaster", "level": 2},
        ]
        arena.player.build_weapons()
        for i in 6:
                arena.spawn_enemy("worm", arena.player.global_position + Vector2(180.0 + i * 40.0, randf_range(-120, 120)))
        await get_tree().create_timer(1.0).timeout
        # نمایش استیک فعال برای اسکرین‌شات (نسخهٔ ۳ — فقط جوی‌استیک چپ)
        if touch_controls != null and is_instance_valid(touch_controls):
                touch_controls.knob_left = Vector2(58, -42)
                touch_controls._left_active = true
                TouchControls.move_vec = Vector2(0.5, -0.35).normalized() * 0.6
                await get_tree().create_timer(0.5).timeout
        await _snap(dir + "/03_game.png")
        _pause_game()
        await get_tree().create_timer(0.5).timeout
        await _snap(dir + "/04_pause.png")
        _resume()
        await get_tree().create_timer(0.3).timeout
        Game.add_materials(300)
        arena.force_wave_end()
        for i in 10:
                await get_tree().create_timer(0.4).timeout
                if not level_up_panel.visible:
                        break
                level_up_panel.pick_first()
        await get_tree().create_timer(0.6).timeout
        await _snap(dir + "/05_shop.png")
        get_tree().quit(0)

func _snap(path: String) -> void:
        await RenderingServer.frame_post_draw
        var img := get_viewport().get_texture().get_image()
        img.save_png(path)
        print("[SHOTS] saved ", path)
