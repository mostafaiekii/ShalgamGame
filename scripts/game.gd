extends Node
# ─────────────────────────────────────────────────────────────
#  اتولود Game — دیتابیس بازی + وضعیت اجرا + سیستم کامبو + شیلد + سیو
#  مدل مرکزی؛ بقیه نودها فقط نمایش‌دهنده‌اند
# ─────────────────────────────────────────────────────────────

signal hp_changed(hp: float, max_hp: float)
signal shield_changed(shield: float, max_shield: float)
signal xp_changed(xp: int, need: int, level: int)
signal mats_changed(mats: int)
signal leveled_up(pending: int)
signal wave_changed(wave: int)
signal player_hurt(dmg: int)
signal player_healed(amount: int)
signal combo_changed(combo: int, ratio: float)
signal combo_reward(milestone: int)
signal score_changed(score: int)

enum { K_COMMON, K_MELEE, K_RANGED } # نوع اسلحه: سرد/گرم

const MAX_WAVE := 100
const MAX_WEAPONS := 7
const COMBO_WINDOW := 3.0   # ثانیه برای ادامهٔ کامبو
const BOSS_INTERVAL := 10   # هر ۱۰ موج یک باس
const SAVE_PATH := "user://shalgam_save.json"
const RUN_SAVE_PATH := "user://shalgam_run.json"

const STAT_FA := {
        "max_hp": "جان بیشینه", "regen": "بازسازی", "damage_pct": "آسیب",
        "attack_speed_pct": "سرعت حمله", "speed_pct": "سرعت حرکت", "armor": "زره",
        "dodge": "شانس فرار", "luck": "شانس", "harvesting": "برداشت", "range_flat": "برد",
        "max_shield": "شیلد بیشینه", "shield_regen": "بازسازی شیلد",
}

# ---------------- اسلحه‌ها (۲۲ سلاح با ۶ رفتار متمایز) ----------------
# tint: رنگ پوششی روی اسپرایت (برای تنوع بصری بدون اسپرایت جدید)
const WEAPONS := {
        # --- سلاح‌های اصلی (۱۰) ---
        "pepper_pistol": {
                "name": "فلفل‌پاش", "desc": "گلوله‌های فلفلی که ۳۵٪ مواقع دشمن را می‌سوزانند. سلاح شروع.",
                "mode": "straight", "dmg": 6.0, "cd": 0.72, "range_px": 440.0, "price": 12,
                "sprite": "res://assets/images/w_pepper.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_pepper.png",
                "bullet_speed": 660.0, "sound": "shoot_pepper",
                "status": {"burn": {"dur": 1.5, "dps": 2.0}}, "status_chance": 0.35,
                "trail_color": Color(1.0, 0.55, 0.35),
        },
        "carrot_bow": {
                "name": "کمان هویج", "desc": "تیر هویجی که از ۳ دشمن عبور می‌کند؛ برد بلند.",
                "mode": "straight", "dmg": 10.0, "cd": 1.05, "range_px": 560.0, "price": 20,
                "sprite": "res://assets/images/w_bow.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_arrow.png",
                "bullet_speed": 820.0, "sound": "arrow", "pierce": 2, "knockback": 90.0,
                "trail_color": Color(1.0, 0.72, 0.3),
        },
        "corn_smg": {
                "name": "مسلسل ذرت", "desc": "رگبار دانه‌های داغ ذرت؛ نرخ شلیک جنون‌آمیز.",
                "mode": "straight", "dmg": 2.5, "cd": 0.13, "range_px": 380.0, "price": 22,
                "sprite": "res://assets/images/w_corn.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_kernel.png",
                "bullet_speed": 740.0, "sound": "shoot_corn", "spread": 0.14,
                "trail_color": Color(1.0, 0.88, 0.4),
        },
        "eggplant_sword": {
                "name": "شمشیر بادمجان", "desc": "برش عریض ۱۶۵° با کوبش سنگین؛ برای دسته‌های دشمن.",
                "mode": "arc", "dmg": 15.0, "cd": 0.95, "range_px": 135.0, "price": 26,
                "sprite": "res://assets/images/w_eggplant.png", "tint": Color.WHITE,
                "arc_deg": 165.0, "knockback": 220.0, "sound": "sword",
                "slash_color": Color(0.75, 0.5, 0.95, 0.35),
        },
        "kebab_skewer": {
                "name": "سیخ کباب", "desc": "ساقِ بلند که همهٔ دشمن‌های پشت‌سرهم را سیخ می‌کند.",
                "mode": "thrust", "dmg": 18.0, "cd": 1.25, "range_px": 210.0, "price": 24,
                "sprite": "res://assets/images/w_kebab.png", "tint": Color.WHITE,
                "thrust_width": 46.0, "knockback": 80.0, "sound": "thrust",
        },
        "garlic_bomb": {
                "name": "نارنجک سیر", "desc": "انفجار سیر در محدوده + گیج‌کردن ۰.۷ ثانیه‌ای دشمن‌ها.",
                "mode": "lob", "dmg": 12.0, "cd": 1.7, "range_px": 380.0, "price": 28,
                "sprite": "res://assets/images/w_garlic.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_garlic.png",
                "bullet_speed": 420.0, "sound": "throw", "aoe": 115.0,
                "status": {"stun": {"dur": 0.7}}, "status_chance": 1.0,
                "explode_color": Color(0.95, 0.93, 0.8),
        },
        "melon_cannon": {
                "name": "توپ هندوانه", "desc": "گوی هندوانه با انفجار سنگین و پرتابِ دشمن‌ها به هوا.",
                "mode": "lob", "dmg": 26.0, "cd": 2.3, "range_px": 430.0, "price": 36,
                "sprite": "res://assets/images/w_melon.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_melon.png",
                "bullet_speed": 380.0, "sound": "throw", "aoe": 155.0, "knockback": 340.0,
                "explode_color": Color(1.0, 0.45, 0.3), "shake": 16.0,
        },
        "onion_launcher": {
                "name": "پیاز اشک‌آور", "desc": "خمپارهٔ پیاز؛ ابر اشک می‌سازد که کند و می‌سوزاند.",
                "mode": "lob", "dmg": 7.0, "cd": 2.0, "range_px": 400.0, "price": 30,
                "sprite": "res://assets/images/w_onion.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_onion.png",
                "bullet_speed": 400.0, "sound": "throw", "aoe": 105.0,
                "cloud": {"dps": 3.0, "dur": 3.0, "slow": 0.6},
                "explode_color": Color(0.7, 0.5, 0.95),
        },
        "pepper_flame": {
                "name": "شعله‌پاش فلفلی", "desc": "جت پیوستهٔ شعلهٔ فلفلی؛ از نزدیک خطرناک‌ترین.",
                "mode": "flame", "dmg": 1.7, "cd": 0.07, "range_px": 250.0, "price": 32,
                "sprite": "res://assets/images/w_flame.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_flame.png",
                "bullet_speed": 520.0, "sound": "flame", "flame_cone": 0.2,
                "status": {"burn": {"dur": 2.0, "dps": 2.5}}, "status_chance": 0.5,
        },
        "chickpea_boomerang": {
                "name": "بومرنگ نخود", "desc": "رفت و برمی‌گردد؛ در هر دو مسیر همه را می‌کوبد.",
                "mode": "boomerang", "dmg": 8.0, "cd": 1.6, "range_px": 340.0, "price": 24,
                "sprite": "res://assets/images/w_boomerang.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_boomerang.png",
                "bullet_speed": 560.0, "sound": "boomerang",
                "trail_color": Color(0.9, 0.8, 0.55),
        },
        # --- سلاح‌های جدید با اسپرایت تولیدشده (۵) ---
        "tomato_shotgun": {
                "name": "شاتگان گوجه", "desc": "رگبار ۵ گوجه پراکنده؛ نزدیک‌تر = آسیب بیشتر.",
                "mode": "straight", "dmg": 4.0, "cd": 0.85, "range_px": 320.0, "price": 30,
                "sprite": "res://assets/images/w_tomato.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_tomato.png",
                "bullet_speed": 600.0, "sound": "shotgun", "pellets": 5, "spread": 0.28,
                "knockback": 120.0, "trail_color": Color(1.0, 0.35, 0.25),
        },
        "potato_catapult": {
                "name": "منجنیق سیب‌زمینی", "desc": "پرتاب سنگین سیب‌زمینی با انفجار بزرگ و لرزش.",
                "mode": "lob", "dmg": 32.0, "cd": 2.8, "range_px": 460.0, "price": 40,
                "sprite": "res://assets/images/w_potato.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_potato.png",
                "bullet_speed": 360.0, "sound": "throw", "aoe": 180.0, "knockback": 380.0,
                "explode_color": Color(0.85, 0.65, 0.4), "shake": 20.0,
        },
        "cucumber_rapid": {
                "name": "خیارپاش برقی", "desc": "نرخ شلیک دیوانه‌وار؛ هر دانه خیار کوچک اما تند.",
                "mode": "straight", "dmg": 1.8, "cd": 0.08, "range_px": 360.0, "price": 34,
                "sprite": "res://assets/images/w_cucumber.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_cucumber.png",
                "bullet_speed": 800.0, "sound": "shoot_corn", "spread": 0.10,
                "trail_color": Color(0.5, 0.95, 0.4),
        },
        "pomegranate_blaster": {
                "name": "انارشاتگان", "desc": "گلوله‌های انار که از ۴ دشمن عبور می‌کنند و می‌سوزانند.",
                "mode": "straight", "dmg": 14.0, "cd": 1.3, "range_px": 520.0, "price": 38,
                "sprite": "res://assets/images/w_pomegranate.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_pomegranate.png",
                "bullet_speed": 700.0, "sound": "arrow", "pierce": 4, "knockback": 60.0,
                "status": {"burn": {"dur": 2.0, "dps": 3.0}}, "status_chance": 0.5,
                "trail_color": Color(1.0, 0.3, 0.4),
        },
        "grape_boomerang": {
                "name": "بومرنگ انگور", "desc": "خوشه انگور که رفت‌وبرگشت می‌کند و کندی ایجاد می‌کند.",
                "mode": "boomerang", "dmg": 10.0, "cd": 1.8, "range_px": 380.0, "price": 32,
                "sprite": "res://assets/images/w_grape.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_grape.png",
                "bullet_speed": 520.0, "sound": "boomerang",
                "status": {"slow": {"dur": 1.5, "factor": 0.5}}, "status_chance": 0.6,
                "trail_color": Color(0.7, 0.5, 1.0),
        },
        # --- سلاح‌های واریانت با tint از موجود‌ها (۷) ---
        "pepper_inferno": {
                "name": "فلفل دوزخ", "desc": "نسخهٔ خشمگین فلفل‌پاش؛ سوختگی قوی‌تر و آسیب بیشتر.",
                "mode": "straight", "dmg": 9.0, "cd": 0.65, "range_px": 460.0, "price": 34,
                "sprite": "res://assets/images/w_pepper.png", "tint": Color(1.3, 0.5, 0.3),
                "bullet_sprite": "res://assets/images/b_pepper.png",
                "bullet_speed": 720.0, "sound": "shoot_pepper",
                "status": {"burn": {"dur": 2.5, "dps": 4.0}}, "status_chance": 0.6,
                "trail_color": Color(1.0, 0.35, 0.2),
        },
        "corn_golden": {
                "name": "ذرت طلایی", "desc": "ذرت نایاب با آسیب بالا و دانه‌های درخشان.",
                "mode": "straight", "dmg": 5.0, "cd": 0.11, "range_px": 420.0, "price": 36,
                "sprite": "res://assets/images/w_corn.png", "tint": Color(1.3, 1.1, 0.4),
                "bullet_sprite": "res://assets/images/b_kernel.png",
                "bullet_speed": 820.0, "sound": "shoot_corn", "spread": 0.08,
                "trail_color": Color(1.0, 0.95, 0.3),
        },
        "bow_fire": {
                "name": "کمان آتشین", "desc": "تیرهای شعله‌ور که دشمن را می‌سوزانند و عبور می‌کنند.",
                "mode": "straight", "dmg": 12.0, "cd": 1.2, "range_px": 600.0, "price": 32,
                "sprite": "res://assets/images/w_bow.png", "tint": Color(1.3, 0.6, 0.3),
                "bullet_sprite": "res://assets/images/b_arrow.png",
                "bullet_speed": 880.0, "sound": "arrow", "pierce": 3, "knockback": 70.0,
                "status": {"burn": {"dur": 1.8, "dps": 2.5}}, "status_chance": 0.7,
                "trail_color": Color(1.0, 0.5, 0.2),
        },
        "sword_void": {
                "name": "شمشیر خلأ", "desc": "شمشیر نایاب با کوبش سنگین و برد بزرگ‌تر.",
                "mode": "arc", "dmg": 22.0, "cd": 1.1, "range_px": 160.0, "price": 44,
                "sprite": "res://assets/images/w_eggplant.png", "tint": Color(0.7, 0.5, 1.3),
                "arc_deg": 200.0, "knockback": 300.0, "sound": "sword",
                "slash_color": Color(0.6, 0.4, 1.0, 0.4),
        },
        "skewer_long": {
                "name": "سیخ سلطنتی", "desc": "سیخ بلندتر با آسیب بیشتر و برد بیشتر.",
                "mode": "thrust", "dmg": 24.0, "cd": 1.4, "range_px": 260.0, "price": 38,
                "sprite": "res://assets/images/w_kebab.png", "tint": Color(1.2, 1.0, 0.6),
                "thrust_width": 52.0, "knockback": 100.0, "sound": "thrust",
        },
        "flame_blue": {
                "name": "شعلهٔ یخی", "desc": "جت آبی که دشمن را کند می‌کند به‌جای سوختن.",
                "mode": "flame", "dmg": 1.5, "cd": 0.08, "range_px": 280.0, "price": 36,
                "sprite": "res://assets/images/w_flame.png", "tint": Color(0.5, 0.8, 1.3),
                "bullet_sprite": "res://assets/images/b_flame.png",
                "bullet_speed": 560.0, "sound": "flame", "flame_cone": 0.25,
                "status": {"slow": {"dur": 1.0, "factor": 0.4}}, "status_chance": 0.7,
        },
        "boomerang_double": {
                "name": "بومرنگ دوقلو", "desc": "دو بومرنگ هم‌زمان با آسیب بالا.",
                "mode": "boomerang", "dmg": 12.0, "cd": 1.9, "range_px": 380.0, "price": 40,
                "sprite": "res://assets/images/w_boomerang.png", "tint": Color(0.4, 1.0, 1.2),
                "bullet_sprite": "res://assets/images/b_boomerang.png",
                "bullet_speed": 600.0, "sound": "boomerang", "pellets": 2,
                "trail_color": Color(0.4, 1.0, 1.0),
        },
        # --- سلاح‌های نسل جدید (۴) ---
        "herb_orbit": {
                "name": "سبزی چرخان", "desc": "تیغه‌های سبزی دور شلغم می‌چرخند و هرچه نزدیک‌تر را تکه‌تکه می‌کنند.",
                "mode": "orbit", "dmg": 6.0, "cd": 0.5, "range_px": 150.0, "price": 28,
                "sprite": "res://assets/images/w_orbit.png", "tint": Color.WHITE,
                "orbit_radius": 125.0, "blades": 3, "sound": "whoosh",
        },
        "garlic_chain": {
                "name": "زنجیرهٔ سیر", "desc": "صاعقهٔ سیری که بین چند دشمن نزدیک می‌پرد.",
                "mode": "chain", "dmg": 12.0, "cd": 1.35, "range_px": 400.0, "price": 34,
                "sprite": "res://assets/images/w_chain.png", "tint": Color.WHITE,
                "chain_count": 3, "sound": "zap",
        },
        "saffron_aura": {
                "name": "هالهٔ زعفران", "desc": "حلقهٔ درخشان زعفران؛ دشمن‌های نزدیک را می‌سوزاند و کند می‌کند.",
                "mode": "aura", "dmg": 3.2, "cd": 0.55, "range_px": 175.0, "price": 36,
                "sprite": "res://assets/images/w_aura.png", "tint": Color.WHITE,
                "sound": "aura", "status": {"slow": {"dur": 1.0, "factor": 0.72}}, "status_chance": 1.0,
        },
        "chili_spiral": {
                "name": "فلفل مارپیچ", "desc": "دو جریان گلولهٔ فلفلی در الگوی مارپیچ دوتایی؛ کل میدان را پوشش می‌دهد.",
                "mode": "spiral", "dmg": 7.0, "cd": 0.42, "range_px": 430.0, "price": 30,
                "sprite": "res://assets/images/w_spiral.png", "tint": Color.WHITE,
                "bullet_sprite": "res://assets/images/b_pepper.png",
                "bullet_speed": 640.0, "sound": "spiral",
                "trail_color": Color(1.0, 0.5, 0.35),
        },
}

# ---------------- تکامل سلاح‌ها (سطح ۴ + آیتم لازم) ----------------
const EVOS := {
        "pepper_pistol": {"evo": "pepper_inferno", "item": "saffron"},
        "carrot_bow": {"evo": "bow_fire", "item": "barberry"},
        "corn_smg": {"evo": "corn_golden", "item": "sugar_cube"},
        "eggplant_sword": {"evo": "sword_void", "item": "kashk"},
        "kebab_skewer": {"evo": "skewer_long", "item": "liqvan"},
        "pepper_flame": {"evo": "flame_blue", "item": "watering_can"},
        "chickpea_boomerang": {"evo": "boomerang_double", "item": "gheysi"},
}

# ---------------- کاراکتر بازیکن (فقط شلغم) ----------------
const CHARS := {
        "turnip": {
                "name": "شلغم جنگجو", "title": "قهرمان متعادل باغچه",
                "sprite": "res://assets/images/player.png",
                "desc": "متعادل و سرسخت؛ برای شروع عالی است.",
                "mods": {}, "start": ["pepper_pistol", "carrot_bow", "eggplant_sword"],
                "ability": {"id": "heal", "cd": 40.0, "name": "شلغم‌نوش", "desc": "۳۰٪ جان از دست‌رفته را برمی‌گرداند"},
        },
}

# ---------------- آیتم‌ها (کیف‌های فروشگاه) ----------------
const ITEMS := [
        {"id": "half_boot", "name": "نیم‌چکمهٔ دویدن", "desc": "+۸٪ سرعت حرکت", "price": 14, "rarity": 0, "fx": {"speed_pct": 8}},
        {"id": "glove", "name": "دستکش باغبانی", "desc": "+۱۰٪ سرعت حمله", "price": 16, "rarity": 0, "fx": {"attack_speed_pct": 10}},
        {"id": "straw_hat", "name": "کلاه حصیری", "desc": "+۲ زره", "price": 16, "rarity": 0, "fx": {"armor": 2}},
        {"id": "raisin", "name": "کشمش سبز ملایر", "desc": "+۵ جان بیشینه", "price": 12, "rarity": 0, "fx": {"max_hp": 5}},
        {"id": "watering_can", "name": "آب‌پاش سنتی", "desc": "+۲ بازسازی", "price": 18, "rarity": 0, "fx": {"regen": 2}},
        {"id": "trowel", "name": "بیلچهٔ باغبان", "desc": "+۳ برداشت", "price": 14, "rarity": 0, "fx": {"harvesting": 3}},
        {"id": "scissors", "name": "قیچی هرس", "desc": "+۱۲ برد", "price": 15, "rarity": 0, "fx": {"range_flat": 12}},
        {"id": "sugar_cube", "name": "قند نبات", "desc": "+۸ شانس", "price": 20, "rarity": 0, "fx": {"luck": 8}},
        {"id": "barberry", "name": "زرشک ترش", "desc": "+۱۲٪ آسیب", "price": 22, "rarity": 1, "fx": {"damage_pct": 12}},
        {"id": "bread", "name": "نان بربری سنگک", "desc": "+۹ جان بیشینه", "price": 22, "rarity": 1, "fx": {"max_hp": 9}},
        {"id": "liqvan", "name": "پنیر لیقوان", "desc": "+۳ زره، +۴ جان", "price": 26, "rarity": 1, "fx": {"armor": 3, "max_hp": 4}},
        {"id": "samovar", "name": "چای سماور", "desc": "+۴ بازسازی، −۳٪ سرعت", "price": 24, "rarity": 1, "fx": {"regen": 4, "speed_pct": -3}},
        {"id": "goggles", "name": "عینک بابابزرگ", "desc": "+۱۰٪ آسیب، +۵٪ سرعت حمله", "price": 25, "rarity": 1, "fx": {"damage_pct": 10, "attack_speed_pct": 5}},
        {"id": "ghelab", "name": "گلاب محمدی", "desc": "آغاز هر موج: +۴ جان", "price": 28, "rarity": 1, "fx": {"heal_wave": 4}},
        {"id": "terrarium", "name": "تراریوم مینی", "desc": "+۱۵ شانس", "price": 30, "rarity": 1, "fx": {"luck": 15}},
        {"id": "saffron", "name": "زعفران گران‌بها", "desc": "+۲۲٪ آسیب", "price": 42, "rarity": 2, "fx": {"damage_pct": 22}},
        {"id": "kashk", "name": "کشک خانگی", "desc": "+۱۲ جان، +۲ زره", "price": 34, "rarity": 2, "fx": {"max_hp": 12, "armor": 2}},
        {"id": "gheysi", "name": "انگور قسی", "desc": "+۲۰٪ سرعت حمله، +۵ شانس", "price": 38, "rarity": 2, "fx": {"attack_speed_pct": 20, "luck": 5}},
        {"id": "combo_bracelet", "name": "دستبند زنجیره‌ای", "desc": "کامبو دیرتر محو می‌شود (+۲ث)", "price": 30, "rarity": 1, "fx": {"combo_window": 2}},
        {"id": "lucky_charm", "name": "تعویذ مادربزرگ", "desc": "پاداش کامبو دو برابر", "price": 36, "rarity": 2, "fx": {"combo_bonus_mul": 1.0}},
        {"id": "pistachio", "name": "پسته اکبری", "desc": "+۸ جان، +۵ شانس فرار", "price": 32, "rarity": 1, "fx": {"max_hp": 8, "dodge": 5}},
        # --- آیتم‌های شیلد ---
        {"id": "wood_lid", "name": "دروازه چوبی", "desc": "+۳ شیلد بیشینه", "price": 20, "rarity": 0, "fx": {"max_shield": 3}},
        {"id": "copper_plate", "name": "بشقاب مسی", "desc": "+۸ شیلد، بازسازی ۰.۵/ث", "price": 30, "rarity": 1, "fx": {"max_shield": 8, "shield_regen": 0.5}},
        {"id": "mirror_shield", "name": "آینهٔ جادویی", "desc": "+۱۵ شیلد، بازسازی ۱.۵/ث", "price": 45, "rarity": 2, "fx": {"max_shield": 15, "shield_regen": 1.5}},
        # --- آیتم‌های دستیار (companion) ---
        {"id": "comp_sprout", "name": "جوانهٔ شلغم", "desc": "دستیار کوچک که گلوله شلیک می‌کنه", "price": 30, "rarity": 1, "fx": {}, "companion": "sprout"},
        {"id": "comp_garlic", "name": "سیر کوچک", "desc": "دستیار شعله‌پاش کوتاه‌برد", "price": 35, "rarity": 1, "fx": {}, "companion": "garlic_mini"},
        {"id": "comp_carrot", "name": "هویج‌کوچک", "desc": "دستیار تیرانداز با pierce", "price": 40, "rarity": 2, "fx": {}, "companion": "carrot_mini"},
]

# ---------------- ارتقاهای لول‌آپ ----------------
const UPGRADES := [
        {"name": "وعدهٔ شام", "desc": "+۳ جان بیشینه", "rarity": 0, "fx": {"max_hp": 3}},
        {"name": "قهوهٔ داغ", "desc": "+۶٪ سرعت حمله", "rarity": 0, "fx": {"attack_speed_pct": 6}},
        {"name": "خشم باغچه", "desc": "+۶٪ آسیب", "rarity": 0, "fx": {"damage_pct": 6}},
        {"name": "کفش راحت", "desc": "+۵٪ سرعت حرکت", "rarity": 0, "fx": {"speed_pct": 5}},
        {"name": "پوست ضخیم", "desc": "+۱ زره", "rarity": 0, "fx": {"armor": 1}},
        {"name": "نفس عمیق", "desc": "+۱ بازسازی", "rarity": 0, "fx": {"regen": 1}},
        {"name": "نعل بخت", "desc": "+۴ شانس", "rarity": 0, "fx": {"luck": 4}},
        {"name": "چکی دست", "desc": "+۲ برداشت", "rarity": 0, "fx": {"harvesting": 2}},
        {"name": "بینایی تیز", "desc": "+۸ برد", "rarity": 0, "fx": {"range_flat": 8}},
        {"name": "میان‌وعده", "desc": "+۶ جان بیشینه", "rarity": 1, "fx": {"max_hp": 6}},
        {"name": "قلب شیر", "desc": "+۱۲٪ آسیب", "rarity": 1, "fx": {"damage_pct": 12}},
        {"name": "ضربان تند", "desc": "+۱۲٪ سرعت حمله", "rarity": 1, "fx": {"attack_speed_pct": 12}},
        {"name": "باد پشت", "desc": "+۹٪ سرعت حرکت", "rarity": 1, "fx": {"speed_pct": 9}},
        {"name": "زره پنیری", "desc": "+۲ زره، +۲ جان", "rarity": 1, "fx": {"armor": 2, "max_hp": 2}},
        {"name": "دعای مادربزرگ", "desc": "+۸ شانس، +۲ بازسازی", "rarity": 1, "fx": {"luck": 8, "regen": 2}},
        {"name": "رقص پری", "desc": "+۶ شانس فرار", "rarity": 1, "fx": {"dodge": 6}},
        {"name": "عصارهٔ شلغم طلایی", "desc": "+۱۸٪ آسیب", "rarity": 2, "fx": {"damage_pct": 18}},
        {"name": "خورش قیمه", "desc": "+۱۰ جان بیشینه", "rarity": 2, "fx": {"max_hp": 10}},
        {"name": "سایه‌رون", "desc": "+۱۲ شانس فرار", "rarity": 2, "fx": {"dodge": 12}},
        {"name": "کاسهٔ فلزی", "desc": "+۴ زره", "rarity": 2, "fx": {"armor": 4}},
        {"name": "زنجیرهٔ کُشتن", "desc": "پنجرهٔ کامبو +۱.۵ث", "rarity": 1, "fx": {"combo_window": 1.5}},
        {"name": "خون‌گرمی", "desc": "+۵ شانس فرار، +۳ جان", "rarity": 1, "fx": {"dodge": 5, "max_hp": 3}},
        {"name": "تیغ دوگانه", "desc": "+۱۰٪ آسیب، +۸ برد", "rarity": 1, "fx": {"damage_pct": 10, "range_flat": 8}},
        # --- ارتقاهای شیلد ---
        {"name": "سپر نازک", "desc": "+۲ شیلد بیشینه", "rarity": 0, "fx": {"max_shield": 2}},
        {"name": "بازسازی سپر", "desc": "+۰.۵/ث بازسازی شیلد", "rarity": 1, "fx": {"shield_regen": 0.5}},
        {"name": "قلب فولادی", "desc": "+۱۰ شیلد، +۱ بازسازی شیلد", "rarity": 2, "fx": {"max_shield": 10, "shield_regen": 1.0}},
]

const RARITY_FA := ["معمولی", "کمیاب", "نایاب"]
const RARITY_COLOR := [Color(0.75, 0.78, 0.82), Color(0.45, 0.72, 1.0), Color(0.85, 0.5, 1.0)]

# ---------------- دشمن‌ها (۷ نوع) ----------------
const ENEMIES := {
        "worm": {
                "sprite": "res://assets/images/enemy_worm.png", "tint": Color.WHITE,
                "hp": 10.0, "dmg": 3.0, "speed": 108.0, "radius": 22.0, "sprite_scale": 0.42,
        },
        "mushroom": {
                "sprite": "res://assets/images/enemy_mushroom.png", "tint": Color.WHITE,
                "hp": 26.0, "dmg": 5.0, "speed": 68.0, "radius": 30.0, "sprite_scale": 0.44,
        },
        "carrot": {
                "sprite": "res://assets/images/enemy_carrot.png", "tint": Color.WHITE,
                "hp": 14.0, "dmg": 4.0, "speed": 78.0, "radius": 24.0, "sprite_scale": 0.40,
                "ranged": true, "fire_cd": 2.4, "fire_range": 520.0, "stop_dist": 340.0, "bullet_speed": 340.0,
        },
        "fly": {
                "sprite": "res://assets/images/enemy_fly.png", "tint": Color.WHITE,
                "hp": 7.0, "dmg": 2.0, "speed": 120.0, "radius": 18.0, "sprite_scale": 0.05,
                "erratic": true,   # حرکت زیگزاگ
        },
        "beetle": {
                "sprite": "res://assets/images/enemy_beetle.png", "tint": Color.WHITE,
                "hp": 48.0, "dmg": 7.0, "speed": 46.0, "radius": 34.0, "sprite_scale": 0.07,
        },
        "bean": {
                "sprite": "res://assets/images/enemy_bean.png", "tint": Color.WHITE,
                "hp": 16.0, "dmg": 3.0, "speed": 82.0, "radius": 20.0, "sprite_scale": 0.05,
                "split": true,   # وقتی می‌میره ۲ تا bean کوچک می‌سازه
        },
        "charger": {
                "sprite": "res://assets/images/enemy_carrot.png", "tint": Color(1.3, 0.45, 0.4),
                "hp": 20.0, "dmg": 6.0, "speed": 92.0, "radius": 24.0, "sprite_scale": 0.40,
                "charger": true,   # ویندآپ + شارژ سریع
        },
        "bomber": {
                "sprite": "res://assets/images/enemy_bomber.png", "tint": Color.WHITE,
                "hp": 14.0, "dmg": 9.0, "speed": 118.0, "radius": 19.0, "sprite_scale": 0.05,
                "bomber": true,   # نزدیک بازیکن منفجر می‌شه
        },
        "sniper": {
                "sprite": "res://assets/images/enemy_carrot.png", "tint": Color(0.75, 0.5, 1.2),
                "hp": 15.0, "dmg": 7.0, "speed": 66.0, "radius": 24.0, "sprite_scale": 0.40,
                "sniper": true,   # لیزر نشانه‌گیری + تیر دقیق سریع
        },
        "summoner": {
                "sprite": "res://assets/images/enemy_summoner.png", "tint": Color.WHITE,
                "hp": 36.0, "dmg": 4.0, "speed": 58.0, "radius": 28.0, "sprite_scale": 0.06,
                "summoner": true,   # دوره‌ای دشمن کوچک احضار می‌کنه
        },
        "rat": {
                "sprite": "res://assets/images/enemy_rat.png", "tint": Color.WHITE,
                "hp": 12.0, "dmg": 2.0, "speed": 168.0, "radius": 18.0, "sprite_scale": 0.06,
                "thief": true,   # فیروزه‌ها را می‌دزدد و فرار می‌کند!
        },
        "locust": {
                "sprite": "res://assets/images/enemy_locust.png", "tint": Color.WHITE,
                "hp": 8.0, "dmg": 2.5, "speed": 165.0, "radius": 16.0, "sprite_scale": 0.055,
                "erratic": true, "locust": true,
        },
        "snail": {
                "sprite": "res://assets/images/enemy_snail.png", "tint": Color.WHITE,
                "hp": 40.0, "dmg": 5.0, "speed": 40.0, "radius": 28.0, "sprite_scale": 0.06,
                "armored": true,   # ۴۰٪ آسیب کمتر + مقاوم به کوبش
        },
        "spider": {
                "sprite": "res://assets/images/enemy_spider.png", "tint": Color.WHITE,
                "hp": 20.0, "dmg": 3.0, "speed": 96.0, "radius": 24.0, "sprite_scale": 0.058,
                "weaver": true,   # تار پرتاب می‌کند و بازیکن را کند می‌کند
        },
}

# ---------------- باس‌ها — هر ۱۰ موج یک باس (۱۰ باس) ----------------
# hp باس‌ها در enemy.gd با فرمول بر اساس شمارهٔ موج محاسبه می‌شود
const BOSSES := {
        "boss_pumpkin": {
                "name": "کدوی غول‌پیکر", "sprite": "res://assets/images/enemy_boss.png", "tint": Color.WHITE,
                "dmg": 11.0, "speed": 58.0, "radius": 92.0, "sprite_scale": 0.56, "boss": true,
                "patterns": ["radial", "charge", "summon"], "minion": "worm",
        },
        "boss_melon": {
                "name": "ملون گولم", "sprite": "res://assets/images/boss_melon.png", "tint": Color.WHITE,
                "dmg": 12.0, "speed": 52.0, "radius": 88.0, "sprite_scale": 0.56, "boss": true,
                "patterns": ["slam", "radial", "charge", "summon"], "minion": "snail",
        },
        "boss_bean": {
                "name": "شاه لوبیا", "sprite": "res://assets/images/enemy_bean.png", "tint": Color(1.25, 0.8, 1.1),
                "dmg": 11.0, "speed": 64.0, "radius": 80.0, "sprite_scale": 0.14, "boss": true,
                "patterns": ["summon", "charge", "radial"], "minion": "bean",
        },
        "boss_beetle": {
                "name": "سوسک تیتان", "sprite": "res://assets/images/enemy_beetle.png", "tint": Color(1.3, 0.75, 0.5),
                "dmg": 13.0, "speed": 46.0, "radius": 94.0, "sprite_scale": 0.14, "boss": true,
                "patterns": ["charge", "slam", "radial"], "minion": "beetle",
        },
        "boss_mushroom": {
                "name": "قارچ شمن", "sprite": "res://assets/images/enemy_mushroom.png", "tint": Color(0.85, 0.6, 1.2),
                "dmg": 11.0, "speed": 56.0, "radius": 86.0, "sprite_scale": 0.5, "boss": true,
                "patterns": ["meteor", "summon", "radial"], "minion": "mushroom",
        },
        "boss_onion": {
                "name": "پیاز جادوگر", "sprite": "res://assets/images/boss_onion.png", "tint": Color.WHITE,
                "dmg": 12.0, "speed": 54.0, "radius": 84.0, "sprite_scale": 0.56, "boss": true,
                "patterns": ["laser", "meteor", "teleport"], "minion": "sniper",
        },
        "boss_fly": {
                "name": "ملکهٔ زنبور", "sprite": "res://assets/images/enemy_fly.png", "tint": Color(1.3, 0.85, 0.35),
                "dmg": 10.0, "speed": 84.0, "radius": 78.0, "sprite_scale": 0.14, "boss": true,
                "patterns": ["summon", "charge", "radial", "teleport"], "minion": "locust",
        },
        "boss_shadow": {
                "name": "احضارگر سایه", "sprite": "res://assets/images/enemy_summoner.png", "tint": Color(0.75, 0.6, 1.3),
                "dmg": 12.0, "speed": 62.0, "radius": 82.0, "sprite_scale": 0.14, "boss": true,
                "patterns": ["teleport", "laser", "summon", "meteor"], "minion": "spider",
        },
        "boss_carrot": {
                "name": "هویج جنرال", "sprite": "res://assets/images/enemy_carrot.png", "tint": Color(1.2, 0.5, 0.45),
                "dmg": 12.0, "speed": 66.0, "radius": 80.0, "sprite_scale": 0.62, "boss": true,
                "patterns": ["radial", "charge", "meteor", "summon"], "minion": "charger",
        },
        "boss_final": {
                "name": "کدوی عظیم‌الجثه", "sprite": "res://assets/images/boss_final.png", "tint": Color.WHITE,
                "dmg": 14.0, "speed": 60.0, "radius": 100.0, "sprite_scale": 0.62, "boss": true,
                "patterns": ["charge", "radial", "meteor", "slam", "summon", "laser"], "minion": "bomber",
        },
}

# ترتیب باس‌ها برای هر دههٔ موج
const BOSS_ORDER := ["boss_pumpkin", "boss_melon", "boss_bean", "boss_beetle", "boss_mushroom",
        "boss_onion", "boss_fly", "boss_shadow", "boss_carrot", "boss_final"]

static func boss_for_wave(wave: int) -> String:
        var idx := int((wave - 1) / BOSS_INTERVAL)
        return BOSS_ORDER[idx % BOSS_ORDER.size()]

# ---------------- وضعیت اجرا ----------------
var state := "menu" # menu/playing/levelup/shop/paused/over/win
var stats := {}
var weapons: Array = []
var items: Array = []
var companions: Array = []   # [{"id": str}] — دستیارها
var char_id := "turnip"      # کاراکتر انتخابی
var endless := false          # حالت بی‌پایان بعد از موج ۱۰۰
var hp := 20.0
var shield := 0.0
var shield_regen_t := 0.0   # تایمر بازسازی شیلد (وقتی خارج از مبارزه)
var materials := 0
var xp := 0
var level := 1
var pending_levels := 0
var wave := 1
var kills := 0
var score := 0     # امتیاز: کشتن دشمن + جمع کردن سکه
var revive_used := false   # احیا با تماشای تبلیغ — در هر ران فقط یک بار
var wave_time_left := 0.0
var wave_duration := 20.0

# ---------------- کامبو ----------------
var combo := 0
var combo_best := 0
var combo_timer := 0.0
var combo_window := COMBO_WINDOW
var combo_bonus_mul := 1.0
var _combo_rewarded: Array[int] = []   # مilestoneهای پاداش‌گرفتهٔ رشتهٔ فعلی

# ---------------- سیو: پیش‌رفت متا ----------------
var meta := {
        "best_wave": 0, "best_kills": 0, "total_kills": 0, "total_runs": 0, "best_combo": 0, "best_score": 0,
        "unlocked_endless": false, "wins": 0, "char_id": "turnip",
}

# ---------------- سختی (از آپشن‌ها) ----------------
var difficulty := 1.0   # 0.7=آسان، 1.0=عادی، 1.3=سخت

func _ready() -> void:
        randomize()
        load_meta()

func new_run(new_char := "") -> void:
        if new_char != "":
                char_id = new_char
        if not CHARS.has(char_id):
                char_id = "turnip"
        var cdef: Dictionary = CHARS[char_id]
        stats = {
                "max_hp": 20.0, "regen": 0.0, "damage_pct": 0.0, "attack_speed_pct": 0.0,
                "speed_pct": 0.0, "armor": 0.0, "dodge": 0.0, "luck": 0.0,
                "harvesting": 0.0, "range_flat": 0.0, "heal_wave": 0.0,
                "combo_window": 0.0, "combo_bonus_mul": 0.0,
                "max_shield": 0.0, "shield_regen": 0.0,
        }
        # ویژگی‌های کاراکتر
        for k in cdef["mods"]:
                stats[k] = stat(k) + float(cdef["mods"][k])
        weapons = []
        for wid in cdef["start"]:
                weapons.append({"id": wid, "level": 1})
        # سلاح ویژهٔ مارکت‌پلیس — شروع ران با سلاح خریداری‌شده
        var pw := str(meta.get("premium_weapon", ""))
        if pw != "" and WEAPONS.has(pw):
                var has_pw := false
                for w in weapons:
                        if str(w["id"]) == pw:
                                has_pw = true
                                break
                if not has_pw:
                        weapons.append({"id": pw, "level": 1})
        items = []
        companions = []
        endless = false
        hp = stats["max_hp"]
        shield = stat("max_shield")
        shield_regen_t = 0.0
        materials = 15
        xp = 0
        level = 1
        pending_levels = 0
        wave = 1
        kills = 0
        score = 0
        revive_used = false
        wave_time_left = 0.0
        wave_duration = 20.0
        combo = 0
        combo_best = 0
        combo_timer = 0.0
        combo_window = COMBO_WINDOW
        combo_bonus_mul = 1.0
        _combo_rewarded.clear()
        hp = stats["max_hp"] * (1.2 if difficulty < 0.85 else 1.0)

func stat(key: String) -> float:
        return float(stats.get(key, 0.0))

# ---------------- محاسبات نبرد ----------------
func weapon_damage(base_dmg: float, w_level: int) -> Array:
        var dmg := base_dmg * (1.0 + 0.35 * (w_level - 1)) * (1.0 + stat("damage_pct") / 100.0)
        var crit_chance := minf(0.03 + stat("luck") * 0.004, 0.4)
        var crit := randf() < crit_chance
        if crit:
                dmg *= 2.0
        return [dmg, crit]

func cooldown_scaled(base_cd: float) -> float:
        return base_cd / (1.0 + stat("attack_speed_pct") / 100.0)

func range_scaled(base_range: float) -> float:
        return base_range + stat("range_flat")

# آسیب به بازیکن: اول شیلد، بعد زره، بعد فرار
func hurt_player(raw_dmg: float) -> int:
        # شانس فرار
        var dodge := minf(stat("dodge"), 60.0)
        if dodge > 0.0 and randf() * 100.0 < dodge:
                player_hurt.emit(0)
                return -1 # فرار
        # اعمال ضریب سختی روی آسیب دریافتی
        var dmg_mul := difficulty
        var actual_dmg := raw_dmg * dmg_mul
        # اول شیلد رو کم کن
        if shield > 0.0:
                var absorbed := minf(shield, actual_dmg)
                shield -= absorbed
                actual_dmg -= absorbed
                shield_regen_t = 3.0   # ۳ ثانیه تا بازسازی شیلد
                shield_changed.emit(shield, stat("max_shield"))
                if actual_dmg <= 0.0:
                        player_hurt.emit(0)
                        return 0
        # بعد زره
        var reduction := stat("armor") / (stat("armor") + 12.0)
        var dmg := int(round(maxf(1.0, actual_dmg * (1.0 - reduction))))
        hp = maxf(0.0, hp - dmg)
        hp_changed.emit(hp, stat("max_hp"))
        player_hurt.emit(dmg)
        return dmg

func heal_player(amount: int) -> void:
        if amount <= 0:
                return
        hp = minf(stat("max_hp"), hp + amount)
        hp_changed.emit(hp, stat("max_hp"))
        player_healed.emit(amount)

# بازسازی شیلد و hp هر فریم
func regen_tick(delta: float) -> void:
        var r := stat("regen")
        if r > 0.0 and hp < stat("max_hp"):
                var before := hp
                hp = minf(stat("max_hp"), hp + r * delta)
                if int(before) != int(hp):
                        hp_changed.emit(hp, stat("max_hp"))
        # بازسازی شیلد وقتی خارج از مبارزه
        var sr := stat("shield_regen")
        if sr > 0.0 and shield < stat("max_shield"):
                if shield_regen_t > 0.0:
                        shield_regen_t -= delta
                else:
                        var before_s := shield
                        shield = minf(stat("max_shield"), shield + sr * delta)
                        if int(before_s) != int(shield):
                                shield_changed.emit(shield, stat("max_shield"))
        # تیک کامبو
        combo_tick(delta)

func add_materials(n: int) -> void:
        materials += n
        mats_changed.emit(materials)

# ---------------- امتیاز ----------------
# سکه (فیروزه) و کشتن دشمن امتیاز می‌دهد — بدون اقدام بازیکن، امتیازی نیست
func add_score(n: int) -> void:
        score += n
        score_changed.emit(score)

func spend_materials(n: int) -> bool:
        if materials < n:
                return false
        materials -= n
        mats_changed.emit(materials)
        return true

func xp_needed() -> int:
        # منحنی کندتر — سطح‌گیری الکی نمی‌شود؛ هر سطح ارزش واقعی دارد
        return 8 + level * 5 + int(pow(float(level), 1.9))

func add_xp(n: int) -> void:
        xp += n
        while xp >= xp_needed():
                xp -= xp_needed()
                level += 1
                pending_levels += 1
                stats["max_hp"] = stat("max_hp") + 1.0
                heal_player(1)
                # هر سطح +۱ شیلد اگه شیلد داره
                if stat("max_shield") > 0.0:
                        shield = minf(stat("max_shield"), shield + 1.0)
                        shield_changed.emit(shield, stat("max_shield"))
        xp_changed.emit(xp, xp_needed(), level)
        if pending_levels > 0:
                leveled_up.emit(pending_levels)

# ---------------- کامبو ----------------
const COMBO_MILESTONES: Array[int] = [15, 30, 60, 100]

func add_combo(n: int) -> void:
        combo += n
        if combo > combo_best:
                combo_best = combo
        combo_timer = combo_window
        # پاداش کامبو — رسیدن به مilestoneهای رشتهٔ کشتار، قلب جایزه می‌دهد
        for m in COMBO_MILESTONES:
                if combo >= m and not _combo_rewarded.has(m):
                        _combo_rewarded.append(m)
                        combo_reward.emit(m)
        combo_changed.emit(combo, 1.0)

func break_combo() -> void:
        if combo > 0:
                combo = 0
                combo_timer = 0.0
                _combo_rewarded.clear()
                combo_changed.emit(0, 0.0)

func reset_combo() -> void:
        combo = 0
        combo_timer = 0.0
        _combo_rewarded.clear()
        combo_changed.emit(0, 0.0)

func combo_tick(delta: float) -> void:
        if combo <= 0:
                return
        combo_timer -= delta
        if combo_timer <= 0.0:
                combo = 0
                combo_timer = 0.0
                _combo_rewarded.clear()
                combo_changed.emit(0, 0.0)
        else:
                combo_changed.emit(combo, clampf(combo_timer / combo_window, 0.0, 1.0))

func combo_bonus() -> int:
        if combo < 5:
                return 0
        return int(floor(combo / 5.0) * combo_bonus_mul)

# ---------------- ارتقای تصادفی ----------------
func roll_upgrades(count: int) -> Array:
        var out: Array = []
        var pool := UPGRADES.duplicate(true)
        var luck := stat("luck")
        for i in count:
                var weights: Array = []
                for u in pool:
                        var w := 68.0
                        if u["rarity"] == 1: w = 26.0 + luck * 0.3
                        elif u["rarity"] == 2: w = 6.0 + luck * 0.22
                        weights.append(w)
                var total := 0.0
                for w in weights: total += w
                var roll := randf() * total
                var pick := 0
                for j in weights.size():
                        roll -= weights[j]
                        if roll <= 0.0:
                                pick = j
                                break
                out.append(pool[pick])
                pool.remove_at(pick)
                if pool.is_empty():
                        break
        return out

func apply_effects(fx: Dictionary) -> void:
        for k in fx:
                match k:
                        "combo_window":
                                combo_window += float(fx[k])
                        "combo_bonus_mul":
                                combo_bonus_mul += float(fx[k])
                        "max_shield":
                                stats[k] = stat(k) + float(fx[k])
                                # اضافه کردن شیلد فعلی به مقدار اضافه‌شده
                                shield = minf(stat("max_shield"), shield + float(fx[k]))
                                shield_changed.emit(shield, stat("max_shield"))
                        _:
                                stats[k] = stat(k) + float(fx[k])
        if fx.has("max_hp"):
                hp_changed.emit(hp, stat("max_hp"))

# ---------------- فروشگاه ----------------
func price_scaled(base_price: int) -> int:
        # قیمت با موج زیاد می‌شود ولی بعد از موج ۶۰ سقف می‌خورد
        return int(round(base_price * (1.0 + 0.05 * minf(float(wave), 60.0))))

func reroll_cost() -> int:
        return 2 + int(wave * 0.5)

func roll_offers(count: int, locked: Array, previous: Array) -> Array:
        var offers: Array = []
        for i in count:
                if i < locked.size() and locked[i] and i < previous.size():
                        offers.append(previous[i])
                        continue
                var offer := _roll_single_offer()
                var tries := 0
                while _offers_dup(offers, offer) and tries < 20:
                        offer = _roll_single_offer()
                        tries += 1
                offers.append(offer)
        return offers

func _offers_dup(offers: Array, offer: Dictionary) -> bool:
        for o in offers:
                if o["kind"] == offer["kind"] and o["ref"].get("id", o["ref"].get("name", "")) == offer["ref"].get("id", offer["ref"].get("name", "")):
                        return true
        return false

func available_evolution() -> Dictionary:
        # تکاملی که الان قابل ارائه است: سلاح سطح ۴ + آیتم لازم در کوله
        for w in weapons:
                if w["level"] >= 4 and EVOS.has(w["id"]):
                        var evo: Dictionary = EVOS[w["id"]]
                        if _has_item(evo["item"]):
                                return {"kind": "evolution", "ref": {"id": w["id"], "evo": evo["evo"], "item": evo["item"]}}
        return {}

func _has_item(item_id: String) -> bool:
        for it in items:
                if it.get("id", "") == item_id:
                        return true
        return false

func apply_evolution(base_id: String) -> void:
        for w in weapons:
                if w["id"] == base_id and EVOS.has(base_id):
                        w["id"] = EVOS[base_id]["evo"]
                        w["level"] = 4
                        return

func _roll_single_offer() -> Dictionary:
        # اولویت: تکامل سلاح — لحظهٔ به‌یادماندنی ران
        var evo := available_evolution()
        if not evo.is_empty() and randf() < 0.65:
                return evo
        var weapon_ok := weapons.size() < MAX_WEAPONS or _has_upgradable_weapon()
        if weapon_ok and randf() < 0.45:
                var wid := _pick_weapon_offer()
                return {"kind": "weapon", "ref": {"id": wid}}
        else:
                var item: Dictionary = ITEMS[randi() % ITEMS.size()]
                return {"kind": "item", "ref": item}

func _has_upgradable_weapon() -> bool:
        for w in weapons:
                if w["level"] < 4:
                        return true
        return false

func _pick_weapon_offer() -> String:
        var ids := WEAPONS.keys()
        var owned_upgradable: Array = []
        for w in weapons:
                if w["level"] < 4:
                        owned_upgradable.append(w["id"])
        if not owned_upgradable.is_empty() and randf() < 0.5:
                return owned_upgradable[randi() % owned_upgradable.size()]
        return ids[randi() % ids.size()]

func buy_weapon(weapon_id: String) -> void:
        for w in weapons:
                if w["id"] == weapon_id and w["level"] < 4:
                        w["level"] += 1
                        return
        weapons.append({"id": weapon_id, "level": 1})

func weapon_offer_price(weapon_id: String) -> int:
        var lvl := 1
        for w in weapons:
                if w["id"] == weapon_id:
                        lvl = w["level"] + 1
                        break
        return price_scaled(int(WEAPONS[weapon_id]["price"]) * lvl)

func evolution_offer_price(base_id: String) -> int:
        return price_scaled(60)

func item_offer_price(item: Dictionary) -> int:
        return price_scaled(int(item["price"]))

# ---------------- دستیارها ----------------
func buy_companion(comp_id: String) -> void:
        companions.append({"id": comp_id})

func companion_offer_count() -> int:
        return companions.size()

# ---------------- سیو: پیش‌رفت متا ----------------
func load_meta() -> void:
        if not FileAccess.file_exists(SAVE_PATH):
                return
        var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
        if f == null:
                return
        var text := f.get_as_text()
        f.close()
        var parsed = JSON.parse_string(text)
        if typeof(parsed) == TYPE_DICTIONARY:
                for k in parsed:
                        meta[k] = parsed[k]

func save_meta(bump := true) -> void:
        var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
        if f == null:
                return
        # به‌روزرسانی بهترین‌ها قبل از ذخیره (فقط در پایان ران — bump=false برای خرید مارکت)
        if bump:
                if wave > int(meta.get("best_wave", 0)):
                        meta["best_wave"] = wave
                if kills > int(meta.get("best_kills", 0)):
                        meta["best_kills"] = kills
                if combo_best > int(meta.get("best_combo", 0)):
                        meta["best_combo"] = combo_best
                if score > int(meta.get("best_score", 0)):
                        meta["best_score"] = score
                meta["total_kills"] = int(meta.get("total_kills", 0)) + kills
                meta["total_runs"] = int(meta.get("total_runs", 0)) + 1
                meta["char_id"] = char_id
        f.store_string(JSON.stringify(meta, "  "))
        f.close()

# ---------------- سکه و خریدهای مارکت‌پلیس ----------------
func coins() -> int:
        return int(meta.get("coins", 0))

func add_coins(n: int) -> void:
        meta["coins"] = maxi(0, coins() + n)

func spend_coins(n: int) -> bool:
        if coins() < n:
                return false
        meta["coins"] = coins() - n
        return true

func ads_removed() -> bool:
        return bool(meta.get("ads_removed", false))

func is_rated() -> bool:
        return bool(meta.get("rated", false))

# سیو وسط ران (برای ادامه بعداً) — قابل فراخوانی از هر حالتی به‌جز پایان بازی
func run_saveable() -> bool:
        # در حالت مرگ/پیروزی سیو معنا ندارد
        return state in ["playing", "shop", "levelup", "paused"]

func has_run_save() -> bool:
        return FileAccess.file_exists(RUN_SAVE_PATH)

# خواندن سبک سیو ران برای نمایش در منو (بدون تغییر وضعیت)
func run_save_info() -> Dictionary:
        if not has_run_save():
                return {}
        var f := FileAccess.open(RUN_SAVE_PATH, FileAccess.READ)
        if f == null:
                return {}
        var parsed = JSON.parse_string(f.get_as_text())
        f.close()
        if typeof(parsed) != TYPE_DICTIONARY:
                return {}
        var cid := str(parsed.get("char_id", "turnip"))
        var cname := "شلغم جنگجو"
        if CHARS.has(cid):
                cname = str(CHARS[cid]["name"])
        return {"wave": int(parsed.get("wave", 1)), "char_name": cname, "level": int(parsed.get("level", 1))}

func save_run() -> void:
        if not run_saveable():
                return
        var data := {
                "stats": stats, "weapons": weapons, "items": items, "companions": companions,
                "hp": hp, "shield": shield, "materials": materials,
                "xp": xp, "level": level, "pending_levels": pending_levels,
                "wave": wave, "kills": kills, "score": score,
                "combo_best": combo_best, "difficulty": difficulty,
                "char_id": char_id, "endless": endless,
                "revive_used": revive_used,   # یک احیا در کل ران — حتی بعد از ادامه از سیو
                "saved_at": Time.get_datetime_string_from_system(false, true),
        }
        var f := FileAccess.open(RUN_SAVE_PATH, FileAccess.WRITE)
        if f == null:
                return
        f.store_string(JSON.stringify(data, "  "))
        f.close()

func load_run() -> bool:
        if not FileAccess.file_exists(RUN_SAVE_PATH):
                return false
        var f := FileAccess.open(RUN_SAVE_PATH, FileAccess.READ)
        if f == null:
                return false
        var text := f.get_as_text()
        f.close()
        var parsed = JSON.parse_string(text)
        if typeof(parsed) != TYPE_DICTIONARY:
                return false
        stats = parsed.get("stats", {})
        weapons = parsed.get("weapons", [{"id": "pepper_pistol", "level": 1}])
        items = parsed.get("items", [])
        companions = parsed.get("companions", [])
        char_id = str(parsed.get("char_id", "turnip"))
        if not CHARS.has(char_id):
                char_id = "turnip"   # سیوهای قدیمی با کاراکترهای حذف‌شده → شلغم
        endless = bool(parsed.get("endless", false))
        hp = float(parsed.get("hp", 20.0))
        shield = float(parsed.get("shield", 0.0))
        materials = int(parsed.get("materials", 0))
        xp = int(parsed.get("xp", 0))
        level = int(parsed.get("level", 1))
        pending_levels = int(parsed.get("pending_levels", 0))
        wave = int(parsed.get("wave", 1))
        kills = int(parsed.get("kills", 0))
        score = int(parsed.get("score", 0))
        combo_best = int(parsed.get("combo_best", 0))
        difficulty = float(parsed.get("difficulty", 1.0))
        wave_time_left = 0.0
        # احیاِ استفاده‌شده باقی می‌ماند — سیو لک = احیای تازه (رفع حلقهٔ جاودانگی)
        revive_used = bool(parsed.get("revive_used", true))
        combo = 0
        combo_timer = 0.0
        combo_window = COMBO_WINDOW
        combo_bonus_mul = 1.0
        return true

func clear_run_save() -> void:
        if FileAccess.file_exists(RUN_SAVE_PATH):
                DirAccess.remove_absolute(RUN_SAVE_PATH)

# ---------------- اعداد فارسی ----------------
func fa_num(n) -> String:
        var s := str(n)
        var fa := "۰۱۲۳۴۵۶۷۸۹"
        var out := ""
        for c in s:
                if c >= "0" and c <= "9":
                        out += fa[int(c)]
                else:
                        out += c
        return out

func fa_time(seconds: float) -> String:
        var s := int(ceil(seconds))
        return "%s:%s" % [fa_num(s / 60), fa_num("%02d" % (s % 60))]
