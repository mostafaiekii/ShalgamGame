class_name WaveMod
# ─────────────────────────────────────────────────────────────
#  اصلاح‌گر موج — استراتژی‌های متنوع مثل Brotato برای ۱۰۰ موج
#  نرمال / دسته‌جمعی / سنگین / دورزن / نخبه / مخلوط / غافلگیرانه /
#  شکارچی / بمب‌گذار / سن‌های جدید: سارق، ملخ‌ها، زلهٔ تار، طوفان سن
#  هر موج ۱۰ هم «موج باس» است.
# ─────────────────────────────────────────────────────────────

enum ID { NORMAL, SWARM, HEAVY, RANGED, ELITE, MIXED, AMBUSH, HUNTER, BOMBER, THIEF, LOCUST, WEB, SIEGE, BOSSWAVE }

# موج باز شدن هر نوع دشمن (پیش‌رفت تدریجی در ۱۰۰ موج)
const UNLOCK := {
        "worm": 1,
        "fly": 2,
        "mushroom": 3,
        "bean": 3,
        "carrot": 4,
        "charger": 6,
        "beetle": 7,
        "rat": 9,
        "locust": 11,
        "bomber": 13,
        "sniper": 15,
        "snail": 18,
        "summoner": 20,
        "spider": 24,
}

const DEFS := {
        ID.NORMAL: {"name": "موج عادی", "count_mul": 1.0, "hp_mul": 1.0, "elite_chance": 0.0, "speed_mul": 1.0,
                "weights": {"worm": 2.0, "mushroom": 1.0, "carrot": 1.0, "fly": 1.0, "beetle": 0.6, "bean": 1.0, "charger": 0.8}},
        ID.SWARM: {"name": "موج دسته‌جمعی", "count_mul": 1.8, "hp_mul": 0.7, "elite_chance": 0.0, "speed_mul": 1.0,
                "weights": {"worm": 3.0, "fly": 2.5, "bean": 1.5, "locust": 2.0, "mushroom": 0.4, "carrot": 0.4}},
        ID.HEAVY: {"name": "موج سنگین", "count_mul": 0.65, "hp_mul": 1.8, "elite_chance": 0.15, "speed_mul": 1.0,
                "weights": {"worm": 0.4, "mushroom": 3.0, "beetle": 2.5, "snail": 1.6, "carrot": 0.8, "bean": 0.6}},
        ID.RANGED: {"name": "موج دورزن", "count_mul": 0.9, "hp_mul": 1.0, "elite_chance": 0.05, "speed_mul": 1.0,
                "weights": {"worm": 0.6, "mushroom": 0.5, "carrot": 3.0, "sniper": 1.2, "fly": 1.5}},
        ID.ELITE: {"name": "موج نخبه", "count_mul": 0.7, "hp_mul": 1.2, "elite_chance": 0.5, "speed_mul": 1.0,
                "weights": {"worm": 1.0, "mushroom": 1.5, "carrot": 1.0, "beetle": 1.5, "bean": 1.0, "fly": 1.0, "charger": 1.2, "snail": 0.8}},
        ID.MIXED: {"name": "موج مخلوط", "count_mul": 1.2, "hp_mul": 1.1, "elite_chance": 0.12, "speed_mul": 1.0,
                "weights": {"worm": 1.5, "mushroom": 1.0, "carrot": 1.0, "fly": 1.2, "beetle": 1.0, "bean": 1.0, "charger": 1.0, "bomber": 0.8, "sniper": 0.8, "summoner": 0.5, "rat": 0.6, "spider": 0.6}},
        ID.AMBUSH: {"name": "موج غافلگیرانه", "count_mul": 0.8, "hp_mul": 1.1, "elite_chance": 0.2, "speed_mul": 1.05,
                "weights": {"worm": 1.5, "fly": 1.5, "bean": 1.2, "charger": 1.2, "spider": 0.8, "mushroom": 0.6, "carrot": 0.8}},
        ID.HUNTER: {"name": "موج شکارچی", "count_mul": 1.1, "hp_mul": 0.9, "elite_chance": 0.1, "speed_mul": 1.3,
                "weights": {"worm": 1.5, "fly": 3.0, "bean": 2.0, "locust": 1.6, "charger": 1.0, "mushroom": 0.2, "carrot": 0.3}},
        ID.BOMBER: {"name": "موج بمب‌گذار", "count_mul": 1.0, "hp_mul": 1.0, "elite_chance": 0.08, "speed_mul": 1.0,
                "weights": {"worm": 1.0, "bomber": 3.0, "fly": 1.5, "bean": 1.0, "charger": 0.6, "mushroom": 0.4}},
        ID.THIEF: {"name": "موج سارقان", "count_mul": 1.0, "hp_mul": 0.9, "elite_chance": 0.05, "speed_mul": 1.05,
                "weights": {"rat": 3.2, "worm": 1.5, "fly": 1.5, "bean": 1.0, "carrot": 0.6, "charger": 0.5}},
        ID.LOCUST: {"name": "طوفان ملخ‌ها", "count_mul": 1.9, "hp_mul": 0.75, "elite_chance": 0.0, "speed_mul": 1.12,
                "weights": {"locust": 4.0, "fly": 2.0, "worm": 1.0, "bean": 1.0}},
        ID.WEB: {"name": "موج تارها", "count_mul": 1.0, "hp_mul": 1.05, "elite_chance": 0.1, "speed_mul": 1.0,
                "weights": {"spider": 2.6, "fly": 1.5, "sniper": 0.8, "worm": 1.2, "bean": 1.0}},
        ID.SIEGE: {"name": "موج محاصره", "count_mul": 0.75, "hp_mul": 1.5, "elite_chance": 0.18, "speed_mul": 0.95,
                "weights": {"snail": 3.0, "beetle": 2.0, "mushroom": 1.5, "carrot": 1.2, "sniper": 0.6, "charger": 0.8}},
        ID.BOSSWAVE: {"name": "موج باس!", "count_mul": 0.45, "hp_mul": 1.0, "elite_chance": 0.08, "speed_mul": 1.0,
                "weights": {"worm": 1.5, "fly": 1.0, "bean": 1.0, "mushroom": 0.8}},
}

# نقشهٔ موج → اصلاح‌گر (۱۰۰ موج با ریتم فزاینده)
# الگو: دههٔ هر ۱۰ موج؛ موج ۱۰ ام باس است. داخل هر دهه تنوع کافی.
static func for_wave(wave: int) -> int:
        if is_boss_wave(wave):
                return ID.BOSSWAVE
        # جایگاه در دهه: ۱..۹
        var slot := (wave - 1) % 10
        var decade := int((wave - 1) / 10)
        match slot:
                0: return ID.NORMAL
                1: return ID.SWARM
                2: return ID.HUNTER
                3: return ID.RANGED
                4: return ID.THIEF
                5: return ID.MIXED
                6: return ID.HEAVY if decade % 2 == 0 else ID.SIEGE
                7: return ID.BOMBER
                8: return ID.LOCUST if decade % 2 == 0 else ID.WEB
                9: return ID.AMBUSH
        return ID.NORMAL

static func is_boss_wave(wave: int) -> bool:
        return wave % 10 == 0

static func get_def(mod_id: int) -> Dictionary:
        return DEFS[mod_id]

static func name_of(mod_id: int) -> String:
        return DEFS[mod_id]["name"]

# انتخاب نوع دشمن بر اساس وزن‌های اصلاح‌گر + قفل پیش‌رفت موج
static func pick_type(mod_id: int, wave: int) -> String:
        var def: Dictionary = DEFS[mod_id]
        var weights: Dictionary = def["weights"].duplicate()
        # قفل باز شدن تدریجی دشمن‌ها
        for k in weights.keys():
                var unlock: int = int(UNLOCK.get(k, 1))
                if wave < unlock:
                        weights.erase(k)
        var total := 0.0
        for k in weights: total += weights[k]
        if total <= 0.0:
                return "worm"
        var roll := randf() * total
        for k in weights:
                roll -= weights[k]
                if roll <= 0.0:
                        return k
        return "worm"
