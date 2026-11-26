"""Exercise the installed regular release in the dedicated Android test emulator."""

import argparse
import json
import re
import subprocess
import time
import xml.etree.ElementTree as ET
from pathlib import Path

from android_acceptance import ACTIVITY, PACKAGE, locate_adb

CITIES = ("Jaipur", "Udaipur", "Varanasi", "Goa", "Manali", "Rishikesh")
UI_PATH = "/data/local/tmp/yatracanvas-phase8-ui.xml"


class Emulator:
    def __init__(self, adb, serial, user):
        self.command = [adb, "-s", serial]
        self.user = str(user)
        name = self.run("emu", "avd", "name").splitlines()[0].strip()
        if name != "YatraCanvasOfflineCheck":
            raise RuntimeError("Use the dedicated YatraCanvasOfflineCheck emulator")

    def run(self, *arguments):
        return subprocess.run([*self.command, *arguments], capture_output=True, text=True,
                              encoding="utf-8", errors="replace", check=True, timeout=30).stdout

    def launch(self):
        self.run("shell", "am", "start", "-W", "--user", self.user, "-n", ACTIVITY)

    def nodes(self):
        for attempt in range(3):
            try:
                self.run("shell", "uiautomator", "dump", "--compressed", UI_PATH)
                tree = ET.fromstring(self.run("shell", "cat", UI_PATH))
                return list(tree.iter("node"))
            except (subprocess.CalledProcessError, ET.ParseError):
                if attempt == 2:
                    raise
                time.sleep(1)

    def find(self, label, seconds=12):
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            for node in self.nodes():
                values = [node.get("text", ""), node.get("content-desc", "")]
                if any(re.search(label, value, re.I | re.M) for value in values):
                    return node
            time.sleep(0.3)
        raise AssertionError(f"Required Android UI label missing: {label}")

    def tap(self, label, seconds=12):
        node = self.find(label, seconds=seconds)
        left, top, right, bottom = map(int, re.findall(r"\d+", node.get("bounds", "")))
        self.run("shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))

    def open_assistant(self):
        self.tap(r"^Travel assistant$")
        self.find(r"^Destination$")

    def select_city(self, city):
        self.tap(r"^Destination$")
        self.tap(rf"^{city}$")

    def prepare_home(self):
        try:
            self.find(r"^Travel assistant$", seconds=6)
        except AssertionError:
            self.tap(r"^Skip$")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--adb", default=locate_adb())
    parser.add_argument("--serial", default="emulator-5554")
    parser.add_argument("--user", type=int, default=0)
    parser.add_argument("--city", choices=CITIES, action="append")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    if not args.adb:
        parser.error("Set --adb to the Android SDK platform-tools executable")
    emulator = Emulator(args.adb, args.serial, args.user)
    # The test remains on the existing network state so callers can verify it at launch.
    result = {"physical_device": False, "checks": [], "user": args.user}
    result["airplane_mode"] = emulator.run("shell", "settings", "get", "global", "airplane_mode_on").strip() == "1"
    try:
        emulator.launch()
        emulator.prepare_home()
        cities = args.city or CITIES
        for city in cities:
            emulator.open_assistant()
            emulator.select_city(city)
            emulator.tap(rf"^What can I visit in {city}\?$")
            emulator.find(r"^Offline answer$")
            emulator.find(rf"From the {city} city pack")
            result["checks"].append({"check": "assistant_city_pack", "city": city, "result": "pass"})
            emulator.tap(r"^Back$")
        emulator.run("shell", "am", "force-stop", "--user", str(args.user), PACKAGE)
        emulator.launch()
        emulator.prepare_home()
        emulator.open_assistant()
        emulator.select_city(cities[0])
        emulator.find(rf"From the {cities[0]} city pack")
        result["checks"].append({"check": "conversation_retained_after_restart", "result": "pass"})
    except (AssertionError, RuntimeError, subprocess.SubprocessError, ET.ParseError) as error:
        result["error"] = (error.stderr or str(error)).strip() if isinstance(error, subprocess.CalledProcessError) else str(error)
        raise
    finally:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
