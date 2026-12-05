class_name Net
extends RefCounted
# ─────────────────────────────────────────────────────────────
#  تشخیص اتصال اینترنت کاربر — برای مسیر تبلیغ احیا
#  آنلاین → تماشای تبلیغ | آفلاین → خرید سکه از مارکت‌پلیس
#  نتیجه کش می‌شود؛ تست‌ها با force_online / force_offline قطعی می‌شوند
# ─────────────────────────────────────────────────────────────

static var cached_online := false
static var checked := false
static var force_online := false    # فقط برای تست‌های هدلس
static var force_offline := false   # فقط برای تست‌های هدلس

const CHECK_URL := "https://connectivitycheck.gstatic.com/generate_204"
const TIMEOUT_SEC := 3.0

static func is_online() -> bool:
        # پاسخ سریع بدون چک شبکه — فقط آخرین نتیجهٔ کش‌شده
        if force_online:
                return true
        if force_offline:
                return false
        return cached_online

## چک async واقعی اینترنت — در شروع برنامه و قبل از مرگ فراخوانی می‌شود
static func check(cb: Callable) -> void:
        if force_online:
                checked = true
                cached_online = true
                cb.call(true)
                return
        if force_offline:
                checked = true
                cached_online = false
                cb.call(false)
                return
        if checked:
                cb.call(cached_online)
                return
        var http := HTTPRequest.new()
        http.timeout = TIMEOUT_SEC
        var ml := Engine.get_main_loop()
        if ml == null or not (ml is SceneTree):
                checked = true
                cached_online = false
                cb.call(false)
                return
        var tree := ml as SceneTree
        # هنگام فراخوانی از _ready، والد هنوز مشغول چیدن فرزندان است — افزودن با تعویق
        tree.root.add_child.call_deferred(http)
        await tree.process_frame
        if not is_instance_valid(http) or not http.is_inside_tree():
                checked = true
                cached_online = false
                cb.call(false)
                return
        http.request_completed.connect(func(_result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
                if is_instance_valid(http):
                        http.queue_free()
                checked = true
                cached_online = code >= 200 and code < 400
                cb.call(cached_online))
        var err := http.request(CHECK_URL)
        if err != OK:
                if is_instance_valid(http):
                        http.queue_free()
                checked = true
                cached_online = false
                cb.call(false)
