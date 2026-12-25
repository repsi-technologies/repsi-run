"""Draws the exercise GIFs and the Android 7 launcher icons with a headless browser.

python tool/art/build.py <path to Edge or Chrome>
"""
import base64
import json
import os
import re
import subprocess
import sys
import tempfile

root = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
page = "file:///" + os.path.join(root, "tool", "art", "exercises.html").replace("\\", "/").replace(" ", "%20")
with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as profile:
    html = subprocess.run(
        [sys.argv[1], "--headless", "--disable-gpu", f"--user-data-dir={profile}", "--virtual-time-budget=60000", "--dump-dom", page],
        capture_output=True, timeout=300,
    ).stdout.decode("utf-8")
files = json.loads(re.search(r'<pre id="out">(.*?)</pre>', html, re.S).group(1))
for name, data in files.items():
    path = os.path.join(root, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(base64.b64decode(data))
print(len(files), "files,", sum(len(d) * 3 // 4 for d in files.values()) // 1024, "KB")
