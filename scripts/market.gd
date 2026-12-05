class_name Market
extends RefCounted
# ─────────────────────────────────────────────────────────────
#  مارکت‌پلیس شلغم جنگجو — فروشگاه متای بازی
#  محصولات: بستهٔ سکه، حذف تبلیغات، سلاح ویژه
#  معماری آماده برای اتصال درگاه پرداخت مایکت/کافه‌بازار:
#    فقط provider را روی myket/bazaar بگذارید و در _request_provider_payment
#    SDK مربوطه را صدا بزنید — UI و منطق دست نمی‌خورد.
#  در این نسخه provider محلی فعال است (دریافت فوری محصولات).
# ─────────────────────────────────────────────────────────────

const PROVIDER_LOCAL := "local"
const PROVIDER_MYKET := "myket"
const PROVIDER_BAZAAR := "bazaar"

static var provider := PROVIDER_LOCAL

const PACKAGE_NAME := "com.mostafaiekii.shalgamgame"
const MYKET_LISTING := "myket://details?id=" + PACKAGE_NAME
const BAZAAR_LISTING := "bazaar://details?id=" + PACKAGE_NAME

const REVIVE_COIN_COST := 80

# محصولات مارکت — grant تعیین می‌کند چی داده شود
const PRODUCTS := {
        "coins_small": {
                "name": "کیسهٔ سکه",
                "desc": "۱۵۰ سکه — برای فروشگاه و احیای آفلاین",
                "icon": "res://assets/images/pickup_material.png",
                "accent": Color(0.4, 0.85, 1.0),
                "grant": {"coins": 150},
                "consumable": true,
        },
        "coins_big": {
                "name": "صندوق سکه",
                "desc": "۴۰۰ سکه — بهترین ارزش",
                "icon": "res://assets/images/pickup_chest.png",
                "accent": Color(1.0, 0.84, 0.4),
                "grant": {"coins": 400},
                "consumable": true,
        },
        "no_ads": {
                "name": "حذف تبلیغات برای همیشه",
                "desc": "احیای رایگان و بی‌درنگ، بدون تماشای تبلیغ",
                "icon": "res://assets/images/fx_star.png",
                "accent": Color(0.5, 0.95, 0.6),
                "grant": {"ads_removed": true},
                "consumable": false,
        },
        "weapon_melon": {
                "name": "سلاح ویژه: توپ هندوانه",
                "desc": "شروع هر ران با توپ هندوانه در کنار فلفل‌پاش",
                "icon": "res://assets/images/w_melon.png",
                "accent": Color(1.0, 0.5, 0.45),
                "grant": {"weapon": "melon_cannon"},
                "consumable": false,
        },
}

## آیا کاربر این محصول را دارد؟ (محصولات مصرف‌شدنی همیشه false)
static func owned(product_id: String) -> bool:
        if not PRODUCTS.has(product_id):
                return false
        if PRODUCTS[product_id]["consumable"]:
                return false
        if product_id == "no_ads":
                return Game.ads_removed()
        if product_id == "weapon_melon":
                return str(Game.meta.get("premium_weapon", "")) == PRODUCTS[product_id]["grant"]["weapon"]
        return false

## درخواست خرید — مسیر درگاه آماده؛ فعلاً provider محلی
static func request_purchase(product_id: String) -> bool:
        if not PRODUCTS.has(product_id):
                return false
        if owned(product_id):
                return true
        match provider:
                PROVIDER_LOCAL:
                        return _grant(product_id)
                PROVIDER_MYKET, PROVIDER_BAZAAR:
                        # نقطهٔ اتصال SDK پرداخت مایکت/کافه‌بازار:
                        # ۱) SKU محصول را با شناسهٔ product_id در پنل بازار بسازید
                        # ۲) درخواست پرداخت را صدا بزنید و نتیجه را به _grant بدهید
                        return _request_provider_payment(product_id)
        return false

static func _request_provider_payment(_product_id: String) -> bool:
        # در نسخهٔ اتصال درگاه، اینجا SDK مایکت/کافه‌بازار صدا زده می‌شود
        # تا رسید پرداخت گرفته و سپس _grant فراخوانی شود.
        return false

## اعمال محصول روی متای بازی + ذخیرهٔ دائمی
static func _grant(product_id: String) -> bool:
        var grant: Dictionary = PRODUCTS[product_id]["grant"]
        if grant.has("coins"):
                Game.add_coins(int(grant["coins"]))
        if grant.has("ads_removed") and bool(grant["ads_removed"]):
                Game.meta["ads_removed"] = true
        if grant.has("weapon"):
                Game.meta["premium_weapon"] = str(grant["weapon"])
        Game.save_meta(false)
        return true

## باز کردن صفحهٔ بازی در مایکت/کافه‌بازار (برای امتیازدهی و خرید واقعی)
static func open_store_listing() -> void:
        if OS.has_feature("android"):
                OS.shell_open(BAZAAR_LISTING)
        elif OS.has_feature("web"):
                OS.shell_open("https://github.com/mostafaiekii/ShalgamGame/releases")
