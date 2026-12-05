extends Node
# ─────────────────────────────────────────────────────────────
#  NetPlay — اسکلت معماری چندنفرهٔ آنلاین (به‌روزرسانی‌های بعدی)
#  قرارداد: شبیه‌ساز قطعی (deterministic) با تیک ثابت + صف دستورات ورودی
#  طراحی طوری است که بعداً فقط لایهٔ Transport (WebSocket/WebRTC یا ENet)
#  وصل می‌شود؛ منطق بازی دست نمی‌خورد:
#
#   ورودی کاربر → make_command() → صف → در تیک اجرا → snapshot()
#   اتاق: کد ۵ رقمی — میزبان authoritative، مهمان‌ها فقط دستور می‌فرستند
#   تأیید قطعیت: hash snapshot در هر تیک بین کلاینت‌ها مقایسه می‌شود
#  (نسخهٔ HTML دموی همین معماری، اجرای واقعی تیک قطعی را نشان می‌دهد)
# ─────────────────────────────────────────────────────────────

signal room_state_changed(state: String)
signal command_queued(cmd: Dictionary)

const TICK_HZ := 30
const SNAPSHOT_EVERY := 10   # هر ۱۰ تیک یک هش تأیید قطعیت

enum Mode { SINGLE, HOST, GUEST }
enum RoomState { OFFLINE, CREATING, JOINING, CONNECTED, SYNCING }

var mode: int = Mode.SINGLE
var room_state: int = RoomState.OFFLINE
var room_code := ""
var tick := 0
var _rng_seed := 0
var _command_queue: Array[Dictionary] = []
var _last_snapshot_hash := ""

# لایهٔ حمل‌ونقل — در نسخهٔ آنلاین اینجا WebSocket/WebRTC قرار می‌گیرد
var _transport_url := ""

func setup(seed: int) -> void:
        _rng_seed = seed
        tick = 0
        _command_queue.clear()

## هر ورودی (جوی‌استیک/دَش/خرید) به دستور تبدیل و در صف تیک می‌رود
func make_command(type: String, payload: Dictionary) -> void:
        var cmd := {"tick": tick + 1, "type": type, "p": payload}
        _command_queue.append(cmd)
        command_queued.emit(cmd)
        # در حالت آنلاین: ارسال به سرور/میزبان — فعلاً محلی
        match mode:
                Mode.HOST:
                        pass   # broadcast به مهمان‌ها بعد از اتصال Transport
                Mode.GUEST:
                        pass   # ارسال به میزبان بعد از اتصال Transport

## اجرای دستورات تیک جاری — فقط در تیک شبیه‌ساز فراخوانی می‌شود
func drain_commands_for_tick() -> Array[Dictionary]:
        var out: Array[Dictionary] = []
        while _command_queue.size() > 0 and int(_command_queue[0]["tick"]) <= tick:
                out.append(_command_queue.pop_front())
        return out

## اسنپ‌شات قطعی — برای ذخیره/همگام‌سازی/تأیید hash بین کلاینت‌ها
func snapshot(world_state: Dictionary) -> Dictionary:
        var snap := {"tick": tick, "seed": _rng_seed, "world": world_state}
        _last_snapshot_hash = str(hash(JSON.stringify({"tick": tick, "world": world_state})))
        snap["hash"] = _last_snapshot_hash
        return snap

## ساخت اتاق — کد ۵ رقمی؛ در نسخهٔ آنلاین به سرور روم معرفی می‌شود
func create_room() -> String:
        room_state = RoomState.CREATING
        mode = Mode.HOST
        var rng := RandomNumberGenerator.new()
        rng.randomize()
        room_code = "%05d" % rng.randi_range(10000, 99999)
        room_state = RoomState.CONNECTED
        room_state_changed.emit("CONNECTED")
        return room_code

func join_room(code: String) -> bool:
        if code.length() != 5:
                return false
        room_state = RoomState.JOINING
        mode = Mode.GUEST
        room_code = code
        room_state = RoomState.CONNECTED
        room_state_changed.emit("CONNECTED")
        return true

func leave_room() -> void:
        mode = Mode.SINGLE
        room_state = RoomState.OFFLINE
        room_code = ""
        room_state_changed.emit("OFFLINE")

func advance_tick() -> void:
        tick += 1
