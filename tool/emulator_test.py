"""Uses the release APK on a running emulator the way a runner would.

python3 tool/emulator_test.py <apk> <folder for screenshots>
Creates an ultra plan, reads the calendar, records a run from simulated GPS
(partly with the screen off), saves it, and checks it survives a restart.
"""
import math
import os
import re
import subprocess
import sys
import threading
import time
import xml.etree.ElementTree as ET

APK, OUT = sys.argv[1], sys.argv[2]
APP = "com.repsi.repsi_run"
SPEED = 3.0  # metres per second, 5:33 per km
os.makedirs(OUT, exist_ok=True)


def adb(*args, check=True, timeout=120, binary=False):
    done = subprocess.run(["adb", *args], capture_output=True, timeout=timeout)
    if check and done.returncode != 0:
        raise RuntimeError(f"adb {' '.join(args)}: {done.stderr.decode()[-500:]}")
    return done.stdout if binary else done.stdout.decode(errors="replace")


def shell(*args, **kw):
    return adb("shell", *args, **kw)


def log(text):
    print(f"[{time.strftime('%H:%M:%S')}] {text}", flush=True)


shots = 0


def shot(name):
    global shots
    shots += 1
    with open(f"{OUT}/{shots:02d}-{name}.png", "wb") as f:
        f.write(adb("exec-out", "screencap", "-p", binary=True))


def screen():
    """Every element on screen as (text, class, centre, bounds)."""
    for _ in range(6):
        shell("rm", "-f", "/sdcard/ui.xml", check=False)
        shell("uiautomator", "dump", "/sdcard/ui.xml", check=False)
        raw = shell("cat", "/sdcard/ui.xml", check=False)
        if "<hierarchy" in raw:
            found = []
            for node in ET.fromstring(raw[raw.index("<"):]).iter("node"):
                a = node.attrib
                text = " | ".join(t for t in (a.get("text"), a.get("content-desc"), a.get("hint")) if t)
                l, t, r, b = map(int, re.findall(r"-?\d+", a["bounds"]))
                found.append((text, a.get("class", ""), ((l + r) // 2, (t + b) // 2), (l, t, r, b)))
            return found
        time.sleep(1)
    raise RuntimeError("could not read the screen")


def find(pattern, wait=20, scroll=False, kind=None):
    end = time.time() + wait
    seen = []
    while True:
        seen = screen()
        # The system "app isn't responding" box on slow machines is not ours.
        for text, _, at, _ in seen:
            if text == "Wait":
                shell("input", "tap", *map(str, at))
        for item in seen:
            if re.search(pattern, item[0]) and (kind is None or kind in item[1]):
                return item
        if time.time() > end:
            raise AssertionError(f"'{pattern}' is not on screen. Seen: {[s[0] for s in seen if s[0]]}")
        if scroll:
            swipe_up()
        time.sleep(0.5)


def swipe_up():
    w, h = SIZE
    shell("input", "swipe", str(w // 2), str(h * 6 // 10), str(w // 2), str(h * 3 // 10), "600")
    time.sleep(0.7)


def tap(pattern, **kw):
    at = find(pattern, **kw)[2]
    shell("input", "tap", *map(str, at))
    log(f"tapped {pattern}")
    time.sleep(1.2)
    return at


def hide_keyboard():
    if "mInputShown=true" in shell("dumpsys", "input_method"):
        shell("input", "keyevent", "4")
        time.sleep(1)


def fill(pattern, value):
    tap(pattern, scroll=True, wait=60, kind="EditText")
    shell("input", "text", value)
    time.sleep(0.5)
    hide_keyboard()


class Gps(threading.Thread):
    """Runs north at a steady speed, one position a second."""

    def __init__(self):
        super().__init__(daemon=True)
        self.moving = False
        self.stop = False
        self.metres = 0.0

    def run(self):
        last = time.time()
        while not self.stop:
            now = time.time()
            if self.moving:
                self.metres += SPEED * (now - last)
            last = now
            lat = 12.9716 + self.metres / 111320
            subprocess.run(["adb", "emu", "geo", "fix", "77.5946", f"{lat:.7f}", "900"], capture_output=True)
            time.sleep(max(0.0, 1 - (time.time() - now)))


def kilometres():
    for text, *_ in screen():
        match = re.search(r"(?:^|\n| )(\d+\.\d\d)(?:$|\n| )", text)
        if match:
            return float(match.group(1))
    raise AssertionError("no distance on screen")


api = int(shell("getprop", "ro.build.version.sdk"))
SIZE = tuple(map(int, re.findall(r"(\d+)x(\d+)", shell("wm", "size"))[-1]))
memory = int(re.search(r"MemTotal:\s+(\d+)", shell("cat", "/proc/meminfo")).group(1)) // 1024
log(f"Android {shell('getprop', 'ro.build.version.release').strip()} (API {api}), {memory} MB RAM, {SIZE}")

gps = Gps()
try:
    adb("install", "-r", APK, timeout=300)
    for name in ["ACCESS_COARSE_LOCATION", "ACCESS_FINE_LOCATION"] + (["POST_NOTIFICATIONS"] if api >= 33 else []):
        shell("pm", "grant", APP, f"android.permission.{name}")
    shell("settings", "put", "secure", "location_mode", "3", check=False)
    shell("cmd", "location", "set-location-enabled", "true", check=False)
    adb("logcat", "-c", check=False)
    gps.start()

    shell("am", "start", "-W", "-n", f"{APP}/.MainActivity")
    find("Start free run", wait=90)
    shot("first-start")

    log("--- plan")
    tap(r"^Plan\b")
    tap("Create plan")
    tap("^Ultra$")
    find("How long is the ultra")
    tap("^80 km$")
    shot("plan-questions")
    tap("New to running", scroll=True, wait=60)
    tap("Some experience")
    fill("Weight", "70")
    fill("Height", "172")
    fill("Your 5K time", "28:00")
    fill("Kilometres you run", "40")
    tap("^Create plan$", scroll=True, wait=90)
    find("80 km ultra plan", wait=30)
    shot("calendar")
    find(r"^Today, ", scroll=True, wait=30)
    find(r"(Easy run|Long run|intervals|tempo|Back-to-back run|strength|rest day)")
    tap("^Weeks", wait=5) if any(re.search("^Weeks", s[0]) for s in screen()) else None
    shot("weeks")

    log("--- today")
    tap(r"^Today\s*\n?Tab|^Today$|^Today\nTab")
    find("Tomorrow", scroll=True, wait=30)
    shot("today")
    tap("Exercises", scroll=True, wait=30)
    tap("Core strength")
    find("Dead bug")
    shot("exercises")
    shell("input", "keyevent", "4"); time.sleep(1)
    shell("input", "keyevent", "4"); time.sleep(1)

    log("--- run")
    shell("input", "swipe", str(SIZE[0] // 2), str(SIZE[1] * 3 // 10), str(SIZE[0] // 2), str(SIZE[1] * 8 // 10), "300")
    time.sleep(1)
    tap("Start free run")
    button = tap("^Start run$", wait=60)
    started = time.time()
    gps.moving = True
    time.sleep(35)
    shot("running")
    shell("input", "keyevent", "223")  # screen off
    before_dark = gps.metres
    time.sleep(35)
    dark = gps.metres - before_dark
    shell("input", "keyevent", "224")
    shell("wm", "dismiss-keyguard", check=False)
    time.sleep(3)
    gps.moving = False
    shell("input", "tap", *map(str, button))  # Pause sits where Start was
    find("Resume", wait=30)
    shot("paused")
    km, real = kilometres(), gps.metres / 1000
    log(f"app measured {km} km, simulated {real:.2f} km, {dark / 1000:.2f} km of it with the screen off")
    assert abs(km - real) <= max(0.03, real * 0.15), "distance is off by more than 15%"
    tap("^Finish$")
    tap("^Finish$")
    find("Run finished")
    tap("^Save run$", scroll=True, wait=40)
    tap(r"^Activity")
    tap(r"(Morning|Afternoon|Evening|Night) run")
    find("Share GPX file")
    time.sleep(3)
    shot("saved-run")
    tap("Share GPX file")
    time.sleep(3)
    shot("share-gpx")
    shell("input", "keyevent", "4"); time.sleep(1)

    log("--- restart")
    shell("am", "force-stop", APP)
    shell("am", "start", "-W", "-n", f"{APP}/.MainActivity")
    find("Start free run", wait=60)
    tap(r"^Activity")
    find(r"(Morning|Afternoon|Evening|Night) run")
    tap(r"^Plan\b")
    find("80 km ultra plan")
    tap(r"^Today\s*\n?Tab|^Today$|^Today\nTab")

    log("--- strava")
    tap("^Settings$")
    tap("Connect with Strava", scroll=True, wait=30)
    find("not switched on yet|Could not reach", wait=40)
    shot("strava")
    # A stray link from another app must be ignored, not crash or move the app.
    shell("am", "start", "-a", "android.intent.action.VIEW", "-d", "repsirun://strava?outcome=ok")
    time.sleep(2)
    find("Settings")

    crashes = [l for l in adb("logcat", "-d", timeout=60).splitlines()
               if ("FATAL EXCEPTION" in l or "E flutter" in l or f"ANR in {APP}" in l)]
    assert not crashes, crashes[:10]
    log("PASSED")
except BaseException as error:
    log(f"FAILED: {error}")
    try:
        shot("failure")
    finally:
        with open(f"{OUT}/logcat.txt", "w", encoding="utf-8") as f:
            lines = adb("logcat", "-d", check=False).splitlines()
            f.write("\n".join(l for l in lines if re.search(r"flutter|AndroidRuntime|repsi|eolocator", l))[-60000:])
    raise
finally:
    gps.stop = True
