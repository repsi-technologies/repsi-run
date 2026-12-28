"""Uses the release APK on a running emulator the way a runner would.

python3 tool/emulator_test.py <apk> <folder for screenshots> [starts]
With "starts" it only opens the app many times, half of them as if newly installed.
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
            if re.search(pattern, item[0], re.M) and (kind is None or kind in item[1]):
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


def swipe_down():
    w, h = SIZE
    shell("input", "swipe", str(w // 2), str(h * 4 // 10), str(w // 2), str(h * 8 // 10), "300")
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
    """Fields are filled from top to bottom. Older Androids do not report field
    names, so there the first empty field on screen is the one."""
    end = time.time() + 60
    while True:
        fields = [f for f in screen() if "EditText" in f[1] and f[3][3] - f[3][1] > 40]
        match = [f for f in fields if re.search(pattern, f[0])] or [f for f in fields if not f[0]]
        if match:
            break
        assert time.time() < end, f"no field for {pattern}"
        swipe_up()
    shell("input", "tap", *map(str, match[0][2]))
    log(f"filling {pattern}")
    time.sleep(1.2)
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


def keep_report(title):
    """Saves what Android logged about the app since it was last opened."""
    lines = [l for l in adb("logcat", "-d", "-b", "main,system,crash", check=False).splitlines()
             if re.search(r" F DEBUG| F libc|ActivityManager|ActivityTaskManager|AndroidRuntime: .*(FATAL|at )|flutter|repsi", l)]
    with open(f"{OUT}/crashes.txt", "a", encoding="utf-8") as f:
        f.write(f"===== {title}\n" + "\n".join(lines[-250:]) + "\n")
    return "\n".join(lines)


def close_crash_box(wait=0):
    """Closes Android's "keeps stopping" box, which stays on top of the next start."""
    end = time.time() + wait
    while True:
        shell("rm", "-f", "/sdcard/ui.xml", check=False)
        shell("uiautomator", "dump", "/sdcard/ui.xml", check=False)
        ui = shell("cat", "/sdcard/ui.xml", check=False)
        button = re.search(r'text="Close app"[^>]*?bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', ui)
        if button and re.search("keeps stopping|has stopped", ui):
            l, t, r, b = map(int, button.groups())
            shell("input", "tap", str((l + r) // 2), str((t + b) // 2))
            time.sleep(1)
            return True
        if time.time() >= end:
            return False
        time.sleep(0.5)


def open_app(fresh=False):
    """Opens the app and says how that went. A freeze that is not the emulator's
    own graphics driver (seen on Android 10, absent on real phones) raises."""
    shell("pm", "clear", APP) if fresh else shell("am", "force-stop", APP)
    adb("logcat", "-c", check=False)
    started = shell("am", "start", "-W", "-n", f"{APP}/.MainActivity")
    begun, gone, pid = time.time(), 0, ""
    while time.time() < begun + 25:
        now = shell("pidof", APP, check=False).strip()
        # Right after a forced close there can be a moment without a process.
        gone = 0 if now else gone + 1
        pid = now or pid
        if gone >= 8:
            time.sleep(3)  # Android is still writing its report
            report = keep_report("not running. am start said: " + " ".join(started.split()))
            close_crash_box(wait=3)
            return "crashed" if "Fatal signal" in report or "FATAL EXCEPTION" in report else "closed"
        if gone:
            time.sleep(0.5)
            continue
        shell("rm", "-f", "/sdcard/ui.xml", check=False)
        shell("uiautomator", "dump", "/sdcard/ui.xml", check=False)
        if "Start free run" in shell("cat", "/sdcard/ui.xml", check=False):
            return "fine"
        if close_crash_box():
            # The log was cleared just before this start, so it shows whose box it was.
            report = keep_report("a crash box covered the screen")
            if "Fatal signal" in report or "FATAL EXCEPTION" in report:
                return "crashed"
            log("closed the box left by an earlier crash, starting again")
            return open_app(fresh)
        time.sleep(0.5)
    adb("root", check=False)
    time.sleep(2)
    adb("wait-for-device")
    stack = shell("debuggerd", "-b", pid, check=False, timeout=30)
    if "QemuPipeStream" in stack and "gralloc.ranchu" in stack:
        return "driver hung"
    keep_report("frozen")
    raise AssertionError("the app froze while opening")


def open_past_driver():
    for _ in range(4):
        result = open_app()
        if result == "fine" or api != 29:
            break
        log(f"Android 10 emulator: {result}, opening again")
        adb("logcat", "-c", check=False)  # its "not responding" report is not ours
    assert result == "fine", f"the app {result} while opening"


def kilometres():
    for text, *_ in screen():
        match = re.search(r"(?:^|\s)(\d+\.\d\d)(?:$|\s)", text)
        if match:
            return float(match.group(1))
    raise AssertionError("no distance on screen")


api = int(shell("getprop", "ro.build.version.sdk"))
SIZE = tuple(map(int, re.findall(r"(\d+)x(\d+)", shell("wm", "size"))[-1]))
memory = int(re.search(r"MemTotal:\s+(\d+)", shell("cat", "/proc/meminfo")).group(1)) // 1024
log(f"Android {shell('getprop', 'ro.build.version.release').strip()} (API {api}), {memory} MB RAM, {SIZE}")

gps = Gps()
try:
    for attempt in range(3):  # installing sometimes hangs on the Android 7 emulator
        try:
            adb("install", "-r", APK, timeout=100)
            break
        except subprocess.TimeoutExpired:
            log("install hung")
            assert attempt < 2, "could not install"
    for name in ["ACCESS_COARSE_LOCATION", "ACCESS_FINE_LOCATION"] + (["POST_NOTIFICATIONS"] if api >= 33 else []):
        shell("pm", "grant", APP, f"android.permission.{name}")
    shell("settings", "put", "secure", "location_mode", "3", check=False)
    shell("cmd", "location", "set-location-enabled", "true", check=False)
    adb("logcat", "-c", check=False)
    if sys.argv[3:] == ["starts"]:
        count = 100 if api == 29 else 40
        results = []
        for i in range(count):
            results.append(open_app(fresh=i % 2 == 0))
            log(f"start {i + 1} {results[-1]}")
        totals = {r: results.count(r) for r in sorted(set(results))}
        log(f"{count} starts: {totals}")
        # A blank Flutter app also fails 6 of 200 starts on the Android 10 emulator
        # (branch blank-app-check). Every other version must open every time.
        allowed = count * 0.15 if api == 29 else 0
        assert count - results.count("fine") <= allowed, "too many failed starts, see crashes.txt"
        log("PASSED")
        sys.exit()
    gps.start()

    open_past_driver()
    shot("first-start")
    tap("Tab 3 of 4")
    find("Your runs show up here")
    shot("empty")

    log("--- plan")
    tap("Tab 2 of 4")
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
    fill("Goal time", "11:00")
    fill("Kilometres you run", "40")
    shot("answers")
    tap("^Create plan$", scroll=True, wait=90)
    find("80 km ultra plan", wait=30)
    shot("calendar")
    find(r"^Today, ", scroll=True, wait=30)
    find(r"(Easy run|Long run|intervals|tempo|Back-to-back run|strength|rest day)")
    shot("calendar-day")
    for _ in range(3):
        swipe_down()
    tap("^Weeks")
    find("^Week 1: ")
    shot("weeks")

    log("--- today")
    tap("Tab 1 of 4")
    find("Tomorrow|Next up", scroll=True, wait=30)
    shot("today")
    tap("Exercises", scroll=True, wait=30)
    find("Warm-up drills")
    shot("routines")
    tap("Core strength", scroll=True, wait=30)
    find("Dead bug")
    shot("exercises")
    shell("input", "keyevent", "4"); time.sleep(1)
    shell("input", "keyevent", "4"); time.sleep(1)

    log("--- run")
    swipe_down()
    swipe_down()
    tap("Start free run")
    shot("finding-gps")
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
    tap("Tab 3 of 4")
    tap(r"(Morning|Afternoon|Evening|Night) run")
    find("metres climbed")
    time.sleep(3)
    shot("saved-run")
    tap("Share GPX file", scroll=True, wait=30)
    time.sleep(3)
    shot("share-gpx")
    shell("input", "keyevent", "4"); time.sleep(1)

    log("--- restart")
    open_past_driver()
    tap("Tab 3 of 4")
    find(r"(Morning|Afternoon|Evening|Night) run")
    tap("Tab 2 of 4")
    find("80 km ultra plan")
    tap("Tab 4 of 4")
    find("Personal bests", scroll=True)
    swipe_down()
    shot("progress")
    tap("Tab 1 of 4")
    find("This week", scroll=True)
    swipe_up()
    shot("this-week")
    swipe_down()
    swipe_down()

    log("--- strava")
    tap("^Settings$")
    tap("Connect with Strava", scroll=True, wait=30)
    find("not switched on yet|Could not reach", wait=40)
    shot("strava")
    # A stray link from another app must be ignored, not crash or move the app.
    shell("am", "start", "-a", "android.intent.action.VIEW", "-d", "repsirun://strava?outcome=ok")
    time.sleep(2)
    find("Settings")

    if api >= 29:
        log("--- dark")
        shell("cmd", "uimode", "night", "yes")
        time.sleep(3)
        shot("settings-dark")
        shell("input", "keyevent", "4"); time.sleep(1)
        find("Start free run")
        shot("today-dark")
        for number, name in ((2, "plan"), (4, "progress")):
            tap(f"Tab {number} of 4")
            shot(f"{name}-dark")

    crashes = [l for l in adb("logcat", "-d", timeout=60).splitlines()
               if ("FATAL EXCEPTION" in l or "Fatal signal" in l or "E flutter" in l or f"ANR in {APP}" in l)
               and "EGL Error: Success" not in l]
    assert not crashes, crashes[:10]
    log("PASSED")
except Exception as error:
    log(f"FAILED: {error}")
    try:
        shot("failure")
        adb("root", check=False)
        time.sleep(3)
        pid = shell("pidof", APP, check=False).strip()
        if pid:
            shell("kill", "-3", pid, check=False)
            time.sleep(4)
        trace = shell("ls -t /data/anr/* | head -1 | xargs -r cat", check=False, timeout=30)
        with open(f"{OUT}/threads.txt", "w", encoding="utf-8") as f:
            f.write(trace[:120000])
        with open(f"{OUT}/native.txt", "w", encoding="utf-8") as f:
            f.write(shell("debuggerd", "-b", pid, check=False, timeout=30)[:200000] if pid else "not running")
    finally:
        with open(f"{OUT}/logcat.txt", "w", encoding="utf-8") as f:
            lines = adb("logcat", "-d", check=False).splitlines()
            f.write("\n".join(l for l in lines if re.search(r"flutter|AndroidRuntime|repsi|eolocator", l))[-60000:])
    raise
finally:
    gps.stop = True
