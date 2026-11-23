"""Collect bounded Android acceptance diagnostics for YatraCanvas."""

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import zipfile
from collections import Counter
from pathlib import Path

PACKAGE = "com.yatracanvas.yatra_canvas"
ACTIVITY = PACKAGE + "/.MainActivity"
PACKS = {"goa", "jaipur", "manali", "rishikesh", "udaipur", "varanasi"}
LOG_EVENTS = {
    "city_pack_open": re.compile(r"YC_ACCEPT city_pack_open ([a-z0-9_-]+) ([\w.-]{1,100}) (\d+) (\d+) (cached|copied)\s*$"),
    "city_pack_failed": re.compile(r"YC_ACCEPT city_pack_failed\s*$"),
    "assistant_failed": re.compile(r"YC_ACCEPT assistant_failed\s*$"),
    "backend_unreachable": re.compile(r"YC_ACCEPT backend_unreachable\s*$"),
}
ERROR_PATTERNS = {
    "fatal_exception": r"FATAL EXCEPTION",
    "flutter_exception": r"Unhandled Exception|EXCEPTION CAUGHT BY",
    "sqlite": r"SQLiteException|DatabaseException",
    "network": r"SocketException|HandshakeException",
    "storage": r"FileSystemException|ENOSPC",
    "image": r"ImageCodecException|Failed to decode image",
}
EXIT_REASONS = {"CRASH": "crash", "CRASH NATIVE": "native_crash", "ANR": "anr",
                "LOW MEMORY": "low_memory"}


def subprocess_output(*command, timeout=20):
    result = subprocess.run(command, capture_output=True, text=True, encoding="utf-8",
                            errors="replace", timeout=timeout, check=False)
    return result.stdout if result.returncode == 0 else ""


def locate_adb():
    command = shutil.which("adb")
    if command:
        return command
    roots = [os.getenv("ANDROID_HOME"), os.getenv("ANDROID_SDK_ROOT")]
    if local := os.getenv("LOCALAPPDATA"):
        roots.append(str(Path(local) / "Android/sdk"))
    for root in filter(None, roots):
        command = Path(root) / "platform-tools" / ("adb.exe" if os.name == "nt" else "adb")
        if command.is_file():
            return str(command)
    return None


def devices(text):
    return {
        serial: status
        for serial, status in re.findall(r"^([\w.:-]+)[ \t]+(device|offline|unauthorized)\b", text, re.M)
    }


def sanitized_log(text):
    events = Counter()
    packs = []
    errors = Counter()
    backend_statuses = Counter()
    assistant_enabled = None
    for line in text.splitlines():
        if match := LOG_EVENTS["city_pack_open"].search(line):
            city, version, install, opening, disposition = match.groups()
            if city in PACKS:
                packs.append({"city": city, "version": version, "install_ms": int(install), "open_ms": int(opening),
                              "mode": disposition})
                events["city_pack_open"] += 1
        if match := re.search(r"YC_ACCEPT app_started assistant=(true|false)\s*$", line):
            assistant_enabled = match[1] == "true"
            events["app_started"] += 1
        if match := re.search(r"YC_ACCEPT backend_response ([1-5]\d\d)\s*$", line):
            backend_statuses[match[1]] += 1
        for event in ("city_pack_failed", "assistant_failed", "backend_unreachable"):
            if LOG_EVENTS[event].search(line):
                events[event] += 1
        for group, pattern in ERROR_PATTERNS.items():
            if re.search(pattern, line):
                errors[group] += 1
    return {"events": dict(events), "pack_opens": packs, "error_counts": dict(errors),
            "backend_http_status_counts": dict(backend_statuses),
            "assistant_enabled_at_start": assistant_enabled}


def package_details(text):
    version = re.search(r"\bversionName=([a-zA-Z0-9_.+-]+)", text)
    code = re.search(r"\bversionCode=(\d+)", text)
    return {"application_id": PACKAGE, "version": version[1] if version else None,
            "build": int(code[1]) if code else None}


def exit_counts(text):
    reasons = re.findall(r"\breason=\d+\s+\(([A-Z ]+)\)", text)
    return dict(Counter(EXIT_REASONS[reason] for reason in reasons if reason in EXIT_REASONS))


def apk_inventory(apk):
    prefix = "assets/flutter_assets/assets/citypacks/"
    with zipfile.ZipFile(apk) as archive:
        entries = [item for item in archive.infolist() if item.filename.startswith(prefix)]
        databases = {
            item.filename.removeprefix(prefix).split("/")[0]: item.file_size
            for item in entries if item.filename.endswith("/city_pack.sqlite")
        }
        weights = any(item.filename.lower().endswith((".gguf", ".safetensors", ".onnx"))
                      for item in archive.infolist())
    with apk.open("rb") as stream:
        sha256 = hashlib.file_digest(stream, "sha256").hexdigest()
    inventory = {"bytes": apk.stat().st_size, "sha256": sha256, "bundled_sqlite_bytes": databases,
                 "bundled_citypack_compressed_bytes": sum(item.compress_size for item in entries),
                 "bundled_citypack_uncompressed_bytes": sum(item.file_size for item in entries),
                 "experimental_weights_present": weights}
    receipt = apk.with_name(apk.name + ".build.json")
    if receipt.is_file() and receipt.stat().st_size <= 4096:
        try:
            build = json.loads(receipt.read_text(encoding="utf-8-sig"))
        except (OSError, UnicodeError, ValueError):
            build = None
        if (isinstance(build, dict) and isinstance(build.get("sha256"), str)
                and build["sha256"].lower() == sha256 and build.get("applicationId") == PACKAGE):
            inventory["build_flags"] = {
                key: build[key] for key in ("offlineAssistantEnabled", "testDiagnosticsEnabled")
                if type(build.get(key)) is bool
            }
    return inventory


def collect(adb, requested=None, *, launch=False, run=subprocess_output):
    report = {"physical_acceptance": "BLOCKED", "application_id": PACKAGE}
    if not adb:
        return {**report, "reason": "adb_unavailable"}
    available = devices(run(adb, "devices", "-l"))
    physical = {key for key, value in available.items()
                if value == "device" and not key.startswith("emulator-")}
    report["authorized_non_emulator_devices"] = len(physical)
    if requested:
        if requested not in physical:
            return {**report, "reason": "requested_device_unavailable_or_emulated"}
        selected = requested
    elif len(physical) == 1:
        selected = next(iter(physical))
    else:
        return {**report, "reason": "choose_device" if physical else "no_authorized_physical_device"}

    def shell(*args, timeout=20):
        return run(adb, "-s", selected, "shell", *args, timeout=timeout)

    if shell("getprop", "ro.kernel.qemu").strip() == "1":
        return {**report, "reason": "emulated_device"}
    report["physical_acceptance"] = "NOT RUN"
    device = {}
    for field, prop in {
        "model": "ro.product.model", "android": "ro.build.version.release",
        "sdk": "ro.build.version.sdk", "abis": "ro.product.cpu.abilist",
    }.items():
        value = shell("getprop", prop).strip()
        device[field] = value if re.fullmatch(r"[\w .,+()/-]{1,100}", value) else None
    report["device"] = device
    report["app"] = package_details(shell("dumpsys", "package", PACKAGE))
    exit_info = shell("dumpsys", "activity", "exit-info", PACKAGE)
    if "ApplicationExitInfo" in exit_info:
        report["historical_app_exit_counts"] = exit_counts(exit_info)
    if available_kib := re.search(r"^MemAvailable:\s+(\d+) kB", shell("cat", "/proc/meminfo"), re.M):
        report["available_memory_kib"] = int(available_kib[1])
    if launch and report["app"]["version"]:
        started = shell("am", "start", "-W", "-n", ACTIVITY, timeout=30)
        report["launch"] = {"status": "PASS" if re.search(r"^Status: ok\s*$", started, re.M) else "FAIL"}
        for key in ("TotalTime", "WaitTime"):
            if match := re.search(rf"^{key}:\s*(\d+)\s*$", started, re.M):
                report["launch"][key + "_ms"] = int(match[1])
    pid = shell("pidof", PACKAGE).strip().split()
    if len(pid) == 1 and pid[0].isdigit():
        report["app_logs"] = sanitized_log(run(adb, "-s", selected, "logcat", f"--pid={pid[0]}",
                                               "-d", "-t", "300"))
        if pss := re.search(r"TOTAL PSS:\s*(\d+)", shell("dumpsys", "meminfo", PACKAGE)):
            report["app_pss_kib"] = int(pss[1])
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--adb")
    parser.add_argument("--device")
    parser.add_argument("--launch", action="store_true")
    parser.add_argument("--apk", type=Path)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    try:
        report = collect(args.adb or locate_adb(), args.device, launch=args.launch)
    except (OSError, subprocess.TimeoutExpired):
        report = {"physical_acceptance": "BLOCKED", "reason": "adb_command_failed"}
    if args.apk:
        report["apk"] = apk_inventory(args.apk)
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with args.out.open("x", encoding="utf-8") as stream:
        json.dump(report, stream, indent=2)
        stream.write("\n")
    print(report["physical_acceptance"])


if __name__ == "__main__":
    main()
