#!/usr/bin/env python3
"""Inject mobile joystick overlay into Godot web export index.html.
Run after each `godot --export-release "Web (HTML5)"`."""

import re, sys

path = sys.argv[1] if len(sys.argv) > 1 else "export/web/index.html"
html = open(path, encoding="utf-8").read()

if "joystick-base" in html:
    print("joystick already injected")
    sys.exit(0)

# 1) Extra CSS for mobile controls — append to the <style> block
css = """
/* === Virtual joystick overlay for mobile === */
#controls-overlay { position: fixed; inset: 0; pointer-events: none; z-index: 10; display: none; }
#controls-overlay.visible { display: block; }
.joystick-base {
        position: absolute; bottom: 30px; left: 30px;
        width: 140px; height: 140px; border-radius: 50%;
        background: rgba(123,224,192,0.12); border: 2px solid rgba(123,224,192,0.4);
        pointer-events: auto; touch-action: none;
}
.joystick-knob {
        position: absolute; top: 50%; left: 50%;
        width: 60px; height: 60px; border-radius: 50%;
        background: rgba(123,224,192,0.5); border: 2px solid rgba(123,224,192,0.8);
        transform: translate(-50%, -50%); transition: background 0.1s;
}
.joystick-knob.active { background: rgba(245,201,112,0.7); border-color: rgba(245,201,112,0.9); }
#pause-btn {
        position: absolute; top: 20px; right: 20px;
        width: 56px; height: 56px; border-radius: 50%;
        background: rgba(0,0,0,0.5); border: 2px solid rgba(245,201,112,0.5);
        color: #f5c970; font-size: 24px; pointer-events: auto; touch-action: none;
        display: flex; align-items: center; justify-content: center;
}
#ability-btn {
        position: absolute; bottom: 40px; right: 34px;
        width: 84px; height: 84px; border-radius: 50%;
        background: rgba(245,201,112,0.15); border: 3px solid rgba(245,201,112,0.6);
        color: #f5c970; font-size: 30px; pointer-events: auto; touch-action: none;
        display: flex; align-items: center; justify-content: center;
        user-select: none; -webkit-user-select: none;
}
#ability-btn:active { background: rgba(245,201,112,0.45); }
#hint {
        position: fixed; top: 60%; left: 50%; transform: translate(-50%, -50%);
        background: rgba(0,0,0,0.8); color: #a0b0a0;
        padding: 10px 18px; border-radius: 10px; font-size: 13px;
        z-index: 11; pointer-events: none; transition: opacity 0.5s;
        max-width: 90%; text-align: center; display: none;
}
"""
html = html.replace("</style>", css + "\t\t</style>", 1)

# 2) Control overlay DOM — insert after status div
overlay_dom = """
                <div id="controls-overlay">
                        <div id="pause-btn">&#9208;</div>
                        <div id="ability-btn">&#9889;</div>
                        <div class="joystick-base" id="joystick">
                                <div class="joystick-knob" id="joystick-knob"></div>
                        </div>
                </div>
                <div id="hint">&#1576;&#1585;&#1575;&#1740; &#1581;&#1585;&#1705;&#1578; &#1580;&#1608;&#1740;&#8204;&#1587;&#1578;&#1740;&#1705; &#1662;&#1575;&#1740;&#1740;&#1606; &#1670;&#1662; &#1585;&#1608; &#1576;&#1705;&#1588;</div>
"""
html = html.replace("\t\t</div>\n\n\t\t<script src=\"index.js\"></script>",
                    "\t\t</div>\n" + overlay_dom + "\n\t\t<script src=\"index.js\"></script>", 1)

# 3) Call initMobileControls after game boots
html = html.replace("""         }).then(() => {
                        setStatusMode('hidden');
                }, displayFailureNotice);""",
"""             }).then(() => {
                        setStatusMode('hidden');
                        if (typeof initMobileControls === 'function') initMobileControls();
                }, displayFailureNotice);""", 1)

# 4) Joystick script before </body>
js = """
<script>
function initMobileControls() {
        var overlay = document.getElementById('controls-overlay');
        var hint = document.getElementById('hint');
        var joystick = document.getElementById('joystick');
        var knob = document.getElementById('joystick-knob');
        var pauseBtn = document.getElementById('pause-btn');
        if (!joystick) return;

        var isMobile = /Android|iPhone|iPad|iPod|Mobile|Touch/i.test(navigator.userAgent) || ('ontouchstart' in window);
        if (isMobile) {
                overlay.classList.add('visible');
                hint.style.display = 'block';
                setTimeout(function() { hint.style.opacity = '0'; setTimeout(function(){ hint.style.display = 'none'; }, 500); }, 4500);
        }

        var baseRadius = 70;
        var currentKeys = { up: false, down: false, left: false, right: false };
        var touchId = null;
        var centerX = 0, centerY = 0;
        var canvas = document.getElementById('canvas');

        function sendKey(keyCode, isDown) {
                var codeMap = {87:'KeyW',83:'KeyS',65:'KeyA',68:'KeyD',38:'ArrowUp',40:'ArrowDown',37:'ArrowLeft',39:'ArrowRight',27:'Escape'};
                var keyMap = {87:'w',83:'s',65:'a',68:'d',38:'ArrowUp',40:'ArrowDown',37:'ArrowLeft',39:'ArrowRight',27:'Escape'};
                var ev = new KeyboardEvent(isDown ? 'keydown' : 'keyup', { bubbles: true, cancelable: true });
                Object.defineProperty(ev, 'keyCode', { get: function() { return keyCode; } });
                Object.defineProperty(ev, 'which', { get: function() { return keyCode; } });
                Object.defineProperty(ev, 'key', { get: function() { return keyMap[keyCode] || ''; } });
                Object.defineProperty(ev, 'code', { get: function() { return codeMap[keyCode] || ''; } });
                window.dispatchEvent(ev);
                if (canvas) { canvas.dispatchEvent(ev); canvas.focus(); }
        }

        function updateKeys(dx, dy) {
                var deadzone = 12;
                var wantUp = dy < -deadzone, wantDown = dy > deadzone;
                var wantLeft = dx < -deadzone, wantRight = dx > deadzone;
                if (wantUp !== currentKeys.up) { sendKey(87, wantUp); sendKey(38, wantUp); currentKeys.up = wantUp; }
                if (wantDown !== currentKeys.down) { sendKey(83, wantDown); sendKey(40, wantDown); currentKeys.down = wantDown; }
                if (wantLeft !== currentKeys.left) { sendKey(65, wantLeft); sendKey(37, wantLeft); currentKeys.left = wantLeft; }
                if (wantRight !== currentKeys.right) { sendKey(68, wantRight); sendKey(39, wantRight); currentKeys.right = wantRight; }
        }

        function resetKnob() {
                knob.style.transform = 'translate(-50%, -50%)';
                knob.classList.remove('active');
                updateKeys(0, 0);
        }

        function onStart(e) {
                e.preventDefault();
                var t = e.touches ? e.touches[0] : e;
                touchId = e.touches ? t.identifier : 'mouse';
                var rect = joystick.getBoundingClientRect();
                centerX = rect.left + rect.width / 2;
                centerY = rect.top + rect.height / 2;
                knob.classList.add('active');
                onMove(e);
        }

        function onMove(e) {
                if (touchId === null) return;
                e.preventDefault();
                var t;
                if (e.touches) {
                        for (var i = 0; i < e.touches.length; i++) {
                                if (e.touches[i].identifier === touchId) { t = e.touches[i]; break; }
                        }
                        if (!t) return;
                } else { t = e; }
                var dx = t.clientX - centerX, dy = t.clientY - centerY;
                var dist = Math.sqrt(dx*dx + dy*dy);
                if (dist > baseRadius) { dx = (dx / dist) * baseRadius; dy = (dy / dist) * baseRadius; }
                knob.style.transform = 'translate(calc(-50% + ' + dx + 'px), calc(-50% + ' + dy + 'px))';
                updateKeys(dx, dy);
        }

        function onEnd(e) {
                if (touchId === null) return;
                if (e.touches) {
                        for (var i = 0; i < e.touches.length; i++) {
                                if (e.touches[i].identifier === touchId) return;
                        }
                }
                touchId = null;
                resetKnob();
        }

        joystick.addEventListener('touchstart', onStart, { passive: false });
        joystick.addEventListener('touchmove', onMove, { passive: false });
        joystick.addEventListener('touchend', onEnd, { passive: false });
        joystick.addEventListener('touchcancel', onEnd, { passive: false });
        joystick.addEventListener('mousedown', onStart);
        window.addEventListener('mousemove', onMove);
        window.addEventListener('mouseup', onEnd);

        function tapPause() { sendKey(27, true); setTimeout(function(){ sendKey(27, false); }, 50); }
        pauseBtn.addEventListener('touchstart', function(e) { e.preventDefault(); tapPause(); }, { passive: false });
        pauseBtn.addEventListener('click', tapPause);

        var abilityBtn = document.getElementById('ability-btn');
        if (abilityBtn) {
                function tapAbility() { sendKey(32, true); setTimeout(function(){ sendKey(32, false); }, 80); }
                abilityBtn.addEventListener('touchstart', function(e) { e.preventDefault(); tapAbility(); }, { passive: false });
                abilityBtn.addEventListener('click', tapAbility);
        }
}
</script>
"""
html = html.replace("</body>", js + "</body>", 1)

# 5) RTL + mobile viewport meta
html = html.replace('<html lang="en">', '<html lang="fa" dir="rtl">', 1)
html = html.replace(
    '<meta name="viewport" content="width=device-width, user-scalable=no, initial-scale=1.0">',
    '<meta name="viewport" content="width=device-width, user-scalable=no, initial-scale=1.0, maximum-scale=1.0, viewport-fit=cover">', 1)

open(path, "w", encoding="utf-8").write(html)
print("joystick injected OK ->", path)
