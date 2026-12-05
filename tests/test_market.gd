extends SceneTree
# ─────────────────────────────────────────────────────────────
#  تست هدلس مارکت‌پلیس / احیای آفلاین / درخواست امتیاز / پاها / آیکون‌ها:
#  ۱) محصولات مارکت کامل + خرید سکه/حذف تبلیغات/سلاح ویژه با ذخیرهٔ دائمی
#  ۲) مسیر احیا: آنلاین→تبلیغ، آفلاین→سکه، خریدار→رایگان، ادامه از سیو
#  ۳) درخواست امتیاز از موج ۱۰ → باز شدن آپشن ردپای طلایی (ذخیرهٔ دائمی)
#  ۴) پاهای شلغم هنگام دویدن + بزرگ‌شدن آیکون پیکاپ‌ها
#  اجرا: godot --headless -s tests/test_market.gd
# ─────────────────────────────────────────────────────────────

var main: Node = null
var stage := "boot"
var frames := 0
var total := 0
var results: Array[String] = []
var fails := 0
var _leg_max_swing := 0.0
var _pk: Node2D = null

func _initialize() -> void:
	var ms: PackedScene = load("res://scenes/main.tscn")
	main = ms.instantiate()
	root.add_child(main)

func _record(label: String, ok: bool) -> void:
	results.append("%s %s" % ["PASS" if ok else "FAIL", label])
	if not ok:
		fails += 1

func _find_button(node: Node, needle: String) -> Button:
	if node == null or not is_instance_valid(node):
		return null
	if node is Button and (node.text.find(needle) >= 0):
		return node
	for c in node.get_children():
		var b := _find_button(c, needle)
		if b != null:
			return b
	return null

func _finish() -> void:
	print("[MARKET] ───── results ─────")
	for r in results:
		print("[MARKET] ", r)
	print("[MARKET] ", "ALL_OK" if fails == 0 else "FAILED=%d" % fails)

func _process(_delta: float) -> bool:
	frames += 1
	total += 1
	if total > 4000:
		_record("test TIMEOUT at stage=%s" % stage, false)
		_finish()
		return true
	var game = root.get_node("/root/Game")
	var arena = main.get("arena") if main != null else null
	match stage:
		"boot":
			if frames > 30:
				# شروع تمیز — سیو متای این تست
				Net.force_offline = true
				game.meta["coins"] = 0
				game.meta.erase("ads_removed")
				game.meta.erase("premium_weapon")
				game.meta.erase("rated")
				game.save_meta(false)
				stage = "test_products"
				frames = 0
		"test_products":
			if frames == 1:
				var n: int = Market.PRODUCTS.size()
				_record("market products: %d (want 4)" % n, n == 4)
				var ok_def := true
				for pid in Market.PRODUCTS:
					var d: Dictionary = Market.PRODUCTS[pid]
					if not (d.has("name") and d.has("desc") and d.has("icon") and d.has("grant")):
						ok_def = false
				_record("market product defs complete", ok_def)
				# خرید بستهٔ سکه — با ذخیرهٔ دائمی
				Market.request_purchase("coins_small")
				_record("buy coins_small: coins=%d (want 150)" % game.coins(), game.coins() == 150)
				Market.request_purchase("coins_big")
				_record("buy coins_big: coins=%d (want 550)" % game.coins(), game.coins() == 550)
				# ذخیره/بازیابی متا
				game.load_meta()
				_record("coins persist after load_meta: %d" % game.coins(), game.coins() == 550)
				# حذف تبلیغات — با ذخیرهٔ دائمی
				Market.request_purchase("no_ads")
				_record("buy no_ads: ads_removed=true", game.ads_removed())
				game.load_meta()
				_record("no_ads persists after load_meta", game.ads_removed())
				# مسیر احیا: خریدار → رایگان
				Net.force_offline = false
				_record("revive kind for buyer = free", main.call("_revive_kind") == "free")
				game.meta.erase("ads_removed")
				Net.force_offline = true
				_record("revive kind offline = coins", main.call("_revive_kind") == "coins")
				Net.force_offline = false
				Net.force_online = true
				_record("revive kind online = ad", main.call("_revive_kind") == "ad")
				# احیا با سکه — کم و زیاد
				Net.force_offline = true
				game.meta["coins"] = 100
				var sp1: bool = game.spend_coins(Market.REVIVE_COIN_COST)
				_record("spend 80 coins: ok=%s coins=%d (want 20)" % [str(sp1), game.coins()], sp1 and game.coins() == 20)
				var sp2: bool = game.spend_coins(Market.REVIVE_COIN_COST)
				_record("spend 80 with 20 fails", not sp2 and game.coins() == 20)
				# سلاح ویژه — شروع ران با توپ هندوانه
				Market.request_purchase("weapon_melon")
				game.load_meta()
				game.new_run()
				var has_melon := false
				for w in game.weapons:
					if str(w["id"]) == "melon_cannon":
						has_melon = true
				_record("premium weapon in new_run start", has_melon)
				game.meta.erase("premium_weapon")
				# تشخیص اینترنت قطعی
				Net.force_online = false
				Net.force_offline = true
				Net.check(Callable(self, "_set_net_result"))
				_record("Net.force_offline → offline", _net_result == false)
				Net.force_online = true
				Net.check(Callable(self, "_set_net_result"))
				_record("Net.force_online → online", _net_result == true)
				Net.force_online = false
				Net.force_offline = false
				# شروع بازی برای تست‌های صحنه
				game.meta["coins"] = 120
				main.call("_start_game")
				frames = 0
				stage = "wait_arena"
		"wait_arena":
			if arena != null and frames > 20:
				# پیکاپ دور از بازیکن — وگرنه همان لحظه با آهن‌ربا جمع می‌شود
				_pk = (load("res://scripts/pickup.gd").new() as Node2D)
				_pk.call("setup", "material")
				var pl = arena.get("player")
				_pk.global_position = (pl as Node2D).global_position + Vector2(900, 0)
				(arena.get("pickups") as Node).add_child(_pk)
				frames = 0
				stage = "test_pickup_legs"
		"test_pickup_legs":
			if frames == 2 and _pk != null and is_instance_valid(_pk):
				var spr := _pk.get_child(0) as Sprite2D
				_record("pickup icon scale bigger: %.2f (want >= 1.1)" % spr.scale.x, spr.scale.x >= 1.1)
				_pk.queue_free()
				var player = arena.get("player")
				TouchControls.move_vec = Vector2(1.0, 0.0)
				frames = 0
				stage = "test_legs"
		"test_legs":
			# ماکزیمم تناوب پاها در ۴۰ فریم حرکت
			if frames <= 40:
				var player = arena.get("player")
				var leg_l = player.get("leg_l")
				if leg_l != null and is_instance_valid(leg_l):
					_leg_max_swing = maxf(_leg_max_swing, absf(leg_l.position.x - (-8.0)))
			if frames == 40:
				_record("legs swing while running: max=%.1f px (want > 2.0)" % _leg_max_swing, _leg_max_swing > 2.0)
				var leg_r = arena.get("player").get("leg_r")
				_record("both legs exist", leg_r != null and is_instance_valid(leg_r))
				TouchControls.move_vec = Vector2.ZERO
				# سیو ران برای دکمهٔ «ادامه از سیو»
				game.save_run()
				Net.force_offline = true   # پنل مرگ آفلاین را قطعی کن
				var player = arena.get("player")
				player.set("invuln", 0.0)
				game.hp = 3.0
				player.call("take_hit", 99.0)
				frames = 0
				stage = "wait_death_panel"
		"wait_death_panel":
			if main.get("overlay_root") != null and frames > 60:
				# پنل مرگ آفلاین: احیا با سکه + خرید از مارکت + ادامه از سیو
				var coin_btn := _find_button(main.get("overlay_root"), "سکه")
				_record("offline death panel: coin revive button (coins=120>=80)", coin_btn != null)
				var mbtn := _find_button(main.get("overlay_root"), "مارکت‌پلیس")
				_record("offline death panel: market button", mbtn != null)
				var save_btn := _find_button(main.get("overlay_root"), "ادامه از سیو")
				_record("death panel: continue-from-save button", save_btn != null)
				var ad_btn := _find_button(main.get("overlay_root"), "تبلیغ")
				_record("offline death panel: NO ad button", ad_btn == null)
				# باز کردن مارکت از پنل مرگ و برگشت
				main.call("_show_market", "death")
				frames = 0
				stage = "test_market_ui"
		"test_market_ui":
			if frames == 5:
				var mbtn := _find_button(main.get("overlay_root"), "دریافت")
				_record("market UI opens with buy buttons", mbtn != null)
				var bal_l := _find_label(main.get("overlay_root"), "موجودی سکه")
				_record("market UI shows coin balance", bal_l != null)
				main.call("_close_market")
				frames = 0
				stage = "test_rate_prompt"
		"test_rate_prompt":
			if frames == 5:
				Net.force_offline = false   # تست‌های بعدی مستقل از اینترنت
				# شبیه‌سازی رسیدن به موج ۱۰ — پرچم امتیاز حذف شده
				game.meta.erase("rated")
				main.set("_rate_prompt_shown", false)
				main.call("_on_wave_started", 10, 60.0, 0, 0)
				frames = 0
				stage = "wait_rate_prompt"
		"wait_rate_prompt":
			# تایمر ۱.۵ ثانیه‌ای ≈ ۹۰ تیک فیزیک ≈ ۲۵۰ فریم process در هدلس
			if frames > 300:
				var rate_btn := _find_button(main.get("overlay_root"), "امتیاز")
				_record("wave-10 rate prompt appears", rate_btn != null)
				if rate_btn != null:
					rate_btn.pressed.emit()
				frames = 0
				stage = "check_rated"
		"check_rated":
			if frames == 5:
				_record("rating sets rated flag", game.is_rated())
				game.save_meta(false)
				game.load_meta()
				_record("rated persists after load_meta", game.is_rated())
				var opts = root.get_node("/root/Options")
				_record("Options.gold_trail option field exists",
						"gold_trail" in opts.get_property_list().map(func(p): return p["name"]))
				_finish()
				return true
	return false

var _net_result = null

func _set_net_result(ok: bool) -> void:
	_net_result = ok

func _find_label(node: Node, needle: String) -> Label:
	if node == null or not is_instance_valid(node):
		return null
	if node is Label and (node.text.find(needle) >= 0):
		return node
	for c in node.get_children():
		var l := _find_label(c, needle)
		if l != null:
			return l
	return null
