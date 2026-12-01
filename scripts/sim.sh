#!/bin/bash
# 用法：bash scripts/sim.sh se|promax
# 在最新的 iOS 模拟器系统上建（或复用）一台 iPhone SE（第 3 代）或最新的 Pro Max，输出它的 UDID。
set -euo pipefail
KIND="${1:?请写 se 或 promax}"

python3 - "$KIND" <<'PY'
import json, re, subprocess, sys

kind = sys.argv[1]

def simctl(*args):
    return json.loads(subprocess.check_output(["xcrun", "simctl", "list", *args, "-j"]))

runtimes = [r for r in simctl("runtimes")["runtimes"] if r.get("platform") == "iOS" and r.get("isAvailable")]
if not runtimes:
    sys.exit("没有可用的 iOS 模拟器系统")
runtimes.sort(key=lambda r: [int(x) for x in r["version"].split(".")])
runtime = runtimes[-1]

types = simctl("devicetypes")["devicetypes"]
supported = {t["identifier"] for t in runtime.get("supportedDeviceTypes", [])}
if supported:
    types = [t for t in types if t["identifier"] in supported]

if kind == "se":
    cands = [t for t in types if t["name"].startswith("iPhone SE")]
    cands.sort(key=lambda t: int((re.search(r"\((\d)", t["name"]) or [0, 0])[1]))
else:
    cands = [t for t in types if re.fullmatch(r"iPhone \d+ Pro Max", t["name"])]
    cands.sort(key=lambda t: int(re.search(r"iPhone (\d+)", t["name"]).group(1)))
if not cands:
    sys.exit(f"没有找到 {kind} 机型")
device_type = cands[-1]

name = f"HH-{kind}"
existing = simctl("devices")["devices"].get(runtime["identifier"], [])
for d in existing:
    if d["name"] == name and d.get("isAvailable", True):
        print(f"复用 {device_type['name']} / iOS {runtime['version']}", file=sys.stderr)
        print(d["udid"])
        sys.exit(0)

udid = subprocess.check_output(
    ["xcrun", "simctl", "create", name, device_type["identifier"], runtime["identifier"]]
).decode().strip()
print(f"新建 {device_type['name']} / iOS {runtime['version']}", file=sys.stderr)
print(udid)
PY
